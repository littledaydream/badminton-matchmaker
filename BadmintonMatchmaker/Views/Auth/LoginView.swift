import SwiftUI
import AuthenticationServices

struct LoginView: View {
    @Environment(AuthViewModel.self) private var authVM

    var body: some View {
        ZStack {
            // Background
            LinearGradient(
                colors: [Color(hex: "#E8F5E9"), Color(hex: "#E3F2FD"), Color.white],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Decorative circles
            Circle()
                .fill(Color.green.opacity(0.08))
                .frame(width: 320, height: 320)
                .offset(x: -80, y: -220)

            Circle()
                .fill(Color.blue.opacity(0.06))
                .frame(width: 250, height: 250)
                .offset(x: 140, y: 260)

            VStack(spacing: 0) {
                Spacer()

                // Logo area
                VStack(spacing: 20) {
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

                    VStack(spacing: 8) {
                        Text("羽你相遇")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "#1B5E20"))

                        Text("找球友，就是這麼簡單")
                            .font(.title3)
                            .fontWeight(.medium)
                            .foregroundStyle(Color(hex: "#4A4A4A"))
                    }
                }

                Spacer().frame(height: 44)

                // Feature highlights
                VStack(spacing: 14) {
                    FeatureRow(icon: "map.fill", color: .green, text: "探索全台羽球場館")
                    FeatureRow(icon: "person.3.fill", color: .blue, text: "快速揪團，一鍵報名")
                    FeatureRow(icon: "star.fill", color: .orange, text: "信用評分，杜絕放鳥")
                }
                .padding(.horizontal, 40)

                Spacer()

                // Login buttons
                VStack(spacing: 14) {
                    SignInWithAppleButton(.signIn) { request in
                        request.requestedScopes = [.fullName, .email]
                    } onCompletion: { _ in }
                    .signInWithAppleButtonStyle(.black)
                    .frame(height: 54)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                    .overlay {
                        Button {
                            authVM.signInWithApple()
                        } label: {
                            Color.clear
                        }
                    }

                    Button {
                        authVM.signInWithGoogle()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "g.circle.fill")
                                .font(.title2)
                                .foregroundStyle(Color(hex: "#DB4437"))
                            Text("使用 Google 帳號登入")
                                .fontWeight(.semibold)
                                .foregroundStyle(Color(hex: "#3C4043"))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
                    }
                }
                .padding(.horizontal, 32)
                .disabled(authVM.isLoading)

                if authVM.isLoading {
                    ProgressView()
                        .padding(.top, 16)
                }

                if let error = authVM.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                        .padding(.top, 8)
                }

                Button {
                    authVM.continueAsGuest()
                } label: {
                    Text("先逛逛，稍後再登入")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color(hex: "#2E7D32"))
                        .underline()
                }
                .padding(.top, 20)

                Spacer().frame(height: 48)
            }
        }
    }
}

struct FeatureRow: View {
    let icon: String
    let color: Color
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(color)
                .frame(width: 32, height: 32)
                .background(color.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            Text(text)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(Color(hex: "#2E2E2E"))

            Spacer()
        }
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB, red: Double(r)/255, green: Double(g)/255, blue: Double(b)/255, opacity: Double(a)/255)
    }
}

#Preview {
    LoginView()
        .environment(AuthViewModel())
}
