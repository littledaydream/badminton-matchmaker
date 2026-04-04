import Foundation
import UIKit
import UserNotifications
import FirebaseAuth
import FirebaseMessaging

/// 推播通知統一管理
class NotificationService: NSObject, ObservableObject {
    static let shared = NotificationService()

    private override init() {
        super.init()
    }

    // MARK: - 初始化（在 AppDelegate 中呼叫）

    func configure() {
        UNUserNotificationCenter.current().delegate = self
        Messaging.messaging().delegate = self
    }

    // MARK: - 請求通知權限

    func requestPermission() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .badge, .sound])
            if granted {
                await MainActor.run {
                    UIApplication.shared.registerForRemoteNotifications()
                }
                print("🔔 [Notification] 用戶同意推播")
            } else {
                print("🔕 [Notification] 用戶拒絕推播")
            }
            return granted
        } catch {
            print("⚠️ [Notification] 請求權限失敗：\(error)")
            return false
        }
    }

    // MARK: - 儲存 FCM Token 到 Firestore

    func syncFCMTokenIfNeeded() {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        Messaging.messaging().token { token, error in
            if let error {
                print("⚠️ [FCM] 取得 token 失敗：\(error)")
                return
            }
            guard let token else { return }
            Task {
                try? await FirestoreService.shared.saveFCMToken(uid: uid, token: token)
                print("✅ [FCM] Token 已同步至 Firestore")
            }
        }
    }

    // MARK: - 登出時移除 Token

    func removeTokenOnSignOut() {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        Task {
            try? await FirestoreService.shared.removeFCMToken(uid: uid)
            print("✅ [FCM] Token 已移除")
        }
    }

    // MARK: - 本地通知（活動提醒）

    func scheduleMatchReminder(matchID: String, gymName: String, startTime: Date) {
        // 活動前 1 小時提醒
        let reminderDate = startTime.addingTimeInterval(-3600)
        guard reminderDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "活動即將開始 🏸"
        content.body = "\(gymName) 的活動將在 1 小時後開始，記得準時到場！"
        content.sound = .default
        content.userInfo = ["matchID": matchID]

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: reminderDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)

        let request = UNNotificationRequest(
            identifier: "match_reminder_\(matchID)",
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                print("⚠️ [Notification] 排程失敗：\(error)")
            } else {
                print("🔔 [Notification] 已排程活動提醒：\(gymName)")
            }
        }
    }

    /// 取消活動提醒
    func cancelMatchReminder(matchID: String) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ["match_reminder_\(matchID)"])
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension NotificationService: UNUserNotificationCenterDelegate {
    /// App 在前景時收到通知 → 顯示橫幅
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        return [.banner, .sound, .badge]
    }

    /// 用戶點擊通知
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        print("🔔 [Notification] 用戶點擊通知：\(userInfo)")
        // TODO: 根據 userInfo 導航到對應頁面
    }
}

// MARK: - MessagingDelegate

extension NotificationService: MessagingDelegate {
    /// FCM Token 更新時自動同步
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let token = fcmToken else { return }
        print("🔑 [FCM] Token 已更新：\(token.prefix(20))...")

        guard let uid = Auth.auth().currentUser?.uid else { return }
        Task {
            try? await FirestoreService.shared.saveFCMToken(uid: uid, token: token)
        }
    }
}
