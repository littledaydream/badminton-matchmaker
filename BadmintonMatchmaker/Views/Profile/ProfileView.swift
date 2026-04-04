import SwiftUI

struct ProfileView: View {
    @Environment(AuthViewModel.self) private var authVM
    @Environment(MatchViewModel.self) private var matchVM
    @State private var showLogoutConfirm = false
    @State private var showDeleteConfirm = false

    private var user: AppUser? { authVM.currentUser }

    var body: some View {
        NavigationStack {
            if let user {
                ScrollView {
                    VStack(spacing: 20) {
                        // Profile header card
                        ZStack {
                            LinearGradient(
                                colors: [Color(hex: "#2E7D32"), Color(hex: "#00695C")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 24))

                            VStack(spacing: 14) {
                                ZStack(alignment: .bottomTrailing) {
                                    ZStack {
                                        Circle()
                                            .fill(.white.opacity(0.2))
                                            .frame(width: 96, height: 96)

                                        Text(String(user.displayName.prefix(1)))
                                            .font(.system(size: 38, weight: .bold))
                                            .foregroundStyle(.white)
                                    }

                                    NavigationLink {
                                        EditProfileView()
                                    } label: {
                                        Image(systemName: "pencil.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(.white)
                                            .background(Circle().fill(Color(hex: "#2E7D32")).frame(width: 22, height: 22))
                                    }
                                }

                                VStack(spacing: 6) {
                                    Text(user.displayName)
                                        .font(.title2)
                                        .fontWeight(.bold)
                                        .foregroundStyle(.white)

                                    HStack(spacing: 6) {
                                        Text(user.skillLevel.icon)
                                        Text("\(user.skillLevel.shortLabel) \(user.skillLevel.stageName)")
                                            .font(.subheadline)
                                            .foregroundStyle(.white.opacity(0.85))
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 5)
                                    .background(.white.opacity(0.15))
                                    .clipShape(Capsule())
                                }
                            }
                            .padding(.vertical, 28)
                        }
                        .padding(.horizontal)

                        // Credit score
                        CreditScoreView(rating: user.creditRating)
                            .padding(.horizontal)

                        // Stats
                        HStack(spacing: 12) {
                            StatCard(title: "已參加", value: "\(user.joinedCount)", icon: "figure.badminton", color: .green)
                            StatCard(title: "已建團", value: "\(myMatches.count)", icon: "plus.circle.fill", color: .blue)
                            StatCard(title: "加入天數", value: "\(daysSinceJoined)", icon: "calendar", color: .orange)
                        }
                        .padding(.horizontal)

                        // Edit profile row
                        NavigationLink {
                            EditProfileView()
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "pencil")
                                    .font(.body)
                                    .foregroundStyle(.green)
                                    .frame(width: 28)

                                Text("編輯個人資料")
                                    .font(.subheadline)

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding()
                            .background(Color(.systemGray6))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal)

                        // My matches
                        VStack(alignment: .leading, spacing: 12) {
                            Text("我的活動")
                                .font(.headline)
                                .padding(.horizontal)

                            if myMatches.isEmpty {
                                Text("尚未參加任何活動")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 30)
                            } else {
                                ForEach(myMatches) { match in
                                    MatchCard(match: match)
                                        .padding(.horizontal)
                                }
                            }
                        }

                        // 我的最愛球館入口
                        NavigationLink {
                            FavoriteGymsView()
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "heart.fill")
                                    .font(.body)
                                    .foregroundStyle(.red)
                                    .frame(width: 28)

                                Text("我的最愛球館")
                                    .font(.subheadline)

                                Spacer()

                                Text("\(FavoriteGymService.shared.favoriteGyms.count) 間")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)

                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding()
                            .background(Color(.systemGray6))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal)

                        // Settings section
                        VStack(spacing: 2) {
                            NavigationLink {
                                NotificationSettingsView()
                            } label: {
                                SettingsRow(icon: "bell", title: "通知設定", color: .blue)
                            }
                            .buttonStyle(.plain)

                            Link(destination: URL(string: "https://sites.google.com/view/sumatchmaker/%E9%A6%96%E9%A0%81")!) {
                                SettingsRow(icon: "shield.checkered", title: "隱私政策與服務條款", color: .green)
                            }
                            .buttonStyle(.plain)

                            SettingsRow(icon: "questionmark.circle", title: "幫助中心", color: .orange)
                            SettingsRow(icon: "info.circle", title: "關於我們", color: .purple)
                        }
                        .padding(.horizontal)

                        // Logout
                        Button {
                            showLogoutConfirm = true
                        } label: {
                            Text("登出")
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color(.systemGray6))
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .padding(.horizontal)

                        // Delete Account（Apple 審查必備）
                        Button {
                            showDeleteConfirm = true
                        } label: {
                            Text("刪除帳號")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.bottom, 30)
                    }
                }
                .navigationTitle("個人檔案")
                #if DEBUG
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        NavigationLink {
                            DebugPanelView()
                                .environment(matchVM)
                        } label: {
                            Label("Debug", systemImage: "hammer.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                }
                #endif
                .confirmationDialog("確定要登出嗎？", isPresented: $showLogoutConfirm) {
                    Button("登出", role: .destructive) {
                        authVM.signOut()
                    }
                }
                .alert("刪除帳號", isPresented: $showDeleteConfirm) {
                    Button("確定刪除", role: .destructive) {
                        Task { await authVM.deleteAccount() }
                    }
                    Button("取消", role: .cancel) {}
                } message: {
                    Text("此操作無法復原，所有資料將被永久刪除。")
                }
            }
        }
    }

    private var myMatches: [Match] {
        guard let user = authVM.currentUser else { return [] }
        return matchVM.matches.filter { $0.playerIDs.contains(user.id) }
    }

    private var daysSinceJoined: Int {
        guard let user else { return 0 }
        return max(1, Calendar.current.dateComponents([.day], from: user.createdAt, to: Date()).day ?? 0)
    }
}

// MARK: - Stat Card

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    var color: Color = .green

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(color.opacity(0.12))
                .clipShape(Circle())

            Text(value)
                .font(.title2)
                .fontWeight(.bold)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
    }
}

// MARK: - Settings Row

struct SettingsRow: View {
    let icon: String
    let title: String
    let color: Color

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(color)
                .frame(width: 28)

            Text(title)
                .font(.subheadline)

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    ProfileView()
        .environment(AuthViewModel())
        .environment(MatchViewModel())
}
