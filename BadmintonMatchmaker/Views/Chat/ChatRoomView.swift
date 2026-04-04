import SwiftUI

struct ChatRoomView: View {
    let room: ChatRoom
    @Environment(ChatViewModel.self) private var chatVM
    @FocusState private var isInputFocused: Bool
    @State private var showKickConfirm = false
    @State private var userToKick: (id: String, name: String)?

    private var isHost: Bool { chatVM.isHost(for: room.id) }
    private var isKicked: Bool { chatVM.isKicked(in: room.id) }

    /// 取得最新版 room
    private var liveRoom: ChatRoom {
        chatVM.chatRooms.first(where: { $0.id == room.id }) ?? room
    }

    var body: some View {
        @Bindable var vm = chatVM

        VStack(spacing: 0) {
            // 過期或倒數提示
            if let expiryText = liveRoom.expiryText {
                HStack(spacing: 6) {
                    Image(systemName: liveRoom.isExpired ? "lock.fill" : "clock")
                        .font(.caption2)
                    Text(expiryText)
                        .font(.caption)
                }
                .foregroundStyle(liveRoom.isExpired ? .red : .orange)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .background(liveRoom.isExpired ? Color.red.opacity(0.08) : Color.orange.opacity(0.08))
            }

            // 被踢提示
            if isKicked {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption2)
                    Text("你已被主揪移出此聊天室")
                        .font(.caption)
                }
                .foregroundStyle(.red)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .background(Color.red.opacity(0.08))
            }

            // Messages
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(chatVM.currentMessages) { message in
                            if message.senderID == "system" {
                                // 系統訊息
                                Text(message.content)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 4)
                                    .id(message.id)
                            } else {
                                MessageBubble(
                                    message: message,
                                    isCurrentUser: chatVM.isCurrentUser(message),
                                    isHost: isHost,
                                    onKick: isHost && message.senderID != liveRoom.hostID ? {
                                        userToKick = (message.senderID, message.senderName)
                                        showKickConfirm = true
                                    } : nil
                                )
                                .id(message.id)
                            }
                        }
                    }
                    .padding()
                }
                .onChange(of: chatVM.currentMessages.count) {
                    if let lastID = chatVM.currentMessages.last?.id {
                        withAnimation {
                            proxy.scrollTo(lastID, anchor: .bottom)
                        }
                    }
                }
            }

            Divider()

            // Input bar
            if liveRoom.isExpired {
                Text("聊天室已關閉")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding()
            } else if isKicked {
                Text("你已無法在此聊天室發言")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding()
            } else {
                HStack(spacing: 12) {
                    TextField("輸入訊息...", text: $vm.messageText, axis: .vertical)
                        .lineLimit(1...4)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .focused($isInputFocused)

                    Button {
                        chatVM.sendMessage(to: room.id)
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title)
                            .foregroundStyle(.green)
                    }
                    .disabled(chatVM.messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial)
            }
        }
        .navigationTitle(room.matchTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            chatVM.loadMessages(for: room.id)
        }
        .confirmationDialog(
            "確定要移除「\(userToKick?.name ?? "")」嗎？",
            isPresented: $showKickConfirm
        ) {
            Button("移除並禁言", role: .destructive) {
                if let user = userToKick {
                    chatVM.kickUser(user.id, from: room.id)
                }
                userToKick = nil
            }
            Button("取消", role: .cancel) {
                userToKick = nil
            }
        } message: {
            Text("移除後該用戶將無法在此聊天室發言。")
        }
    }
}

// MARK: - Message Bubble

struct MessageBubble: View {
    let message: Message
    let isCurrentUser: Bool
    var isHost: Bool = false
    var onKick: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if isCurrentUser { Spacer(minLength: 50) }

            if !isCurrentUser {
                // Avatar
                ZStack {
                    Circle()
                        .fill(Color(.systemGray5))
                        .frame(width: 32, height: 32)
                    Text(String(message.senderName.prefix(1)))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: isCurrentUser ? .trailing : .leading, spacing: 4) {
                if !isCurrentUser {
                    Text(message.senderName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Text(message.content)
                    .font(.subheadline)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(isCurrentUser ? Color.green : Color(.systemGray6))
                    .foregroundStyle(isCurrentUser ? .white : .primary)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .contextMenu {
                        if let onKick = onKick {
                            Button(role: .destructive) {
                                onKick()
                            } label: {
                                Label("移除此用戶", systemImage: "person.badge.minus")
                            }
                        }
                    }

                Text(message.formattedTime)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            if !isCurrentUser { Spacer(minLength: 50) }
        }
    }
}

#Preview {
    NavigationStack {
        ChatRoomView(room: ChatRoom(
            id: "preview_001",
            matchTitle: "大安運動中心 - 明天晚上",
            hostID: "user_001",
            matchEndTime: Date().addingTimeInterval(86400),
            lastMessage: "我會帶新球來！",
            lastMessageTime: Date(),
            participantIDs: ["user_001"],
            kickedUserIDs: [],
            unreadCount: 0
        ))
    }
    .environment(ChatViewModel())
}
