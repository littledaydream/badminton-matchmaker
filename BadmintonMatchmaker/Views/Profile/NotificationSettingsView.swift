import SwiftUI
import UserNotifications

struct NotificationSettingsView: View {
    @State private var matchReminder: Bool = UserDefaults.standard.bool(forKey: "notif_match_reminder")
    @State private var newMatchAlert: Bool = UserDefaults.standard.bool(forKey: "notif_new_match_alert")
    @State private var chatNotification: Bool = UserDefaults.standard.bool(forKey: "notif_chat")
    @State private var permissionStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        Form {
            // 通知權限狀態
            Section {
                HStack {
                    Image(systemName: permissionStatusIcon)
                        .foregroundStyle(permissionStatusColor)
                    Text(permissionStatusText)
                        .font(.subheadline)
                    Spacer()
                    if permissionStatus == .denied {
                        Button("前往設定") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .font(.caption)
                    }
                }
            } header: {
                Text("通知權限")
            }

            // 通知類型設定
            Section {
                Toggle(isOn: $matchReminder) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("活動提醒")
                            .font(.subheadline)
                        Text("活動開始前 1 小時通知")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .onChange(of: matchReminder) { _, newValue in
                    UserDefaults.standard.set(newValue, forKey: "notif_match_reminder")
                }

                Toggle(isOn: $newMatchAlert) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("新團通知")
                            .font(.subheadline)
                        Text("收藏球館有新團時通知")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .onChange(of: newMatchAlert) { _, newValue in
                    UserDefaults.standard.set(newValue, forKey: "notif_new_match_alert")
                }

                Toggle(isOn: $chatNotification) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("聊天通知")
                            .font(.subheadline)
                        Text("收到新訊息時通知")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .onChange(of: chatNotification) { _, newValue in
                    UserDefaults.standard.set(newValue, forKey: "notif_chat")
                }
            } header: {
                Text("通知類型")
            } footer: {
                Text("關閉後將不會收到對應類型的推播通知。")
            }
        }
        .navigationTitle("通知設定")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await checkPermission()
            await requestPermissionIfNeeded()
        }
    }

    // MARK: - 權限狀態

    private var permissionStatusIcon: String {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral:
            return "checkmark.circle.fill"
        case .denied:
            return "xmark.circle.fill"
        case .notDetermined:
            return "questionmark.circle.fill"
        @unknown default:
            return "questionmark.circle.fill"
        }
    }

    private var permissionStatusColor: Color {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral:
            return .green
        case .denied:
            return .red
        case .notDetermined:
            return .orange
        @unknown default:
            return .gray
        }
    }

    private var permissionStatusText: String {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral:
            return "通知已開啟"
        case .denied:
            return "通知已被關閉，請至系統設定開啟"
        case .notDetermined:
            return "尚未設定通知權限"
        @unknown default:
            return "未知狀態"
        }
    }

    private func checkPermission() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        await MainActor.run {
            permissionStatus = settings.authorizationStatus
        }
    }

    private func requestPermissionIfNeeded() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            do {
                let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
                await MainActor.run {
                    permissionStatus = granted ? .authorized : .denied
                }
                print("🔔 [Notification] 權限請求結果：\(granted ? "同意" : "拒絕")")
            } catch {
                print("⚠️ [Notification] 權限請求失敗：\(error.localizedDescription)")
            }
        }
    }
}

#Preview {
    NavigationStack {
        NotificationSettingsView()
    }
}
