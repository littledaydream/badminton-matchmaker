import SwiftUI
import FirebaseCore
import FirebaseFirestore
import FirebaseMessaging
import GoogleSignIn

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // 初始化推播通知服務
        NotificationService.shared.configure()
        return true
    }

    func application(
        _ app: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        GIDSignIn.sharedInstance.handle(url)
    }

    // MARK: - APNs Token → 傳給 FCM

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        Messaging.messaging().apnsToken = deviceToken
        let tokenString = deviceToken.map { String(format: "%02x", $0) }.joined()
        print("📱 [APNs] Device Token: \(tokenString.prefix(20))...")
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        print("⚠️ [APNs] 註冊失敗：\(error.localizedDescription)")
    }
}

@main
struct BadmintonMatchmakerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate

    // 使用 _property = State(initialValue:) 模式
    // 確保 FirebaseApp.configure() 在所有 ViewModel 初始化前執行
    @State private var authVM: AuthViewModel
    @State private var matchVM: MatchViewModel
    @State private var chatVM: ChatViewModel

    // 保存監聽器以便清理
    @State private var newUserListener: ListenerRegistration?
    @State private var newMatchListener: ListenerRegistration?

    init() {
        // ★ 第一步：初始化 Firebase
        FirebaseApp.configure()

        // ★ 第一步 1/4：啟用 Firestore 離線持久化
        let settings = Firestore.firestore().settings
        settings.cacheSettings = PersistentCacheSettings()
        Firestore.firestore().settings = settings

        // ★ 第一步半：設定 Google Sign-In clientID（從 GoogleService-Info.plist 讀取）
        if let clientID = FirebaseApp.app()?.options.clientID {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        }

        // ★ 第二步：初始化 ViewModel（此時 Firebase 已就緒）
        _authVM = State(initialValue: AuthViewModel())
        _matchVM = State(initialValue: MatchViewModel())
        _chatVM = State(initialValue: ChatViewModel())
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(authVM)
                .environment(matchVM)
                .environment(chatVM)
                .onOpenURL { url in
                    GIDSignIn.sharedInstance.handle(url)
                }
                .task {
                    // RemoteConfig 只在這裡 fetch 一次（MapExploreView 不再重複）
                    await RemoteConfigService.shared.fetchRemoteConfig()
                    // 請求推播通知權限
                    _ = await NotificationService.shared.requestPermission()
                    // 同步 FCM Token
                    NotificationService.shared.syncFCMTokenIfNeeded()

                    // 啟動監聽新用戶
                    newUserListener = FirestoreService.shared.listenToNewUsers { user in
                        NotificationService.shared.sendNewUserNotification(userName: user.displayName)
                    }

                    // 啟動監聽新揪團
                    newMatchListener = FirestoreService.shared.listenToNewMatches { match in
                        NotificationService.shared.sendNewMatchNotification(
                            matchID: match.id,
                            gymName: match.gym.name,
                            hostName: match.hostName,
                            startTime: match.startTime
                        )
                    }
                }
        }
    }
}
