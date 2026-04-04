import SwiftUI

/// Tab 容器：登入用戶顯示完整個人資料，訪客顯示登入邀請頁
struct ProfileTabView: View {
    @Environment(AuthViewModel.self) private var authVM

    var body: some View {
        if authVM.isLoggedIn {
            ProfileView()
        } else {
            guestProfilePlaceholder
        }
    }

    // MARK: - 訪客佔位頁

    private var guestProfilePlaceholder: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                Image(systemName: "person.crop.circle.badge.questionmark")
                    .font(.system(size: 64))
                    .foregroundStyle(Color(hex: "#4CAF50").opacity(0.7))

                VStack(spacing: 8) {
                    Text("尚未登入")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(Color(hex: "#1A1A1A"))

                    Text("登入後可查看個人資料、歷史球局及信用評分")
                        .font(.subheadline)
                        .foregroundStyle(Color(hex: "#555555"))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                Button {
                    authVM.showLoginPrompt = true
                } label: {
                    Text("立即登入")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color(hex: "#4CAF50"))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .padding(.horizontal, 40)

                Spacer()
            }
            .navigationTitle("個人資料")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
