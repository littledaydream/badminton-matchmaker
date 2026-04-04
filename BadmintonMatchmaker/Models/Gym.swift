import Foundation
import CoreLocation

struct Gym: Identifiable, Codable, Hashable {
    var id: String // place_id
    var name: String
    var address: String
    var latitude: Double
    var longitude: Double
    var photoURL: String?

    /// 優先使用 geocode 校正後的精確座標，否則用預設座標
    var coordinate: CLLocationCoordinate2D {
        GymGeocodeService.shared.coordinate(for: self)
    }

    /// 原始（未校正）座標
    var rawCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// 從地址前綴解析城市名
    var city: String {
        let cities = ["台北市", "新北市", "桃園市", "台中市", "台南市", "高雄市",
                      "新竹市", "新竹縣", "嘉義市", "嘉義縣", "基隆市",
                      "宜蘭縣", "花蓮縣", "台東縣", "屏東縣",
                      "彰化縣", "南投縣", "雲林縣", "苗栗縣"]
        return cities.first(where: { address.hasPrefix($0) }) ?? "其他"
    }

    /// 可篩選的城市列表（北到南）
    static let allCities = ["台北市", "新北市", "桃園市", "新竹市", "新竹縣",
                             "台中市", "嘉義市", "台南市", "高雄市"]
}
