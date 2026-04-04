import SwiftUI
import FirebaseAuth

struct ChatListView: View {
    @Environment(ChatViewModel.self) private var chatVM
    @Environment(MatchViewModel.self) private var matchVM
    @Environment(AuthViewModel.self) private var authVM
    @State private var selectedRoom: ChatRoom?

    private var currentUserID: String {
        Auth.auth().currentUser?.uid ?? ""
    }

    // 我參與的進行中球團（開放中 / 已額滿）
    private var activeJoinedMatches: [Match] {
        matchVM.matches
            .filter { $0.playerIDs.contains(currentUserID) && ($0.status == .open || $0.status == .full) }
            .sorted { $0.startTime < $1.startTime }
    }

    // 我參與的已結束球團
    private var completedJoinedMatches: [Match] {
        matchVM.matches
            .filter { $0.playerIDs.contains(currentUserID) && $0.status == .completed }
            .sorted { $0.endTime > $1.endTime }
    }

    var body: some View {
        NavigationStack {
            Group {
                if !authVM.isLoggedIn {
                    guestPlaceholder
                } else if activeJoinedMatches.isEmpty && completedJoinedMatches.isEmpty {
                    emptyPlaceholder
                } else {
                    matchChatList
                }
            }
            .navigationTitle("聊天")
            .navigationDestination(item: $selectedRoom) { room in
                ChatRoomView(room: room)
                    .environment(chatVM)
            }
        }
    }

    // MARK: - 球團聊天列表

    @ViewBuilder
    private var matchChatList: some View {
        List {
            // 進行中
            if !activeJoinedMatches.isEmpty {
                Section {
                    ForEach(activeJoinedMatches) { match in
                        MatchChatRow(
                            match: match,
                            existingRoom: chatVM.chatRooms.first(where: { $0.id == match.id }),
                            isCompleted: false
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectedRoom = chatVM.ensureChatRoom(for: match)
                        }
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    }
                } header: {
                    Label("進行中的球團", systemImage: "figure.badminton")
                        .font(.caption)
                        .foregroundStyle(Color.green)
                }
            }

            // 已結束
            if !completedJoinedMatches.isEmpty {
                Section {
                    ForEach(completedJoinedMatches) { match in
                        MatchChatRow(
                            match: match,
                            existingRoom: chatVM.chatRooms.first(where: { $0.id == match.id }),
                            isCompleted: true
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectedRoom = chatVM.ensureChatRoom(for: match)
                        }
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    }
                } header: {
                    Label("已結束的球團", systemImage: "clock.badge.checkmark")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.plain)
    }

    // MARK: - Empty States

    @ViewBuilder
    private var guestPlaceholder: some View {
        ContentUnavailableView(
            "登入以使用聊天",
            systemImage: "bubble.left.and.bubble.right",
            description: Text("登入後即可與球友聊天")
        )
        .overlay(alignment: .bottom) {
            Button {
                authVM.showLoginPrompt = true
            } label: {
                Text("登入帳號")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(hex: "#4CAF50"))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 16)
        }
    }

    @ViewBuilder
    private var emptyPlaceholder: some View {
        ContentUnavailableView(
            "尚未加入任何球團",
            systemImage: "figure.badminton",
            description: Text("去「找球打」頁面參加揪團，即可在這裡與球友聊天")
        )
    }
}

// MARK: - 球團聊天列（全新設計）

struct MatchChatRow: View {
    let match: Match
    let existingRoom: ChatRoom?
    let isCompleted: Bool

    var body: some View {
        HStack(spacing: 14) {
            // 圖示
            ZStack {
                Circle()
                    .fill(isCompleted ? Color(.systemGray5) : Color.green.opacity(0.15))
                    .frame(width: 50, height: 50)
                Image(systemName: isCompleted ? "clock.badge.checkmark" : "figure.badminton")
                    .font(.title3)
                    .foregroundStyle(isCompleted ? AnyShapeStyle(.secondary) : AnyShapeStyle(Color.green))
            }

            VStack(alignment: .leading, spacing: 4) {
                // 第一行：球館名稱 + 日期
                HStack {
                    Text(match.gym.name)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .foregroundStyle(isCompleted ? .secondary : .primary)

                    Spacer()

                    Text(match.formattedDate)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                // 第二行：最後訊息 or 時間區間 + 人數 + 未讀
                HStack(spacing: 6) {
                    Text(existingRoom?.lastMessage ?? match.formattedTimeRange)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer()

                    // 人數
                    HStack(spacing: 2) {
                        Image(systemName: "person.2")
                        Text("\(match.totalPlayerCount)/\(match.maxPlayers)")
                    }
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                    // 未讀角標
                    if let room = existingRoom, room.unreadCount > 0 {
                        Text("\(room.unreadCount)")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(.red)
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    ChatListView()
        .environment(ChatViewModel())
        .environment(MatchViewModel())
        .environment(AuthViewModel())
}
