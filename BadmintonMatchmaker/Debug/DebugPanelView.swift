// ⚠️ DEBUG ONLY
#if DEBUG
import SwiftUI

struct DebugPanelView: View {
    @Environment(MatchViewModel.self) private var matchVM
    @State private var isSeeding = false
    @State private var isCleaning = false
    @State private var message: String?
    @State private var messageIsError = false

    var body: some View {
        NavigationStack {
            List {
                // MARK: - 評分系統測試
                Section("🎯 評分系統測試") {
                    Button(action: seedCompletedMatch) {
                        Label(
                            isSeeding ? "建立中..." : "建立假的「已結束」揪團",
                            systemImage: "plus.circle.fill"
                        )
                        .foregroundStyle(isSeeding ? AnyShapeStyle(.secondary) : AnyShapeStyle(Color.green))
                    }
                    .disabled(isSeeding)

                    Text("建立後會出現在「找球打」與「聊天」Tab，狀態為「已結束」，可從 MatchDetailView 評分。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // MARK: - 評分 UI 預覽
                Section("👁️ RatingView 預覽") {
                    NavigationLink("預覽：評分 Member（出席）") {
                        RatingView(
                            targetUser: mockAlice,
                            match: mockCompletedMatch,
                            targetRole: .member,
                            onDismiss: {}
                        )
                    }
                    NavigationLink("預覽：評分 Member（放鳥）") {
                        RatingView(
                            targetUser: mockBob,
                            match: mockCompletedMatch,
                            targetRole: .member,
                            onDismiss: {}
                        )
                    }
                    NavigationLink("預覽：評分 Host") {
                        RatingView(
                            targetUser: mockAlice,
                            match: mockCompletedMatch,
                            targetRole: .host,
                            onDismiss: {}
                        )
                    }
                }

                // MARK: - CreditScore 視覺測試
                Section("⭐ CreditScore 視覺") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 20) {
                            ForEach([5.0, 4.2, 3.5, 2.4, 1.5], id: \.self) { r in
                                CreditScoreView(rating: r)
                            }
                            CreditScoreView(rating: 2.1, hasZeroRecord: true)
                        }
                        .padding()
                    }
                    .listRowInsets(EdgeInsets())
                }

                // MARK: - 清除假資料
                Section("🧹 清理") {
                    Button(role: .destructive, action: cleanupDebugData) {
                        Label(
                            isCleaning ? "清除中..." : "清除所有假資料",
                            systemImage: "trash.fill"
                        )
                    }
                    .disabled(isCleaning)
                }
            }
            .navigationTitle("🛠️ Debug Panel")
            .navigationBarTitleDisplayMode(.inline)
            // 訊息 Toast
            .safeAreaInset(edge: .bottom) {
                if let msg = message {
                    HStack(spacing: 8) {
                        Image(systemName: messageIsError ? "xmark.circle.fill" : "checkmark.circle.fill")
                        Text(msg)
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(messageIsError ? Color.red : Color(hex: "#4CAF50"))
                    .clipShape(Capsule())
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut, value: message)
        }
    }

    // MARK: - Actions

    private func seedCompletedMatch() {
        isSeeding = true
        Task {
            do {
                let matchID = try await DebugDataSeeder.shared.seedCompletedMatch()
                await MainActor.run {
                    showMessage("✅ 假揪團建立成功！\nID: \(matchID.suffix(12))", isError: false)
                    isSeeding = false
                }
            } catch {
                await MainActor.run {
                    showMessage("❌ 失敗：\(error.localizedDescription)", isError: true)
                    isSeeding = false
                }
            }
        }
    }

    private func cleanupDebugData() {
        isCleaning = true
        Task {
            do {
                try await DebugDataSeeder.shared.cleanupDebugData()
                await MainActor.run {
                    showMessage("🧹 假資料已清除", isError: false)
                    isCleaning = false
                }
            } catch {
                await MainActor.run {
                    showMessage("❌ 清除失敗：\(error.localizedDescription)", isError: true)
                    isCleaning = false
                }
            }
        }
    }

    private func showMessage(_ text: String, isError: Bool) {
        message = text
        messageIsError = isError
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            await MainActor.run { message = nil }
        }
    }

    // MARK: - Mock Data

    private var mockAlice: AppUser {
        AppUser(id: "debug_user_alice_001", displayName: "Alice（測試）",
                avatarURL: nil, skillLevel: .intermediate8,
                creditRating: 4.2, joinedCount: 10, createdAt: Date())
    }

    private var mockBob: AppUser {
        AppUser(id: "debug_user_bob_002", displayName: "Bob（測試）",
                avatarURL: nil, skillLevel: .lowerIntermediate6,
                creditRating: 3.8, joinedCount: 6, createdAt: Date())
    }

    private var mockCompletedMatch: Match {
        Match(
            id: "debug_preview_match",
            gym: Gym(id: "g1", name: "Debug 測試球館", address: "台北市",
                     latitude: 25.033, longitude: 121.565),
            hostID: "current_user",
            hostName: "我（測試）",
            startTime: Date().addingTimeInterval(-7200),
            endTime: Date().addingTimeInterval(-600),
            price: 150,
            playerIDs: ["current_user", "debug_user_alice_001", "debug_user_bob_002"],
            guestPlayers: [],
            minPlayers: 4,
            maxPlayers: 8,
            status: .completed,
            minLevel: nil,
            maxLevel: nil,
            courtNumber: nil,
            note: nil
        )
    }
}

#Preview {
    DebugPanelView()
        .environment(MatchViewModel())
        .environment(AuthViewModel())
}
#endif
