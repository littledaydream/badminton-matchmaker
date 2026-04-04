import Foundation
import CoreLocation

/// 使用 Apple CLGeocoder（免費）把球館地址轉為精確座標
/// 結果快取在 UserDefaults，只需 geocode 一次
class GymGeocodeService {
    static let shared = GymGeocodeService()

    private let cacheKey = "geocoded_gyms_v1"
    private let geocoder = CLGeocoder()
    private var cache: [String: [Double]] = [:] // gymID -> [lat, lng]

    init() {
        loadCache()
    }

    // MARK: - 取得精確座標

    /// 回傳精確座標（若有快取），否則回傳原始座標
    func coordinate(for gym: Gym) -> CLLocationCoordinate2D {
        if let cached = cache[gym.id] {
            return CLLocationCoordinate2D(latitude: cached[0], longitude: cached[1])
        }
        // 必須用 rawCoordinate，避免與 Gym.coordinate 無限遞迴
        return gym.rawCoordinate
    }

    /// 更新 Gym 的座標為精確版本
    func correctedGym(_ gym: Gym) -> Gym {
        guard let cached = cache[gym.id] else { return gym }
        var corrected = gym
        corrected.latitude = cached[0]
        corrected.longitude = cached[1]
        return corrected
    }

    // MARK: - 批量 Geocode

    /// 背景批量 geocode 所有未快取的球館
    func geocodeAllIfNeeded(gyms: [Gym]) {
        let uncached = gyms.filter { cache[$0.id] == nil }
        guard !uncached.isEmpty else {
            print("✅ [Geocode] 所有 \(gyms.count) 間球館已有精確座標")
            return
        }

        print("📍 [Geocode] 開始校正 \(uncached.count) 間球館座標...")

        Task {
            for (i, gym) in uncached.enumerated() {
                do {
                    // CLGeocoder 需要間隔呼叫，避免被限速
                    try await Task.sleep(for: .milliseconds(500))

                    let placemarks = try await geocoder.geocodeAddressString(gym.address)
                    if let location = placemarks.first?.location {
                        let lat = location.coordinate.latitude
                        let lng = location.coordinate.longitude

                        // 確認在台灣範圍內
                        if lat > 21.5 && lat < 26.0 && lng > 119.5 && lng < 122.5 {
                            cache[gym.id] = [lat, lng]
                            print("  [\(i+1)/\(uncached.count)] ✅ \(gym.name): \(String(format: "%.6f", lat)), \(String(format: "%.6f", lng))")
                        } else {
                            print("  [\(i+1)/\(uncached.count)] ⚠️ \(gym.name): 超出範圍")
                        }
                    } else {
                        print("  [\(i+1)/\(uncached.count)] ❌ \(gym.name): 無結果")
                    }
                } catch {
                    print("  [\(i+1)/\(uncached.count)] ❌ \(gym.name): \(error.localizedDescription)")
                }

                // 每 10 筆存一次，避免中斷遺失
                if (i + 1) % 10 == 0 {
                    saveCache()
                }
            }

            saveCache()
            print("✅ [Geocode] 完成！已校正 \(cache.count)/\(gyms.count) 間球館")
        }
    }

    // MARK: - 快取

    private func loadCache() {
        if let data = UserDefaults.standard.data(forKey: cacheKey),
           let decoded = try? JSONDecoder().decode([String: [Double]].self, from: data) {
            cache = decoded
            print("📍 [Geocode] 載入 \(cache.count) 筆座標快取")
        }
    }

    private func saveCache() {
        if let data = try? JSONEncoder().encode(cache) {
            UserDefaults.standard.set(data, forKey: cacheKey)
        }
    }
}
