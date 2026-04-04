import Foundation
import SwiftUI
import FirebaseAuth
import FirebaseFirestore

@Observable
class ChatViewModel {
    var chatRooms: [ChatRoom] = []
    var currentMessages: [Message] = []
    var messageText = ""
    var isLoading = false

    private let firestore = FirestoreService.shared
    private var messageListener: ListenerRegistration?

    init() {
        loadChatRooms()
    }

    deinit {
        messageListener?.remove()
    }

    private var currentUserID: String {
        Auth.auth().currentUser?.uid ?? ""
    }

    private var currentUserName: String {
        Auth.auth().currentUser?.displayName ?? "球友"
    }

    func loadChatRooms() {
        // ChatRooms 由 MatchDetailView 進入聊天時建立
        // 已建立的聊天室保留在記憶體中
    }

    /// 建立或取得聊天室（從 Match 衍生）
    func ensureChatRoom(for match: Match) -> ChatRoom {
        if let existing = chatRooms.first(where: { $0.id == match.id }) {
            return existing
        }
        let room = ChatRoom(
            id: match.id,
            matchTitle: "\(match.gym.name) - \(match.formattedDate)",
            hostID: match.hostID,
            matchEndTime: match.endTime,
            lastMessage: nil,
            lastMessageTime: nil,
            participantIDs: match.playerIDs,
            kickedUserIDs: [],
            unreadCount: 0
        )
        chatRooms.append(room)
        return room
    }

    /// 有效的聊天室（未過期）
    var activeChatRooms: [ChatRoom] {
        chatRooms.filter { !$0.isExpired }
    }

    /// 已過期的聊天室
    var expiredChatRooms: [ChatRoom] {
        chatRooms.filter { $0.isExpired }
    }

    // MARK: - 即時監聽訊息

    func loadMessages(for roomID: String) {
        messageListener?.remove()
        messageListener = firestore.listenToMessages(matchID: roomID) { [weak self] msgs in
            self?.currentMessages = msgs
        }
    }

    func sendMessage(to roomID: String) {
        guard !messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        // 檢查聊天室是否已過期
        guard let room = chatRooms.first(where: { $0.id == roomID }),
              !room.isExpired else { return }

        // 檢查是否被踢出
        guard !isKicked(in: roomID) else { return }

        let message = Message(
            id: "msg_\(UUID().uuidString.prefix(8))",
            chatRoomID: roomID,
            senderID: currentUserID,
            senderName: currentUserName,
            content: messageText,
            timestamp: Date()
        )

        currentMessages.append(message)

        // Update chat room preview
        if let idx = chatRooms.firstIndex(where: { $0.id == roomID }) {
            chatRooms[idx].lastMessage = messageText
            chatRooms[idx].lastMessageTime = Date()
        }

        messageText = ""

        // 寫入 Firestore
        Task {
            do {
                try await firestore.sendMessage(message)
            } catch {
                print("⚠️ [Chat] 發送訊息失敗：\(error)")
            }
        }
    }

    func isCurrentUser(_ message: Message) -> Bool {
        message.senderID == currentUserID
    }

    /// 是否為該聊天室的主揪
    func isHost(for roomID: String) -> Bool {
        guard let room = chatRooms.first(where: { $0.id == roomID }) else { return false }
        return room.hostID == currentUserID
    }

    /// 當前用戶是否被踢出此聊天室
    func isKicked(in roomID: String) -> Bool {
        guard let room = chatRooms.first(where: { $0.id == roomID }) else { return false }
        return room.kickedUserIDs.contains(currentUserID)
    }

    // MARK: - 踢除騷擾者

    func kickUser(_ userID: String, from roomID: String) {
        guard let idx = chatRooms.firstIndex(where: { $0.id == roomID }) else { return }
        guard chatRooms[idx].hostID == currentUserID else { return }
        guard userID != currentUserID else { return }

        if !chatRooms[idx].kickedUserIDs.contains(userID) {
            chatRooms[idx].kickedUserIDs.append(userID)

            // 系統訊息
            let sysMsg = Message(
                id: "msg_\(UUID().uuidString.prefix(8))",
                chatRoomID: roomID,
                senderID: "system",
                senderName: "系統",
                content: "「\(UserCacheService.shared.cachedUser(for: userID)?.displayName ?? "用戶")」已被主揪移出聊天室",
                timestamp: Date()
            )
            currentMessages.append(sysMsg)

            // 同步到 Firestore
            Task {
                do {
                    try await firestore.kickUser(matchID: roomID, kickedUserIDs: chatRooms[idx].kickedUserIDs)
                    try await firestore.sendMessage(sysMsg)
                } catch {
                    print("⚠️ [Chat] 踢人同步失敗：\(error)")
                }
            }
        }
    }

    var totalUnread: Int {
        activeChatRooms.reduce(0) { $0 + $1.unreadCount }
    }
}
