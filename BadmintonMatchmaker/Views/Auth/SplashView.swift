import SwiftUI

/// App 啟動時等待 Firebase 確認身份的過場畫面
struct SplashView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#E8F5E9"), Color(hex: "#E3F2FD"), Color.white],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [.green, Color(hex: "#00897B")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 110, height: 110)
                        .shadow(color: .green.opacity(0.35), radius: 16, y: 8)

                    Image(systemName: "figure.badminton")
                        .font(.system(size: 52, weight: .medium))
                        .foregroundStyle(.white)
                }

                Text("羽你相遇")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "#1B5E20"))

                ProgressView()
                    .tint(Color(hex: "#4CAF50"))
            }
        }
    }
}
