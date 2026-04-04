import Foundation

/// 記憶最近 2 次開團設定，供快速複製
class MatchTemplateService {
    static let shared = MatchTemplateService()
    private let cacheKey = "match_templates_v1"
    private let maxTemplates = 2

    struct MatchTemplate: Codable, Identifiable {
        var id: String // UUID
        var gym: Gym   // 儲存完整球館資料（支援 Places API 動態搜尋的球館）
        var durationMinutes: Int // 記錄時長而非具體時間
        var startHour: Int // 記錄幾點開始（例如 19）
        var startMinute: Int // 記錄幾分（例如 0）
        var price: Int
        var minPlayers: Int
        var maxPlayers: Int
        var minLevelRaw: String?
        var maxLevelRaw: String?
        var courtNumber: String?
        var note: String?
        var shuttleTypeRaw: String?
        var parkingInfoRaw: String?
        var airConditioningRaw: String?
        var createdAt: Date

        // Backward compat computed properties
        var gymID: String { gym.id }
        var gymName: String { gym.name }

        var minLevel: SkillLevel? { minLevelRaw.flatMap { SkillLevel(rawValue: $0) } }
        var maxLevel: SkillLevel? { maxLevelRaw.flatMap { SkillLevel(rawValue: $0) } }
        var parkingInfo: ParkingInfo? { parkingInfoRaw.flatMap { ParkingInfo(rawValue: $0) } }
        var airConditioning: AirConditioning? { airConditioningRaw.flatMap { AirConditioning(rawValue: $0) } }

        /// 顯示摘要
        var summary: String {
            let timeStr = String(format: "%02d:%02d", startHour, startMinute)
            let durationHrs = durationMinutes / 60
            let durationStr = durationHrs > 0 ? "\(durationHrs)h" : "\(durationMinutes)m"
            return "\(gym.name)｜\(timeStr) \(durationStr)｜\(minPlayers)~\(maxPlayers)人｜NT$\(price)"
        }
    }

    private(set) var templates: [MatchTemplate] = []

    private init() {
        loadCache()
    }

    // MARK: - 儲存新模板

    func saveTemplate(from match: Match) {
        let duration = Int(match.endTime.timeIntervalSince(match.startTime) / 60)
        let cal = Calendar.current
        let hour = cal.component(.hour, from: match.startTime)
        let minute = cal.component(.minute, from: match.startTime)

        let template = MatchTemplate(
            id: UUID().uuidString,
            gym: match.gym,
            durationMinutes: duration,
            startHour: hour,
            startMinute: minute,
            price: match.price,
            minPlayers: match.minPlayers,
            maxPlayers: match.maxPlayers,
            minLevelRaw: match.minLevel?.rawValue,
            maxLevelRaw: match.maxLevel?.rawValue,
            courtNumber: match.courtNumber,
            note: match.note,
            shuttleTypeRaw: match.shuttleType,
            parkingInfoRaw: match.parkingInfo?.rawValue,
            airConditioningRaw: match.airConditioning?.rawValue,
            createdAt: Date()
        )

        // 移除同球館的舊模板（避免重複）
        templates.removeAll { $0.gymID == match.gym.id }

        // 加到最前面
        templates.insert(template, at: 0)

        // 只保留最近 maxTemplates 個
        if templates.count > maxTemplates {
            templates = Array(templates.prefix(maxTemplates))
        }

        saveCache()
    }

    // MARK: - 用模板填入開團表單

    func gym(for template: MatchTemplate) -> Gym? {
        template.gym // 直接回傳完整球館，不需要查 GymDataProvider
    }

    /// 計算下一個可用的開始時間：今天同時段（若超過 30 分鐘後）否則明天
    func nextStartDate(for template: MatchTemplate) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: Date())
        comps.hour = template.startHour
        comps.minute = template.startMinute
        comps.second = 0

        // 嘗試今天同時段
        if let todayDate = cal.date(from: comps), todayDate > Date().addingTimeInterval(1800) {
            return todayDate
        }

        // 今天已過 → 改用明天
        comps.day = (comps.day ?? 0) + 1
        return cal.date(from: comps) ?? Date().addingTimeInterval(86400)
    }

    func endDate(for template: MatchTemplate, startDate: Date) -> Date {
        startDate.addingTimeInterval(Double(template.durationMinutes) * 60)
    }

    // MARK: - Persistence

    private func loadCache() {
        guard let data = UserDefaults.standard.data(forKey: cacheKey),
              let decoded = try? JSONDecoder().decode([MatchTemplate].self, from: data) else {
            return
        }
        templates = decoded
    }

    private func saveCache() {
        if let data = try? JSONEncoder().encode(templates) {
            UserDefaults.standard.set(data, forKey: cacheKey)
        }
    }
}
