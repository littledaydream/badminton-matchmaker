import Foundation
import UIKit
import AuthenticationServices
import FirebaseAuth
import CryptoKit

/// Apple Sign-In 處理器 — 負責與 ASAuthorizationController 橋接
class AppleSignInService: NSObject {
    static let shared = AppleSignInService()

    private var currentNonce: String?
    private var completion: ((Result<AuthCredential, Error>) -> Void)?

    private override init() { super.init() }

    // MARK: - 啟動 Apple Sign-In 流程

    func startSignIn(completion: @escaping (Result<AuthCredential, Error>) -> Void) {
        self.completion = completion

        let nonce = randomNonceString()
        currentNonce = nonce

        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = sha256(nonce)

        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        controller.performRequests()
    }

    // MARK: - Nonce 生成（防重放攻擊）

    private func randomNonceString(length: Int = 32) -> String {
        precondition(length > 0)
        var randomBytes = [UInt8](repeating: 0, count: length)
        let errorCode = SecRandomCopyBytes(kSecRandomDefault, randomBytes.count, &randomBytes)
        if errorCode != errSecSuccess {
            fatalError("無法生成安全隨機數：\(errorCode)")
        }
        let charset: [Character] = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        return String(randomBytes.map { charset[Int($0) % charset.count] })
    }

    private func sha256(_ input: String) -> String {
        let inputData = Data(input.utf8)
        let hashed = SHA256.hash(data: inputData)
        return hashed.compactMap { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - ASAuthorizationControllerDelegate

extension AppleSignInService: ASAuthorizationControllerDelegate {
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        guard let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let appleIDToken = appleIDCredential.identityToken,
              let idTokenString = String(data: appleIDToken, encoding: .utf8),
              let nonce = currentNonce
        else {
            completion?(.failure(AppleSignInError.invalidCredential))
            return
        }

        // 保存用戶名稱（Apple 只在首次登入時提供）
        if let fullName = appleIDCredential.fullName {
            let displayName = [fullName.familyName, fullName.givenName]
                .compactMap { $0 }
                .joined()
            if !displayName.isEmpty {
                UserDefaults.standard.set(displayName, forKey: "apple_signin_display_name")
            }
        }

        let credential = OAuthProvider.appleCredential(
            withIDToken: idTokenString,
            rawNonce: nonce,
            fullName: appleIDCredential.fullName
        )

        completion?(.success(credential))
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        if (error as NSError).code == ASAuthorizationError.canceled.rawValue {
            completion?(.failure(AppleSignInError.cancelled))
        } else {
            completion?(.failure(error))
        }
    }
}

// MARK: - ASAuthorizationControllerPresentationContextProviding

extension AppleSignInService: ASAuthorizationControllerPresentationContextProviding {
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first
        else {
            return ASPresentationAnchor()
        }
        return window
    }
}

// MARK: - Error

enum AppleSignInError: LocalizedError {
    case invalidCredential
    case cancelled

    var errorDescription: String? {
        switch self {
        case .invalidCredential: return "無法取得 Apple 登入憑證"
        case .cancelled: return "使用者取消登入"
        }
    }
}
