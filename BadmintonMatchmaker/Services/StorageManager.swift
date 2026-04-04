import Foundation
import UIKit
import FirebaseAuth
import FirebaseStorage

/// Firebase Storage 圖片上傳管理
class StorageManager {
    static let shared = StorageManager()
    private let storage = Storage.storage()

    private init() {}

    // MARK: - 上傳頭像

    /// 上傳用戶頭像到 Firebase Storage
    func uploadAvatar(image: UIImage, uid: String) async throws -> String {
        guard let data = image.jpegData(compressionQuality: 0.7) else {
            throw StorageError.compressionFailed
        }

        // 限制檔案大小（2MB）
        guard data.count < 2 * 1024 * 1024 else {
            throw StorageError.fileTooLarge
        }

        let ref = storage.reference().child("avatars/\(uid).jpg")
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"

        _ = try await ref.putDataAsync(data, metadata: metadata)
        let downloadURL = try await ref.downloadURL()

        // 更新 Firestore 中的 avatarURL
        try await FirestoreService.shared.updateAvatarURL(uid: uid, url: downloadURL.absoluteString)

        print("✅ [Storage] 頭像上傳成功：\(downloadURL)")
        return downloadURL.absoluteString
    }

    /// 刪除用戶頭像
    func deleteAvatar(uid: String) async throws {
        let ref = storage.reference().child("avatars/\(uid).jpg")
        try await ref.delete()
    }
}

// MARK: - Error

enum StorageError: LocalizedError {
    case compressionFailed
    case fileTooLarge

    var errorDescription: String? {
        switch self {
        case .compressionFailed:
            return "圖片壓縮失敗"
        case .fileTooLarge:
            return "圖片檔案過大（上限 2MB）"
        }
    }
}
