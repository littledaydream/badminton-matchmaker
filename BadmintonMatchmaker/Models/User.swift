import Foundation

// MARK: - 台灣羽球推廣協會 程度分級制度（18 級 + 教練）

enum SkillLevel: String, CaseIterable, Codable, Identifiable {
    // 新手階（級數 1-3）
    case beginner1 = "新手階 Lv.1"
    case beginner2 = "新手階 Lv.2"
    case beginner3 = "新手階 Lv.3"

    // 初階（級數 4-5）
    case elementary4 = "初階 Lv.4"
    case elementary5 = "初階 Lv.5"

    // 初中階（級數 6-7）
    case lowerIntermediate6 = "初中階 Lv.6"
    case lowerIntermediate7 = "初中階 Lv.7"

    // 中階（級數 8-9）
    case intermediate8 = "中階 Lv.8"
    case intermediate9 = "中階 Lv.9"

    // 中進階（級數 10-12）
    case upperIntermediate10 = "中進階 Lv.10"
    case upperIntermediate11 = "中進階 Lv.11"
    case upperIntermediate12 = "中進階 Lv.12"

    // 高階（級數 13-15）
    case advanced13 = "高階 Lv.13"
    case advanced14 = "高階 Lv.14"
    case advanced15 = "高階 Lv.15"

    // 職業級（級數 16-18）
    case professional16 = "職業級 Lv.16"
    case professional17 = "職業級 Lv.17"
    case professional18 = "職業級 Lv.18"

    // 教練
    case coach = "教練"

    var id: String { rawValue }

    /// 簡短顯示（用於標籤、清單）
    var shortLabel: String {
        switch self {
        case .beginner1: return "Lv.1"
        case .beginner2: return "Lv.2"
        case .beginner3: return "Lv.3"
        case .elementary4: return "Lv.4"
        case .elementary5: return "Lv.5"
        case .lowerIntermediate6: return "Lv.6"
        case .lowerIntermediate7: return "Lv.7"
        case .intermediate8: return "Lv.8"
        case .intermediate9: return "Lv.9"
        case .upperIntermediate10: return "Lv.10"
        case .upperIntermediate11: return "Lv.11"
        case .upperIntermediate12: return "Lv.12"
        case .advanced13: return "Lv.13"
        case .advanced14: return "Lv.14"
        case .advanced15: return "Lv.15"
        case .professional16: return "Lv.16"
        case .professional17: return "Lv.17"
        case .professional18: return "Lv.18"
        case .coach: return "教練"
        }
    }

    /// 階段名稱
    var stageName: String {
        switch self {
        case .beginner1, .beginner2, .beginner3: return "新手階"
        case .elementary4, .elementary5: return "初階"
        case .lowerIntermediate6, .lowerIntermediate7: return "初中階"
        case .intermediate8, .intermediate9: return "中階"
        case .upperIntermediate10, .upperIntermediate11, .upperIntermediate12: return "中進階"
        case .advanced13, .advanced14, .advanced15: return "高階"
        case .professional16, .professional17, .professional18: return "職業級"
        case .coach: return "教練"
        }
    }

    /// 對應顏色
    var stageColor: String {
        switch self {
        case .beginner1, .beginner2, .beginner3: return "pink"
        case .elementary4, .elementary5: return "yellow"
        case .lowerIntermediate6, .lowerIntermediate7: return "green"
        case .intermediate8, .intermediate9: return "cyan"
        case .upperIntermediate10, .upperIntermediate11, .upperIntermediate12: return "blue"
        case .advanced13, .advanced14, .advanced15: return "purple"
        case .professional16, .professional17, .professional18: return "red"
        case .coach: return "orange"
        }
    }

    var icon: String {
        switch self {
        case .beginner1, .beginner2, .beginner3: return "🔰"
        case .elementary4, .elementary5: return "🏸"
        case .lowerIntermediate6, .lowerIntermediate7: return "🏸"
        case .intermediate8, .intermediate9: return "💪"
        case .upperIntermediate10, .upperIntermediate11, .upperIntermediate12: return "⭐"
        case .advanced13, .advanced14, .advanced15: return "🔥"
        case .professional16, .professional17, .professional18: return "🏆"
        case .coach: return "🎓"
        }
    }

    /// 程度說明
    var levelDescription: String {
        switch self {
        case .beginner1: return "剛開始接觸羽球，需要學習基本握拍與發球"
        case .beginner2: return "可以基本對打但經常失誤，缺乏穩定性"
        case .beginner3: return "能勉強一來一回打到20球，略能看出球路"
        case .elementary4: return "清楚正確握拍方式，能交叉步到位打球"
        case .elementary5: return "高遠球已穩固動作，基本可回到後場"
        case .lowerIntermediate6: return "清楚正確挑球、切球動作，動作穩定不緊張"
        case .lowerIntermediate7: return "切球、挑球動作已穩定，開始有方向控制能力"
        case .intermediate8: return "具備不錯的正手及反手擊球穩定性"
        case .intermediate9: return "場感到位且對於球路的變化有八成以上判斷力"
        case .upperIntermediate10: return "腳步已生根並且能夠運用在比賽中"
        case .upperIntermediate11: return "技術穩定，在實戰中可靈活運用各種球路"
        case .upperIntermediate12: return "具有較完整的比賽戰術觀念及體能"
        case .advanced13: return "各項球技穩定且靈活，具有高水準的實戰能力"
        case .advanced14: return "技術頂尖，搶攻及防守節奏變化豐富"
        case .advanced15: return "進入半專業水準，攻守兼備且戰術靈活"
        case .professional16: return "勤練體能、戰術，參與並能在大小比賽中勝出"
        case .professional17: return "甲組、國家代表隊選手級別"
        case .professional18: return "國際賽事代表級別，最頂尖的業餘/職業選手"
        case .coach: return "具教練資格，可指導各級別球員"
        }
    }

    /// 級數數字（排序用）
    var levelNumber: Int {
        switch self {
        case .beginner1: return 1
        case .beginner2: return 2
        case .beginner3: return 3
        case .elementary4: return 4
        case .elementary5: return 5
        case .lowerIntermediate6: return 6
        case .lowerIntermediate7: return 7
        case .intermediate8: return 8
        case .intermediate9: return 9
        case .upperIntermediate10: return 10
        case .upperIntermediate11: return 11
        case .upperIntermediate12: return 12
        case .advanced13: return 13
        case .advanced14: return 14
        case .advanced15: return 15
        case .professional16: return 16
        case .professional17: return 17
        case .professional18: return 18
        case .coach: return 99
        }
    }

    // MARK: - 分組（給 Picker 用）

    /// 所有階段分組
    static var groupedLevels: [(stage: String, levels: [SkillLevel])] {
        [
            ("新手階（Lv.1-3）", [.beginner1, .beginner2, .beginner3]),
            ("初階（Lv.4-5）", [.elementary4, .elementary5]),
            ("初中階（Lv.6-7）", [.lowerIntermediate6, .lowerIntermediate7]),
            ("中階（Lv.8-9）", [.intermediate8, .intermediate9]),
            ("中進階（Lv.10-12）", [.upperIntermediate10, .upperIntermediate11, .upperIntermediate12]),
            ("高階（Lv.13-15）", [.advanced13, .advanced14, .advanced15]),
            ("職業級（Lv.16-18）", [.professional16, .professional17, .professional18]),
            ("教練", [.coach]),
        ]
    }
}

struct AppUser: Identifiable, Codable, Hashable {
    var id: String
    var displayName: String
    var avatarURL: String?
    var skillLevel: SkillLevel
    var creditRating: Double
    var joinedCount: Int
    var createdAt: Date

    var creditColor: String {
        if creditRating >= 4.5 { return "green" }
        else if creditRating >= 3.5 { return "orange" }
        else { return "red" }
    }

    var canJoinPopularMatch: Bool {
        creditRating >= 3.5
    }
}
