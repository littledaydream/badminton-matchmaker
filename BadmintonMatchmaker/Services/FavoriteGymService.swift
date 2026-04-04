import Foundation
import Combine

// MARK: - 我的最愛球館服務
// 省錢策略：收藏過的球館本地快取，開團/搜尋直接讀取，零 API 成本

@Observable
class FavoriteGymService {
    static let shared = FavoriteGymService()

    /// 收藏的球館列表
    private(set) var favoriteGyms: [Gym] = []

    /// UserDefaults Key
    private let storageKey = "favorite_gyms_v1"

    private init() {
        loadFromDisk()
    }

    // MARK: - 公開方法

    /// 是否已收藏
    func isFavorite(_ gym: Gym) -> Bool {
        favoriteGyms.contains(where: { $0.id == gym.id })
    }

    /// 切換收藏狀態
    func toggleFavorite(_ gym: Gym) {
        if let index = favoriteGyms.firstIndex(where: { $0.id == gym.id }) {
            let removed = favoriteGyms.remove(at: index)
            print("💔 [Favorites] 移除收藏：\(removed.name)")
        } else {
            favoriteGyms.append(gym)
            print("❤️ [Favorites] 加入收藏：\(gym.name)")
        }
        saveToDisk()
    }

    /// 加入收藏
    func addFavorite(_ gym: Gym) {
        guard !isFavorite(gym) else { return }
        favoriteGyms.append(gym)
        saveToDisk()
        print("❤️ [Favorites] 加入收藏：\(gym.name)（共 \(favoriteGyms.count) 間）")
    }

    /// 移除收藏
    func removeFavorite(_ gym: Gym) {
        favoriteGyms.removeAll(where: { $0.id == gym.id })
        saveToDisk()
        print("💔 [Favorites] 移除收藏：\(gym.name)（剩 \(favoriteGyms.count) 間）")
    }

    /// 移除收藏（by index，供 List onDelete 使用）
    func removeFavorite(at offsets: IndexSet) {
        let names = offsets.map { favoriteGyms[$0].name }
        favoriteGyms.remove(atOffsets: offsets)
        saveToDisk()
        print("💔 [Favorites] 移除收藏：\(names.joined(separator: ", "))")
    }

    /// 搜尋收藏球館（本地搜尋，零 API 成本）
    func searchFavorites(query: String) -> [Gym] {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return favoriteGyms
        }
        return favoriteGyms.filter {
            $0.name.localizedCaseInsensitiveContains(query) ||
            $0.address.localizedCaseInsensitiveContains(query)
        }
    }

    /// 省下的 API 次數統計
    var savedAPICallsCount: Int {
        // 每個收藏球館平均每天省 3 次 API（開團選場 + 搜尋 + 地圖點擊）
        favoriteGyms.count * 3
    }

    // MARK: - 本地持久化（UserDefaults）

    private func saveToDisk() {
        do {
            let data = try JSONEncoder().encode(favoriteGyms)
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            print("⚠️ [Favorites] 儲存失敗：\(error.localizedDescription)")
        }
    }

    private func loadFromDisk() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            print("📂 [Favorites] 無本地收藏資料")
            return
        }
        do {
            favoriteGyms = try JSONDecoder().decode([Gym].self, from: data)
            print("📂 [Favorites] 載入 \(favoriteGyms.count) 間收藏球館")
        } catch {
            print("⚠️ [Favorites] 讀取失敗：\(error.localizedDescription)")
        }
    }

    // MARK: - TODO: Firestore 同步（未來實作）
    // func syncToFirestore(userID: String) async { ... }
    // func syncFromFirestore(userID: String) async { ... }
    // 登入後從 Firestore 拉取收藏 → 合併本地 → 回寫
}
