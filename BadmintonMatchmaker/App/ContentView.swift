import SwiftUI

struct ContentView: View {
    @Environment(AuthViewModel.self) private var authVM
    @Environment(ChatViewModel.self) private var chatVM

    var body: some View {
        @Bindable var auth = authVM

        if authVM.isInitializing {
            // Firebase 確認身份中，顯示 Splash 避免 LoginView 閃爍
            SplashView()
        } else if authVM.isLoggedIn || authVM.isGuestMode {
            TabView {
                MapExploreView()
                    .tabItem {
                        Label("探索", systemImage: "map.fill")
                    }

                MatchListView()
                    .tabItem {
                        Label("找球打", systemImage: "figure.badminton")
                    }

                ChatListView()
                    .tabItem {
                        Label("聊天", systemImage: "bubble.left.and.bubble.right.fill")
                    }
                    .badge(authVM.isLoggedIn ? chatVM.totalUnread : 0)

                ProfileTabView()
                    .tabItem {
                        Label("我", systemImage: "person.crop.circle.fill")
                    }
            }
            .tint(Color(hex: "#4CAF50"))
            .sheet(isPresented: $auth.showLoginPrompt) {
                LoginPromptView()
            }
        } else {
            LoginView()
                .transition(.opacity)
        }
    }
}

#Preview {
    ContentView()
        .environment(AuthViewModel())
        .environment(MatchViewModel())
        .environment(ChatViewModel())
}
