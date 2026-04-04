import SwiftUI
import AuthenticationServices

/// 訪客模式下嘗試需登入功能時彈出的登入提示 Sheet
struct LoginPromptView: View {
    @Environment(AuthViewModel.self) private var authVM
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                Image(systemName: "person.crop.circle.badge.plus")
                    .font(.system(size: 60))
                    .foregroundStyle(Color(hex: "#4CAF50"))

                VStack(spacing: 8) {
                    Text("登入以繼續")
                        .font(.title2)
                        .fontWeight(.bold)

                    Text("此功能需要登入帳號才能使用")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Spacer()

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
                }

                if let error = authVM.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                Spacer().frame(height: 32)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("稍後再說") {
                        dismiss()
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .onChange(of: authVM.isLoggedIn) { _, loggedIn in
                if loggedIn {
                    authVM.isGuestMode = false
                    dismiss()
                }
            }
        }
    }
}

#Preview {
    LoginPromptView()
        .environment(AuthViewModel())
}
