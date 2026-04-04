import Foundation
import SwiftUI

// MARK: - 第3項：圖片快取與轉存 (Photo Proxying)
// 邏輯：記憶體快取 → Firebase Storage URL → Google Photo API（最後手段）

@Observable
class PhotoCacheService {
    static let shared = PhotoCacheService()

    /// 記憶體快取：placeID → 圖片 URL
    private var urlCache: [String: URL] = [:]

    /// 記憶體快取：URL → Image Data
    private var imageDataCache: [URL: Data] = [:]

    /// 下載中的任務（避免重複請求）
    private var inFlightTasks: [String: Task<URL?, Never>] = [:]

    /// 本地磁碟快取目錄
    private let cacheDirectory: URL = {
        let paths = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
        let dir = paths[0].appendingPathComponent("gym_photos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private init() {}

    // MARK: - 主入口：取得球館圖片 URL

    /// 三級快取策略取得圖片 URL
    /// 1. 記憶體快取
    /// 2. 本地磁碟快取
    /// 3. Firestore cached_image_url（Firebase Storage）
    /// 4. Google Photo API（最後手段，抓完立刻轉存）
    func getPhotoURL(for gym: Gym) async -> URL? {
        let placeID = gym.id

        // Level 1: 記憶體快取
        if let cached = urlCache[placeID] {
            return cached
        }

        // Level 2: 本地磁碟快取
        let localPath = cacheDirectory.appendingPathComponent("\(placeID).jpg")
        if FileManager.default.fileExists(atPath: localPath.path) {
            urlCache[placeID] = localPath
            return localPath
        }

        // 避免同一張圖重複請求
        if let existing = inFlightTasks[placeID] {
            return await existing.value
        }

        let task = Task<URL?, Never> { @MainActor in
            defer { inFlightTasks.removeValue(forKey: placeID) }

            // Level 3: 查 Firestore cached_image_url
            // TODO: Firebase 接入後啟用
            // if let storedURL = await fetchCachedURLFromFirestore(placeID: placeID) {
            //     urlCache[placeID] = storedURL
            //     // 背景下載到本地磁碟
            //     Task { await downloadToLocal(from: storedURL, placeID: placeID) }
            //     return storedURL
            // }

            // Level 4: Google Photo API（最後手段）
            // 檢查熔斷
            // guard RemoteConfigService.shared.requestAPICall() else { return nil }

            // TODO: Firebase 接入後啟用
            // let photoRef = gym.photoReference  // 需擴充 Gym model
            // guard let photoRef else { return nil }
            // let googleURL = URL(string:
            //     "https://maps.googleapis.com/maps/api/place/photo?maxwidth=800&photo_reference=\(photoRef)&key=\(API_KEY)"
            // )!
            //
            // // 下載 → 存本地 → 傳 Firebase Storage → 更新 Firestore
            // if let data = try? await URLSession.shared.data(from: googleURL).0 {
            //     // 存本地
            //     try? data.write(to: localPath)
            //
            //     // 背景上傳 Firebase Storage
            //     Task {
            //         let storageURL = await uploadToFirebaseStorage(data: data, placeID: placeID)
            //         if let storageURL {
            //             await updateFirestoreCachedURL(placeID: placeID, url: storageURL)
            //             urlCache[placeID] = storageURL
            //         }
            //     }
            //
            //     urlCache[placeID] = localPath
            //     return localPath
            // }

            // === MOCK 模式 ===
            // 返回 nil，UI 會顯示佔位圖
            return nil
        }

        inFlightTasks[placeID] = task
        return await task.value
    }

    // MARK: - Firebase Storage 操作（接入後啟用）

    /*
    /// 從 Firestore 查詢已快取的圖片 URL
    private func fetchCachedURLFromFirestore(placeID: String) async -> URL? {
        let db = Firestore.firestore()
        let doc = try? await db.collection("cached_gyms").document(placeID).getDocument()
        guard let urlString = doc?.data()?["cached_image_url"] as? String,
              let url = URL(string: urlString) else { return nil }
        return url
    }

    /// 上傳圖片到 Firebase Storage
    private func uploadToFirebaseStorage(data: Data, placeID: String) async -> URL? {
        let ref = Storage.storage().reference().child("gym_photos/\(placeID).jpg")
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"

        do {
            let _ = try await ref.putDataAsync(data, metadata: metadata)
            let downloadURL = try await ref.downloadURL()
            print("☁️ [PhotoCache] 已上傳至 Storage: \(placeID)")
            return downloadURL
        } catch {
            print("❌ [PhotoCache] Storage 上傳失敗: \(error)")
            return nil
        }
    }

    /// 更新 Firestore 中的 cached_image_url
    private func updateFirestoreCachedURL(placeID: String, url: URL) async {
        let db = Firestore.firestore()
        try? await db.collection("cached_gyms").document(placeID).updateData([
            "cached_image_url": url.absoluteString,
            "image_cached_at": FieldValue.serverTimestamp()
        ])
    }
    */

    // MARK: - 本地快取管理

    /// 下載遠端圖片到本地磁碟
    private func downloadToLocal(from url: URL, placeID: String) async {
        let localPath = cacheDirectory.appendingPathComponent("\(placeID).jpg")
        guard !FileManager.default.fileExists(atPath: localPath.path) else { return }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            try data.write(to: localPath)
            print("💾 [PhotoCache] 本地快取已存: \(placeID)")
        } catch {
            print("❌ [PhotoCache] 下載失敗: \(error)")
        }
    }

    /// 清除所有快取
    func clearAllCache() {
        urlCache.removeAll()
        imageDataCache.removeAll()
        try? FileManager.default.removeItem(at: cacheDirectory)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        print("🗑️ [PhotoCache] 全部快取已清除")
    }

    /// 快取大小（bytes）
    func cacheSize() -> Int64 {
        let enumerator = FileManager.default.enumerator(at: cacheDirectory, includingPropertiesForKeys: [.fileSizeKey])
        var total: Int64 = 0
        while let url = enumerator?.nextObject() as? URL {
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            total += Int64(size)
        }
        return total
    }
}

// MARK: - 球館圖片 View（帶自動快取）

struct GymPhotoView: View {
    let gym: Gym
    @State private var imageURL: URL?
    @State private var isLoading = true

    var body: some View {
        Group {
            if let imageURL, imageURL.isFileURL,
               let uiImage = UIImage(contentsOfFile: imageURL.path) {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemGray6))
            } else {
                // 佔位圖
                ZStack {
                    Color(.systemGray6)
                    VStack(spacing: 6) {
                        Image(systemName: "building.2")
                            .font(.title)
                            .foregroundStyle(.secondary)
                        Text(gym.name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .task {
            imageURL = await PhotoCacheService.shared.getPhotoURL(for: gym)
            isLoading = false
        }
    }
}
