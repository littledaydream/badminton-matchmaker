import Foundation
import FirebaseFirestore

@Observable
class UserCacheService {
    static let shared = UserCacheService()

    private var cache: [String: AppUser] = [:]
    private var pendingFetches: Set<String> = []

    private init() {}

    /// 同步取得快取中的用戶（適用於 SwiftUI View）
    func cachedUser(for uid: String) -> AppUser? {
        if let user = cache[uid] {
            return user
        }
        // 觸發異步載入
        if !pendingFetches.contains(uid) {
            pendingFetches.insert(uid)
            Task {
                await fetchUser(uid: uid)
            }
        }
        return nil
    }

    /// 異步取得用戶（會自動更新快取）
    func fetchUser(uid: String) async -> AppUser? {
        if let cached = cache[uid] {
            return cached
        }
        do {
            if let user = try await FirestoreService.shared.fetchUser(uid: uid) {
                await MainActor.run {
                    cache[uid] = user
                    pendingFetches.remove(uid)
                }
                return user
            }
        } catch {
            print("⚠️ [UserCache] 載入用戶失敗 \(uid): \(error)")
        }
        pendingFetches.remove(uid)
        return nil
    }

    /// 預載多個用戶
    func preloadUsers(ids: [String]) async {
        let uncached = ids.filter { cache[$0] == nil }
        await withTaskGroup(of: Void.self) { group in
            for uid in uncached {
                group.addTask {
                    _ = await self.fetchUser(uid: uid)
                }
            }
        }
    }

    /// 更新快取
    func updateCache(_ user: AppUser) {
        cache[user.id] = user
    }

    /// 清除快取
    func clearCache() {
        cache.removeAll()
        pendingFetches.removeAll()
    }
}
