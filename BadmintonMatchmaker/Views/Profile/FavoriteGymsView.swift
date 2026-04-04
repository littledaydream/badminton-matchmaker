import SwiftUI

// MARK: - 我的最愛球館頁面

struct FavoriteGymsView: View {
    private let favoriteService = FavoriteGymService.shared
    @State private var searchText = ""
    @State private var showAddSheet = false

    var body: some View {
        List {
            // 省錢提示
            if !favoriteService.favoriteGyms.isEmpty {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "leaf.fill")
                            .font(.title2)
                            .foregroundStyle(.green)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("每日預估省下 \(favoriteService.savedAPICallsCount) 次 API 呼叫")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            Text("收藏球館直接從本地讀取，不消耗 Google API 額度")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            // 收藏列表
            Section {
                if filteredGyms.isEmpty {
                    if searchText.isEmpty {
                        ContentUnavailableView(
                            "尚無收藏球館",
                            systemImage: "heart.slash",
                            description: Text("在地圖或揪團頁面點擊愛心即可收藏常去的球館")
                        )
                    } else {
                        ContentUnavailableView.search(text: searchText)
                    }
                } else {
                    ForEach(filteredGyms) { gym in
                        FavoriteGymRow(gym: gym)
                    }
                    .onDelete { offsets in
                        // 需要轉換 filteredGyms 的 offset 到 favoriteGyms 的 offset
                        if searchText.isEmpty {
                            favoriteService.removeFavorite(at: offsets)
                        } else {
                            for offset in offsets {
                                favoriteService.removeFavorite(filteredGyms[offset])
                            }
                        }
                    }
                }
            } header: {
                if !favoriteService.favoriteGyms.isEmpty {
                    Text("共 \(favoriteService.favoriteGyms.count) 間球館")
                }
            }
        }
        .navigationTitle("我的最愛球館")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "搜尋收藏球館")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddFavoriteGymView()
        }
    }

    private var filteredGyms: [Gym] {
        favoriteService.searchFavorites(query: searchText)
    }
}

// MARK: - 收藏球館列

struct FavoriteGymRow: View {
    let gym: Gym
    private let favoriteService = FavoriteGymService.shared

    var body: some View {
        HStack(spacing: 14) {
            // 球館圖示
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(.green.opacity(0.15))
                    .frame(width: 48, height: 48)
                Image(systemName: "building.2.fill")
                    .font(.title3)
                    .foregroundStyle(.green)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(gym.name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text(gym.address)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                withAnimation {
                    favoriteService.toggleFavorite(gym)
                }
            } label: {
                Image(systemName: "heart.fill")
                    .foregroundStyle(.red)
                    .font(.body)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - 新增收藏球館（從現有球館列表選擇）

struct AddFavoriteGymView: View {
    @Environment(\.dismiss) private var dismiss
    private let favoriteService = FavoriteGymService.shared
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            List {
                // 提示
                Section {
                    Label("從球館列表中選擇要加入收藏的球館", systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // 可加入收藏的球館（排除已收藏的）
                Section("可收藏球館") {
                    let availableGyms = filteredAvailableGyms
                    if availableGyms.isEmpty {
                        if searchText.isEmpty {
                            Text("所有球館都已收藏")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 20)
                        } else {
                            ContentUnavailableView.search(text: searchText)
                        }
                    } else {
                        ForEach(availableGyms) { gym in
                            Button {
                                withAnimation {
                                    favoriteService.addFavorite(gym)
                                }
                            } label: {
                                HStack(spacing: 14) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(.blue.opacity(0.1))
                                            .frame(width: 44, height: 44)
                                        Image(systemName: "building.2")
                                            .font(.body)
                                            .foregroundStyle(.blue)
                                    }

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(gym.name)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                            .foregroundStyle(.primary)
                                        Text(gym.address)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }

                                    Spacer()

                                    if favoriteService.isFavorite(gym) {
                                        Image(systemName: "heart.fill")
                                            .foregroundStyle(.red)
                                            .transition(.scale.combined(with: .opacity))
                                    } else {
                                        Image(systemName: "heart")
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("新增收藏")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "搜尋球館")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private var filteredAvailableGyms: [Gym] {
        let allGyms = GymDataProvider.shared.gyms
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        if query.isEmpty {
            return allGyms
        }
        return allGyms.filter {
            $0.name.localizedCaseInsensitiveContains(query) ||
            $0.address.localizedCaseInsensitiveContains(query)
        }
    }
}

#Preview {
    NavigationStack {
        FavoriteGymsView()
    }
}
