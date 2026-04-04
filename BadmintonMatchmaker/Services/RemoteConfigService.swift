import Foundation
import SwiftUI
import FirebaseRemoteConfig

// MARK: - 第5項：異常帳單熔斷 (Safety Kill-switch)
// Firebase Remote Config 整合

@Observable
class RemoteConfigService {
    static let shared = RemoteConfigService()

    /// 地圖搜尋功能總開關（Remote Config key: "enable_map_search"）
    var isMapSearchEnabled: Bool = true

    /// Places API 開關（Remote Config key: "enable_places_api"）
    var isPlacesAPIEnabled: Bool = true

    /// 維護模式訊息（Remote Config key: "maintenance_message"）
    var maintenanceMessage: String = ""

    /// 每日 API 呼叫上限（Remote Config key: "daily_api_call_limit"）
    var dailyAPICallLimit: Int = 500

    /// 本地計數器：今日已呼叫次數
    private(set) var todayAPICallCount: Int = 0
    private var lastResetDate: Date = .distantPast

    private init() {
        resetDailyCounterIfNeeded()
    }

    // MARK: - 核心判斷：是否允許呼叫 API

    var canCallAPI: Bool {
        resetDailyCounterIfNeeded()
        return isMapSearchEnabled
            && isPlacesAPIEnabled
            && todayAPICallCount < dailyAPICallLimit
    }

    /// 每次呼叫 API 前，先調用此方法檢查 + 計數
    /// - Returns: true 表示允許，false 表示熔斷
    func requestAPICall() -> Bool {
        resetDailyCounterIfNeeded()

        guard canCallAPI else {
            print("⚠️ [RemoteConfig] API 熔斷中：search=\(isMapSearchEnabled), places=\(isPlacesAPIEnabled), count=\(todayAPICallCount)/\(dailyAPICallLimit)")
            return false
        }

        todayAPICallCount += 1
        saveCallCount()

        // 接近上限時發出警告
        if todayAPICallCount >= Int(Double(dailyAPICallLimit) * 0.8) {
            print("⚠️ [RemoteConfig] API 呼叫次數已達 \(todayAPICallCount)/\(dailyAPICallLimit)，即將觸發熔斷")
        }

        return true
    }

    // MARK: - Firebase Remote Config 讀取

    func fetchRemoteConfig() async {
        let config = RemoteConfig.remoteConfig()

        // 設定預設值
        config.setDefaults([
            "enable_map_search": true as NSObject,
            "enable_places_api": true as NSObject,
            "maintenance_message": "" as NSObject,
            "daily_api_call_limit": 500 as NSObject,
        ])

        // 開發模式：最小抓取間隔 0 秒
        let settings = RemoteConfigSettings()
        #if DEBUG
        settings.minimumFetchInterval = 0
        #else
        settings.minimumFetchInterval = 3600
        #endif
        config.configSettings = settings

        do {
            let status = try await config.fetchAndActivate()
            isMapSearchEnabled = config["enable_map_search"].boolValue
            isPlacesAPIEnabled = config["enable_places_api"].boolValue
            maintenanceMessage = config["maintenance_message"].stringValue
            dailyAPICallLimit = config["daily_api_call_limit"].numberValue.intValue

            print("📡 [RemoteConfig] 已從 Firebase 載入 (status: \(status))")
            print("   - map_search: \(isMapSearchEnabled), places_api: \(isPlacesAPIEnabled), limit: \(dailyAPICallLimit)")
        } catch {
            print("⚠️ [RemoteConfig] Firebase 讀取失敗，使用預設值：\(error.localizedDescription)")
        }
    }

    // MARK: - 本地持久化呼叫次數

    private func saveCallCount() {
        UserDefaults.standard.set(todayAPICallCount, forKey: "api_call_count")
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "api_call_date")
    }

    private func resetDailyCounterIfNeeded() {
        let lastTimestamp = UserDefaults.standard.double(forKey: "api_call_date")
        let lastDate = Date(timeIntervalSince1970: lastTimestamp)

        if !Calendar.current.isDateInToday(lastDate) {
            todayAPICallCount = 0
            saveCallCount()
        } else {
            todayAPICallCount = UserDefaults.standard.integer(forKey: "api_call_count")
        }
    }
}

// MARK: - 維護模式 View（熔斷時顯示）

struct MaintenanceView: View {
    let message: String

    var body: some View {
        ContentUnavailableView {
            Label("系統維護中", systemImage: "wrench.and.screwdriver")
        } description: {
            Text(message.isEmpty ? "地圖搜尋功能暫時停用，請稍後再試" : message)
        } actions: {
            Button("重新整理") {
                Task {
                    await RemoteConfigService.shared.fetchRemoteConfig()
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

// MARK: - API 用量指示器（Debug 用）

struct APIUsageBadge: View {
    let current: Int
    let limit: Int

    private var percentage: Double {
        guard limit > 0 else { return 0 }
        return Double(current) / Double(limit)
    }

    private var color: Color {
        if percentage >= 0.9 { return .red }
        if percentage >= 0.7 { return .orange }
        return .green
    }

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text("\(current)/\(limit)")
                .font(.caption2)
                .monospacedDigit()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
    }
}
