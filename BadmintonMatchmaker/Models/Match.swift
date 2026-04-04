import Foundation

enum MatchStatus: String, Codable {
    case open = "開放中"
    case full = "已額滿"
    case completed = "已結束"
    case cancelled = "已取消"
    case expired = "已流團"

    var color: String {
        switch self {
        case .open: return "green"
        case .full: return "orange"
        case .completed: return "gray"
        case .cancelled: return "red"
        case .expired: return "gray"
        }
    }
}

// MARK: - 停車資訊
enum ParkingInfo: String, Codable, CaseIterable {
    case free = "免費停車"
    case paid = "付費停車"
    case nearby = "附近有停車場"
    case none = "無停車場"

    var displayName: String { rawValue }

    var icon: String {
        switch self {
        case .free: return "🅿️"
        case .paid: return "💰"
        case .nearby: return "📍"
        case .none: return "🚫"
        }
    }

    /// 卡片上的簡短標籤
    var shortLabel: String {
        switch self {
        case .free: return "免費"
        case .paid: return "付費"
        case .nearby: return "附近"
        case .none: return "無"
        }
    }
}

// MARK: - 冷氣
enum AirConditioning: String, Codable, CaseIterable {
    case yes = "有冷氣"
    case no = "無冷氣"

    var displayName: String { rawValue }

    var icon: String {
        switch self {
        case .yes: return "❄️"
        case .no: return "🌡️"
        }
    }
}

/// 線下報名者（非 app 用戶）
struct GuestPlayer: Identifiable, Codable, Hashable {
    var id: String // UUID
    var name: String
    var addedByUserID: String // 誰加的（主揪或帶朋友的人）
    var addedByName: String
}

struct Match: Identifiable, Codable {
    var id: String
    var gym: Gym
    var hostID: String
    var hostName: String
    var startTime: Date
    var endTime: Date
    var price: Int
    var playerIDs: [String]
    var guestPlayers: [GuestPlayer]
    var minPlayers: Int
    var maxPlayers: Int
    var status: MatchStatus
    var minLevel: SkillLevel?
    var maxLevel: SkillLevel?
    var teamName: String?
    var courtNumber: String?
    var note: String?
    var shuttleType: String?
    var parkingInfo: ParkingInfo?
    var airConditioning: AirConditioning?

    /// 總參加人數（app 用戶 + 線下報名）
    var totalPlayerCount: Int {
        playerIDs.count + guestPlayers.count
    }

    var spotsLeft: Int {
        max(0, maxPlayers - totalPlayerCount)
    }

    var isFull: Bool {
        totalPlayerCount >= maxPlayers
    }

    var canCancel: Bool {
        let twoHoursBefore = startTime.addingTimeInterval(-2 * 3600)
        return Date() < twoHoursBefore
    }

    /// 人數需求描述文字
    var capacityText: String {
        "\(minPlayers)~\(maxPlayers) 人"
    }

    /// 是否已達最低開打人數
    var hasMinimumPlayers: Bool {
        totalPlayerCount >= minPlayers
    }

    // MARK: - 流團機制

    /// 最低開打人數（使用團主設定）
    var minimumPlayers: Int { minPlayers }

    /// 主揪可取消截止時間（開始前 2 小時）
    var cancelDeadline: Date {
        startTime.addingTimeInterval(-2 * 3600)
    }

    /// 自動流團截止時間（開始前 1 小時）
    var autoExpireDeadline: Date {
        startTime.addingTimeInterval(-1 * 3600)
    }

    /// 是否已達流團條件
    var isExpired: Bool {
        Date() >= autoExpireDeadline && totalPlayerCount < minPlayers
    }

    /// 主揪是否還能取消
    var hostCanCancel: Bool {
        Date() < cancelDeadline
    }

    /// 距離截止的倒數計時文字
    var timeUntilDeadline: String {
        let now = Date()
        guard now < cancelDeadline else { return "已過取消期限" }
        let interval = cancelDeadline.timeIntervalSince(now)
        let hours = Int(interval) / 3600
        let minutes = (Int(interval) % 3600) / 60
        if hours > 0 {
            return "距取消期限還有 \(hours) 小時 \(minutes) 分鐘"
        } else {
            return "距取消期限還有 \(minutes) 分鐘"
        }
    }

    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.dateFormat = "M/d (EEE)"
        return formatter.string(from: startTime)
    }

    var formattedTimeRange: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let start = formatter.string(from: startTime)
        let end = formatter.string(from: endTime)
        return "\(start) - \(end)"
    }

    var formattedPrice: String {
        "NT$\(price)"
    }
}
