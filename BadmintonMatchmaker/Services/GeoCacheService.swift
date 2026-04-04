import Foundation
import CoreLocation

// MARK: - 第2項：Firebase 地理快取層 (Firestore Geo-Caching)
// 邏輯：先查本地 → 再查 Firestore → 最後才打 Google API

@Observable
class GeoCacheService {
    static let shared = GeoCacheService()

    /// 快取的球館資料（記憶體層）
    private var memoryCache: [String: CachedGymRegion] = [:]

    /// Geohash 精度（6 位 ≈ 1.2km x 0.6km 格子）
    private let geohashPrecision = 6

    /// 搜尋半徑（公尺）
    let searchRadiusMeters: Double = 2000

    private init() {}

    // MARK: - 主入口：取得附近球館

    /// 先查快取，無資料時才呼叫 Google API
    /// - Parameters:
    ///   - coordinate: 中心座標
    ///   - forceRefresh: 強制跳過快取
    /// - Returns: 球館列表
    func fetchNearbyGyms(
        around coordinate: CLLocationCoordinate2D,
        forceRefresh: Bool = false
    ) async -> [Gym] {
        let hash = Geohash.encode(latitude: coordinate.latitude,
                                  longitude: coordinate.longitude,
                                  precision: geohashPrecision)

        // Step 1: 查記憶體快取
        if !forceRefresh, let cached = memoryCache[hash], !cached.isExpired {
            print("✅ [GeoCache] 記憶體命中 hash=\(hash)，\(cached.gyms.count) 筆")
            return cached.gyms
        }

        // Step 2: 查 Firestore 快取
        // TODO: Firebase 接入後啟用
        // let firestoreGyms = await fetchFromFirestore(geohash: hash)
        // if !firestoreGyms.isEmpty {
        //     memoryCache[hash] = CachedGymRegion(gyms: firestoreGyms)
        //     return firestoreGyms
        // }

        // Step 3: Mock 模式 — 使用本地資料
        // TODO: Firebase 接入後改為呼叫 Google Nearby Search，並回寫 Firestore
        let mockGyms = fetchFromMockData(around: coordinate)
        memoryCache[hash] = CachedGymRegion(gyms: mockGyms)
        print("📍 [GeoCache] Mock 資料載入 hash=\(hash)，\(mockGyms.count) 筆")
        return mockGyms

        // === Firebase 接入後的完整流程 ===
        // Step 3 (替換): 呼叫 Google Nearby Search
        // guard RemoteConfigService.shared.requestAPICall() else {
        //     return memoryCache[hash]?.gyms ?? []
        // }
        // let googleGyms = await PlacesService.shared.nearbySearch(
        //     coordinate: coordinate, radius: searchRadiusMeters
        // )
        //
        // Step 4: 回寫 Firestore
        // await writeToFirestore(gyms: googleGyms, geohash: hash)
        //
        // Step 5: 更新記憶體快取
        // memoryCache[hash] = CachedGymRegion(gyms: googleGyms)
        // return googleGyms
    }

    // MARK: - Mock Data 查詢

    private func fetchFromMockData(around center: CLLocationCoordinate2D) -> [Gym] {
        let centerLocation = CLLocation(latitude: center.latitude, longitude: center.longitude)
        return GymDataProvider.shared.gyms.filter { gym in
            let gymLocation = CLLocation(latitude: gym.latitude, longitude: gym.longitude)
            return centerLocation.distance(from: gymLocation) <= searchRadiusMeters
        }
    }

    // MARK: - Firestore 操作（Firebase 接入後啟用）

    /*
    private func fetchFromFirestore(geohash: String) async -> [Gym] {
        let db = Firestore.firestore()
        let snapshot = try? await db.collection("cached_gyms")
            .whereField("geohash", isGreaterThanOrEqualTo: geohash)
            .whereField("geohash", isLessThan: geohash + "~")
            .getDocuments()

        return snapshot?.documents.compactMap { doc -> Gym? in
            try? doc.data(as: Gym.self)
        } ?? []
    }

    private func writeToFirestore(gyms: [Gym], geohash: String) async {
        let db = Firestore.firestore()
        let batch = db.batch()

        for gym in gyms {
            let ref = db.collection("cached_gyms").document(gym.id)
            var data = try! Firestore.Encoder().encode(gym)
            data["geohash"] = geohash
            data["cached_at"] = FieldValue.serverTimestamp()
            batch.setData(data, forDocument: ref, merge: true)
        }

        try? await batch.commit()
    }
    */

    // MARK: - 快取清除

    func clearMemoryCache() {
        memoryCache.removeAll()
    }
}

// MARK: - 快取資料容器

struct CachedGymRegion {
    let gyms: [Gym]
    let cachedAt: Date

    /// 快取有效期 30 分鐘
    var isExpired: Bool {
        Date().timeIntervalSince(cachedAt) > 30 * 60
    }

    init(gyms: [Gym], cachedAt: Date = Date()) {
        self.gyms = gyms
        self.cachedAt = cachedAt
    }
}

// MARK: - Geohash 編碼器

enum Geohash {
    private static let base32 = Array("0123456789bcdefghjkmnpqrstuvwxyz")

    /// 將經緯度編碼為 Geohash 字串
    static func encode(latitude: Double, longitude: Double, precision: Int = 6) -> String {
        var latRange = (-90.0, 90.0)
        var lonRange = (-180.0, 180.0)
        var isEvenBit = true
        var hash = ""
        var bits = 0
        var charIndex = 0

        while hash.count < precision {
            if isEvenBit {
                let mid = (lonRange.0 + lonRange.1) / 2
                if longitude >= mid {
                    charIndex = charIndex * 2 + 1
                    lonRange.0 = mid
                } else {
                    charIndex = charIndex * 2
                    lonRange.1 = mid
                }
            } else {
                let mid = (latRange.0 + latRange.1) / 2
                if latitude >= mid {
                    charIndex = charIndex * 2 + 1
                    latRange.0 = mid
                } else {
                    charIndex = charIndex * 2
                    latRange.1 = mid
                }
            }

            isEvenBit.toggle()
            bits += 1

            if bits == 5 {
                hash.append(base32[charIndex])
                bits = 0
                charIndex = 0
            }
        }

        return hash
    }

    /// 計算兩個座標之間的距離（公尺）
    static func distance(from coord1: CLLocationCoordinate2D, to coord2: CLLocationCoordinate2D) -> Double {
        let loc1 = CLLocation(latitude: coord1.latitude, longitude: coord1.longitude)
        let loc2 = CLLocation(latitude: coord2.latitude, longitude: coord2.longitude)
        return loc1.distance(from: loc2)
    }
}
