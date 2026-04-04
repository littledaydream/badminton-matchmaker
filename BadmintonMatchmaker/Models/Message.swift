import Foundation

struct ChatRoom: Identifiable, Codable, Hashable {
    var id: String // matchID
    var matchTitle: String
    var hostID: String
    var matchEndTime: Date
    var lastMessage: String?
    var lastMessageTime: Date?
    var participantIDs: [String]
    var kickedUserIDs: [String]
    var unreadCount: Int

    /// 聊天室是否已過期（活動結束後 1 天）
    var isExpired: Bool {
        Date() > matchEndTime.addingTimeInterval(24 * 3600)
    }

    /// 距離聊天室關閉的倒數文字
    var expiryText: String? {
        let closeTime = matchEndTime.addingTimeInterval(24 * 3600)
        guard Date() < closeTime else { return "聊天室已關閉" }
        // 只有活動結束後才顯示
        guard Date() > matchEndTime else { return nil }
        let interval = closeTime.timeIntervalSince(Date())
        let hours = Int(interval) / 3600
        let minutes = (Int(interval) % 3600) / 60
        if hours > 0 {
            return "聊天室將在 \(hours) 小時 \(minutes) 分鐘後關閉"
        } else {
            return "聊天室將在 \(minutes) 分鐘後關閉"
        }
    }
}

struct Message: Identifiable, Codable {
    var id: String
    var chatRoomID: String
    var senderID: String
    var senderName: String
    var content: String
    var timestamp: Date

    var formattedTime: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: timestamp)
    }
}
