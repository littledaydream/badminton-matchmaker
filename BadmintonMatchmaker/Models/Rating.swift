import Foundation

// MARK: - 評分角色

enum RatingRole: String, Codable {
    case host = "host"
    case member = "member"

    var label: String {
        switch self {
        case .host: return "主揪"
        case .member: return "參加者"
        }
    }

    var behaviorLabel: String {
        switch self {
        case .host: return "資訊準確度"
        case .member: return "出席狀況"
        }
    }

    var behaviorDescription: String {
        switch self {
        case .host: return "場地、費用、程度、人數等圖文資訊是否正確"
        case .member: return "是否出席活動（準時或遲到皆視為完成）"
        }
    }

    var absentLabel: String {
        switch self {
        case .host: return "主揪缺席或遲到超過 10 分鐘"
        case .member: return "參加者未出席（放鳥）"
        }
    }
}

// MARK: - 評分模型

struct Rating: Identifiable, Codable {
    var id: String          // UUID
    var matchID: String
    var raterID: String
    var raterName: String
    var targetID: String
    var targetName: String
    var targetRole: RatingRole   // 被評者角色（決定評分維度）

    // 雙維度分數
    var behaviorScore: Double    // B：行為分（1-5）
    var attitudeScore: Double    // A：態度分（1-5）
    var finalScore: Double       // S = B*0.75 + A*0.25（或歸零 = 0）

    // 歸零 & 豁免
    var isAbsent: Bool           // 是否缺席/嚴重遲到
    var hasReportedInAdvance: Bool // 是否預先回報（豁免條款）

    var comment: String?
    var timestamp: Date

    // Backward compat
    var score: Int { Int(finalScore.rounded()) }

    // MARK: - 分數標籤

    var finalScoreLabel: String {
        switch finalScore {
        case 4.5...5.0: return "完美"
        case 3.5..<4.5: return "良好"
        case 2.5..<3.5: return "普通"
        case 1.0..<2.5: return "不佳"
        case 0..<1.0:   return "嚴重違規"
        default:         return "未知"
        }
    }
}
