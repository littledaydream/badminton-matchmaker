import Foundation
import CoreLocation
import Combine

// MARK: - 第1項：地圖防抖動 + 第4項：Autocomplete Session Token

@Observable
class PlacesService {
    static let shared = PlacesService()

    /// 從 Secrets.plist 讀取 API Key（不寫死在程式碼中）
    private let apiKey: String = {
        guard let path = Bundle.main.path(forResource: "Secrets", ofType: "plist"),
              let dict = NSDictionary(contentsOfFile: path),
              let key = dict["GOOGLE_MAPS_API_KEY"] as? String,
              key != "在這裡貼上你的 API Key" else {
            print("⚠️ [Places] Secrets.plist 未設定 API Key，使用 Mock 模式")
            return ""
        }
        return key
    }()

    /// API Key 是否已設定
    var hasAPIKey: Bool { !apiKey.isEmpty }

    /// Autocomplete 搜尋結果
    var autocompleteResults: [PlaceAutocompleteResult] = []

    /// 是否正在搜尋
    var isSearching = false

    // MARK: - Session Token（第4項）
    // 確保 Autocomplete 按「次」計費，而非按「字元」計費
    // 每次搜尋會話使用同一個 Token，選定後重置

    /// 當前搜尋會話 Token
    private var currentSessionToken: UUID = UUID()

    /// 重置 Session Token（選定地點後呼叫）
    func resetSessionToken() {
        currentSessionToken = UUID()
        print("🔄 [Places] Session Token 已重置: \(currentSessionToken.uuidString.prefix(8))")
    }

    // MARK: - 第1項：防抖動 (Debounce) 機制
    // 停止輸入 0.5 秒後才發送搜尋請求

    private var debounceTask: Task<Void, Never>?
    private let debounceInterval: TimeInterval = 0.5

    /// 地圖移動防抖動
    /// - 停止移動 0.8 秒後才觸發
    /// - 移動距離需超過 500 公尺
    private var mapDebounceTask: Task<Void, Never>?
    private let mapDebounceInterval: TimeInterval = 0.8
    private let minimumMoveDistance: Double = 500 // 公尺
    private var lastSearchedCoordinate: CLLocationCoordinate2D?

    // MARK: - Autocomplete 搜尋（帶防抖動）

    /// 搜尋地點（自動防抖動，使用 Session Token）
    /// 第6項省錢策略：優先搜尋收藏球館，命中則跳過 API
    func searchAutocomplete(query: String) {
        debounceTask?.cancel()

        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            autocompleteResults = []
            return
        }

        // ★ 優先搜尋收藏球館（零 API 成本）
        let favoriteResults = FavoriteGymService.shared.searchFavorites(query: query)
            .map { PlaceAutocompleteResult(placeID: $0.id, title: $0.name, subtitle: "⭐ \($0.address)") }

        // 如果收藏中已有足夠結果（≥ 3 筆），直接使用，不呼叫 API
        if favoriteResults.count >= 3 {
            autocompleteResults = favoriteResults
            print("🔍 [Places] Autocomplete '\(query)' → 收藏命中 \(favoriteResults.count) 筆，跳過 API ✅")
            return
        }

        debounceTask = Task { @MainActor in
            // 防抖動等待
            try? await Task.sleep(for: .seconds(debounceInterval))

            guard !Task.isCancelled else { return }

            isSearching = true

            // === MOCK 模式（搜尋本地硬編碼球館，不需 API Key，不計費）===
            // TODO: 接入 Google Places API 後，在此呼叫 RemoteConfigService.shared.requestAPICall()
            //       並替換下方 Mock 邏輯
            let favoriteIDs = Set(FavoriteGymService.shared.favoriteGyms.map(\.id))
            let mockResults = GymDataProvider.shared.gyms
                .filter { !favoriteIDs.contains($0.id) }
                .filter { $0.name.localizedCaseInsensitiveContains(query) ||
                          $0.address.localizedCaseInsensitiveContains(query) }
                .map { PlaceAutocompleteResult(placeID: $0.id, title: $0.name, subtitle: $0.address) }

            // 收藏結果排在最前面
            autocompleteResults = favoriteResults + mockResults
            isSearching = false

            print("🔍 [Places] Autocomplete '\(query)' → 收藏 \(favoriteResults.count) + 本地 \(mockResults.count) 筆")
        }
    }

    // MARK: - 地圖移動觸發搜尋（帶防抖動 + 距離檢查）

    /// 地圖停止移動時呼叫（對應 GMSMapViewDelegate.mapView(_:idleAt:)）
    /// 防抖 0.8 秒 + 移動超過 500m 才觸發
    func onMapIdle(at coordinate: CLLocationCoordinate2D) {
        mapDebounceTask?.cancel()

        mapDebounceTask = Task { @MainActor in
            // 防抖動等待 0.8 秒
            try? await Task.sleep(for: .seconds(mapDebounceInterval))

            guard !Task.isCancelled else { return }

            // 距離檢查：移動未超過 500m 則不觸發
            if let lastCoord = lastSearchedCoordinate {
                let distance = Geohash.distance(from: lastCoord, to: coordinate)
                if distance < minimumMoveDistance {
                    print("📍 [Places] 移動距離 \(Int(distance))m < \(Int(minimumMoveDistance))m，跳過搜尋")
                    return
                }
            }

            // 通過所有檢查，執行搜尋
            lastSearchedCoordinate = coordinate
            print("📍 [Places] 地圖 idle 觸發搜尋：(\(String(format: "%.4f", coordinate.latitude)), \(String(format: "%.4f", coordinate.longitude)))")

            // 透過 GeoCacheService 取得資料（自帶快取邏輯）
            let _ = await GeoCacheService.shared.fetchNearbyGyms(around: coordinate)
        }
    }

    // MARK: - Nearby Search（直接呼叫 Google API）

    /// Google Nearby Search — 僅在 GeoCacheService 快取未命中時呼叫
    func nearbySearch(coordinate: CLLocationCoordinate2D, radius: Double) async -> [Gym] {
        // === MOCK 模式（本地硬編碼資料，不需 API Key）===
        // TODO: 接入 Google Places API 後，在此加入 RemoteConfigService.shared.requestAPICall()
        //       熔斷檢查，並替換下方 Mock 邏輯
        print("📍 [Places] Nearby Search (mock) center=(\(String(format:"%.4f",coordinate.latitude)),\(String(format:"%.4f",coordinate.longitude))) radius=\(Int(radius))m")
        return GymDataProvider.shared.gyms
    }

    // MARK: - 清理

    func cancelAllTasks() {
        debounceTask?.cancel()
        mapDebounceTask?.cancel()
    }
}

// MARK: - Autocomplete 結果模型

struct PlaceAutocompleteResult: Identifiable {
    let id = UUID()
    let placeID: String
    let title: String
    let subtitle: String
}
