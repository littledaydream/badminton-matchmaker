import Foundation
import SwiftUI
import FirebaseAuth
import GoogleSignIn
import GoogleSignInSwift
import AuthenticationServices

@Observable
class AuthViewModel {
    var currentUser: AppUser?
    var isLoggedIn = false
    var isGuestMode = false
    var isInitializing = true   // App 啟動時等待 Firebase 確認身份，避免 LoginView 閃爍
    var isLoading = false
    var errorMessage: String?
    var showLoginPrompt = false

    private var authStateHandler: AuthStateDidChangeListenerHandle?
    private var isFetchingUser = false

    init() {
        listenToAuthState()
    }

    deinit {
        if let handler = authStateHandler {
            Auth.auth().removeStateDidChangeListener(handler)
        }
    }

    // MARK: - Auth State Listener

    private func listenToAuthState() {
        authStateHandler = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            guard let self else { return }
            if let user {
                // 匿名用戶不需要建立 Firestore 用戶資料
                if user.isAnonymous {
                    Task { @MainActor in
                        self.isInitializing = false
                    }
                    return
                }
                Task { @MainActor in
                    // 從匿名升級為正式用戶時，清除訪客狀態
                    self.isGuestMode = false
                    await self.fetchOrCreateUser(firebaseUser: user)
                    self.isInitializing = false
                }
            } else {
                Task { @MainActor in
                    self.currentUser = nil
                    self.isLoggedIn = false
                    self.isInitializing = false
                }
            }
        }
    }

    // MARK: - Google Sign-In

    func signInWithGoogle() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootVC = windowScene.windows.first?.rootViewController else {
            errorMessage = "無法取得畫面"
            return
        }

        isLoading = true
        errorMessage = nil

        Task { @MainActor in
            do {
                let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootVC)
                guard let idToken = result.user.idToken?.tokenString else {
                    errorMessage = "無法取得 Google Token"
                    isLoading = false
                    return
                }

                let accessToken = result.user.accessToken.tokenString
                let credential = GoogleAuthProvider.credential(
                    withIDToken: idToken,
                    accessToken: accessToken
                )

                // 升級匿名帳號或直接登入
                _ = try await self.upgradeAnonymousAccount(with: credential)
            } catch {
                errorMessage = "登入失敗：\(error.localizedDescription)"
                print("❌ [Auth] Google Sign-In 失敗：\(error)")
            }
            isLoading = false
        }
    }

    // MARK: - Apple Sign-In

    func signInWithApple() {
        isLoading = true
        errorMessage = nil

        AppleSignInService.shared.startSignIn { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let credential):
                Task { @MainActor in
                    do {
                        let authResult = try await self.upgradeAnonymousAccount(with: credential)

                        // Apple 只在首次提供名稱，之後從 UserDefaults 取
                        let firebaseUser = authResult.user
                        if firebaseUser.displayName == nil || firebaseUser.displayName?.isEmpty == true {
                            let savedName = UserDefaults.standard.string(forKey: "apple_signin_display_name")
                            if let name = savedName, !name.isEmpty {
                                let changeRequest = firebaseUser.createProfileChangeRequest()
                                changeRequest.displayName = name
                                try? await changeRequest.commitChanges()
                            }
                        }

                        // auth state listener 會自動呼叫 fetchOrCreateUser，不需重複呼叫
                    } catch {
                        self.errorMessage = "Apple 登入失敗：\(error.localizedDescription)"
                        print("❌ [Auth] Apple Sign-In 失敗：\(error)")
                    }
                    self.isLoading = false
                }
            case .failure(let error):
                Task { @MainActor in
                    if case AppleSignInError.cancelled = error {
                        // 使用者取消，不顯示錯誤
                    } else {
                        self.errorMessage = "Apple 登入失敗：\(error.localizedDescription)"
                    }
                    self.isLoading = false
                }
            }
        }
    }

    // MARK: - Guest Mode

    func continueAsGuest() {
        isGuestMode = true

        // 使用 Firebase Anonymous Auth 讓訪客也能讀取 Firestore 資料
        Task { @MainActor in
            do {
                _ = try await Auth.auth().signInAnonymously()
                print("✅ [Auth] 匿名登入成功，訪客可讀取資料")
            } catch {
                print("⚠️ [Auth] 匿名登入失敗：\(error)")
            }
        }
    }

    /// 檢查是否需要登入才能執行操作，若為訪客模式則彈出登入提示
    func requireAuth() -> Bool {
        if isLoggedIn { return true }
        showLoginPrompt = true
        return false
    }

    // MARK: - Sign Out

    func signOut() {
        do {
            // 登出前移除 FCM Token
            NotificationService.shared.removeTokenOnSignOut()
            try Auth.auth().signOut()
            GIDSignIn.sharedInstance.signOut()
            currentUser = nil
            isLoggedIn = false
            isGuestMode = false
        } catch {
            errorMessage = "登出失敗：\(error.localizedDescription)"
        }
    }

    /// 訪客登入 Google/Apple 後，將匿名帳號升級為正式帳號
    private func upgradeAnonymousAccount(with credential: AuthCredential) async throws -> AuthDataResult {
        if let currentUser = Auth.auth().currentUser, currentUser.isAnonymous {
            // 嘗試連結匿名帳號到正式帳號
            do {
                return try await currentUser.link(with: credential)
            } catch {
                // 若連結失敗（例如帳號已存在），直接登入
                return try await Auth.auth().signIn(with: credential)
            }
        } else {
            return try await Auth.auth().signIn(with: credential)
        }
    }

    // MARK: - Delete Account（Apple 審查必備）

    func deleteAccount() async {
        guard let user = Auth.auth().currentUser else { return }
        do {
            // 刪除 Firestore 用戶資料
            try await FirestoreService.shared.deleteUser(uid: user.uid)
            // 清除本地快取
            UserDefaults.standard.removeObject(forKey: "cached_user_\(user.uid)")
            // 刪除 Firebase Auth 帳號
            try await user.delete()
            currentUser = nil
            isLoggedIn = false
        } catch {
            errorMessage = "刪除帳號失敗：\(error.localizedDescription)"
        }
    }

    // MARK: - 更新個人資料

    func updateProfile(displayName: String, skillLevel: SkillLevel) {
        guard var user = currentUser else { return }
        user.displayName = displayName
        user.skillLevel = skillLevel
        currentUser = user

        // 同步到 Firestore
        Task {
            do {
                try await FirestoreService.shared.saveUser(user)
                print("✅ [Auth] 個人資料已更新並同步至雲端")
            } catch {
                await MainActor.run { errorMessage = "同步個人資料失敗：\(error.localizedDescription)" }
            }
        }

        // 本地快取備份
        let cacheKey = "cached_user_\(user.id)"
        UserDefaults.standard.set(skillLevel.rawValue, forKey: "\(cacheKey)_skill")
    }

    // MARK: - 讀取或建立使用者（Firestore 優先 → 本地快取 → 新建）

    private func fetchOrCreateUser(firebaseUser: FirebaseAuth.User) async {
        // 防止重複呼叫
        guard !isFetchingUser else { return }
        isFetchingUser = true
        defer { isFetchingUser = false }

        // 1. 先嘗試從 Firestore 讀取
        if let cloudUser = try? await FirestoreService.shared.fetchUser(uid: firebaseUser.uid) {
            currentUser = cloudUser
            isLoggedIn = true
            // 登入後同步 FCM Token
            NotificationService.shared.syncFCMTokenIfNeeded()
            print("✅ [Auth] 從 Firestore 載入用戶：\(cloudUser.displayName)")
            return
        }

        // 2. Firestore 沒有 → 本地快取
        let cacheKey = "cached_user_\(firebaseUser.uid)"
        let savedSkillRaw = UserDefaults.standard.string(forKey: "\(cacheKey)_skill") ?? ""
        let savedCreditRating = UserDefaults.standard.double(forKey: "\(cacheKey)_credit")
        let savedJoinedCount = UserDefaults.standard.integer(forKey: "\(cacheKey)_joined")

        let newUser = AppUser(
            id: firebaseUser.uid,
            displayName: firebaseUser.displayName ?? "球友",
            avatarURL: firebaseUser.photoURL?.absoluteString,
            skillLevel: SkillLevel(rawValue: savedSkillRaw) ?? .beginner1,
            creditRating: savedCreditRating > 0 ? savedCreditRating : 5.0,
            joinedCount: savedJoinedCount,
            createdAt: Date()
        )

        currentUser = newUser
        isLoggedIn = true

        // 3. 寫入 Firestore（首次登入建立雲端資料）
        Task {
            do {
                try await FirestoreService.shared.saveUser(newUser)
                print("✅ [Auth] 新用戶已寫入 Firestore：\(newUser.displayName)")
            } catch {
                print("⚠️ [Auth] 寫入新用戶失敗：\(error)")
            }
        }

        // 本地快取初始化
        if savedCreditRating == 0 {
            UserDefaults.standard.set(SkillLevel.beginner1.rawValue, forKey: "\(cacheKey)_skill")
            UserDefaults.standard.set(5.0, forKey: "\(cacheKey)_credit")
            UserDefaults.standard.set(0, forKey: "\(cacheKey)_joined")
        }
    }
}
