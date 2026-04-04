import SwiftUI

// MARK: - 羽球主題配色
enum BadmintonTheme {
    static let mint = Color(hex: "#4CAF50")
    static let softMint = Color(hex: "#E8F5E9")
    static let coral = Color(hex: "#FF7043")
    static let softCoral = Color(hex: "#FFF3E0")
    static let cream = Color(hex: "#FAFFF5")
    static let darkText = Color(hex: "#2E2E2E")
    static let midText = Color(hex: "#555555")
}

struct MatchListView: View {
    @Environment(MatchViewModel.self) private var matchVM
    @Environment(AuthViewModel.self) private var authVM
    @State private var showCreateMatch = false
    @State private var filterMinLevel: SkillLevel?
    @State private var filterMaxLevel: SkillLevel?

    var body: some View {
        @Bindable var vm = matchVM

        NavigationStack {
            ZStack(alignment: .bottom) {
                BadmintonTheme.cream.ignoresSafeArea()

                VStack(spacing: 0) {
                    filterHeader

                    List {
                        if !favoriteMatches.isEmpty {
                            Section {
                                ForEach(favoriteMatches) { match in
                                    NavigationLink(value: match.id) {
                                        MatchCard(match: match)
                                    }
                                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                                    .listRowSeparator(.hidden)
                                    .listRowBackground(Color.clear)
                                }
                            } header: {
                                HStack(spacing: 5) {
                                    Image(systemName: "heart.fill")
                                        .font(.caption2)
                                    Text("收藏場館")
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                }
                                .foregroundStyle(BadmintonTheme.coral)
                            }
                        }

                        Section {
                            ForEach(otherMatches) { match in
                                NavigationLink(value: match.id) {
                                    MatchCard(match: match)
                                }
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                            }
                        } header: {
                            if !favoriteMatches.isEmpty {
                                HStack(spacing: 5) {
                                    Image(systemName: "sportscourt")
                                        .font(.caption2)
                                    Text("其他場館")
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                }
                                .foregroundStyle(BadmintonTheme.midText)
                            }
                        }

                        // MARK: - 待評分（已結束球局）
                        if !matchVM.completedMatches.isEmpty {
                            Section {
                                ForEach(matchVM.completedMatches) { match in
                                    NavigationLink(value: match.id) {
                                        CompletedMatchRow(match: match)
                                    }
                                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                                    .listRowSeparator(.hidden)
                                    .listRowBackground(Color.clear)
                                }
                            } header: {
                                HStack(spacing: 5) {
                                    Image(systemName: "star.bubble.fill")
                                        .font(.caption2)
                                    Text("待評分")
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                }
                                .foregroundStyle(.orange)
                            }
                        }

                        // 底部留白給浮動按鈕
                        Color.clear.frame(height: 80)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .refreshable {
                        matchVM.startListening()
                    }
                    .overlay {
                        if matchVM.isLoading {
                            ProgressView()
                                .tint(BadmintonTheme.mint)
                        } else if filteredMatches.isEmpty {
                            VStack(spacing: 16) {
                                Image(systemName: "figure.badminton")
                                    .font(.system(size: 50))
                                    .foregroundStyle(BadmintonTheme.mint.opacity(0.4))
                                Text("還沒有揪團")
                                    .font(.headline)
                                    .foregroundStyle(BadmintonTheme.darkText)
                                Text("試試調整篩選條件，或自己揪人打球！")
                                    .font(.subheadline)
                                    .foregroundStyle(BadmintonTheme.midText)
                            }
                            .offset(y: -40)
                        }
                    }
                }

                // 底部浮動「揪人打球」按鈕
                Button {
                    if authVM.requireAuth() {
                        showCreateMatch = true
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                        Text("揪人打球")
                            .font(.headline)
                            .fontWeight(.bold)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(
                            colors: [BadmintonTheme.mint, Color(hex: "#66BB6A")],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(Capsule())
                    .shadow(color: BadmintonTheme.mint.opacity(0.4), radius: 12, y: 6)
                }
                .padding(.bottom, 16)
            }
            .navigationTitle("找球打")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: String.self) { matchID in
                if let match = matchVM.matches.first(where: { $0.id == matchID }) {
                    MatchDetailView(match: match)
                }
            }
            .sheet(isPresented: $showCreateMatch) {
                CreateMatchView()
            }
            .searchable(text: $vm.searchText, prompt: "搜尋場地或球友")
        }
    }

    // MARK: - 篩選 Header

    @ViewBuilder
    private var filterHeader: some View {
        VStack(spacing: 0) {
            weekdaySelector
            if !matchVM.activeCities.isEmpty {
                cityFilter
            }
            levelFilter

            Rectangle()
                .fill(BadmintonTheme.mint.opacity(0.15))
                .frame(height: 1)
        }
        .background(Color.white)
    }

    // MARK: - 星期選擇列

    @ViewBuilder
    private var weekdaySelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(matchVM.weekDates, id: \.date) { item in
                    let isSelected = isDateSelected(item.date)
                    let isToday = Calendar.current.isDateInToday(item.date)

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            matchVM.selectedDate = isSelected ? nil : item.date
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Text(item.label)
                                .font(.caption2)
                                .fontWeight(isSelected ? .bold : .regular)
                            Text(item.dayLabel)
                                .font(.callout)
                                .fontWeight(isSelected ? .bold : .medium)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            isSelected
                                ? BadmintonTheme.mint
                                : (isToday ? BadmintonTheme.softMint : Color(hex: "#F5F5F5"))
                        )
                        .foregroundStyle(
                            isSelected ? .white
                                : (isToday ? BadmintonTheme.mint : BadmintonTheme.darkText)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(isToday && !isSelected ? BadmintonTheme.mint.opacity(0.5) : .clear, lineWidth: 1)
                        )
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    // MARK: - 城市篩選列

    @ViewBuilder
    private var cityFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: "全部", isSelected: matchVM.selectedCity == nil) {
                    matchVM.selectedCity = nil
                }
                ForEach(matchVM.activeCities, id: \.self) { city in
                    FilterChip(title: city, isSelected: matchVM.selectedCity == city) {
                        matchVM.selectedCity = (matchVM.selectedCity == city) ? nil : city
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
    }

    // MARK: - 級數範圍篩選列（緊湊 Menu 膠囊）

    @ViewBuilder
    private var levelFilter: some View {
        HStack(spacing: 6) {
            Image(systemName: "chart.bar.fill")
                .font(.caption2)
                .foregroundStyle(BadmintonTheme.mint)

            // Min level capsule
            Menu {
                Button { filterMinLevel = nil } label: {
                    Label("不限最低", systemImage: filterMinLevel == nil ? "checkmark" : "")
                }
                Divider()
                ForEach(SkillLevel.allCases) { level in
                    Button {
                        filterMinLevel = level
                    } label: {
                        if filterMinLevel == level {
                            Label(level.shortLabel, systemImage: "checkmark")
                        } else {
                            Text(level.shortLabel)
                        }
                    }
                }
            } label: {
                levelCapsule(
                    text: filterMinLevel?.shortLabel ?? "不限",
                    isActive: filterMinLevel != nil
                )
            }

            Image(systemName: "arrow.right")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(BadmintonTheme.midText)

            // Max level capsule
            Menu {
                Button { filterMaxLevel = nil } label: {
                    Label("不限最高", systemImage: filterMaxLevel == nil ? "checkmark" : "")
                }
                Divider()
                ForEach(SkillLevel.allCases) { level in
                    Button {
                        filterMaxLevel = level
                    } label: {
                        if filterMaxLevel == level {
                            Label(level.shortLabel, systemImage: "checkmark")
                        } else {
                            Text(level.shortLabel)
                        }
                    }
                }
            } label: {
                levelCapsule(
                    text: filterMaxLevel?.shortLabel ?? "不限",
                    isActive: filterMaxLevel != nil
                )
            }

            // 清除按鈕
            if filterMinLevel != nil || filterMaxLevel != nil {
                Button {
                    filterMinLevel = nil
                    filterMaxLevel = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 16, height: 16)
                        .background(Color.secondary.opacity(0.5))
                        .clipShape(Circle())
                }
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private func levelCapsule(text: String, isActive: Bool) -> some View {
        HStack(spacing: 3) {
            Text(text)
                .font(.caption)
                .fontWeight(.medium)
                .lineLimit(1)
                .fixedSize()
            Image(systemName: "chevron.down")
                .font(.system(size: 8, weight: .semibold))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(isActive ? BadmintonTheme.coral : Color(hex: "#EFEFEF"))
        .foregroundStyle(isActive ? Color.white : BadmintonTheme.darkText)
        .clipShape(Capsule())
    }

    // MARK: - 篩選結果

    private var filteredMatches: [Match] {
        let base = matchVM.filteredMatches
        guard filterMinLevel != nil || filterMaxLevel != nil else { return base }
        let allLevels = SkillLevel.allCases
        return base.filter { match in
            // Matches with no level requirement are always included
            guard match.minLevel != nil || match.maxLevel != nil else { return true }
            let matchMinIdx = match.minLevel.flatMap { allLevels.firstIndex(of: $0) } ?? 0
            let matchMaxIdx = match.maxLevel.flatMap { allLevels.firstIndex(of: $0) } ?? (allLevels.count - 1)
            let filterMinIdx = filterMinLevel.flatMap { allLevels.firstIndex(of: $0) } ?? 0
            let filterMaxIdx = filterMaxLevel.flatMap { allLevels.firstIndex(of: $0) } ?? (allLevels.count - 1)
            // Overlap: matchRange and filterRange must intersect
            return matchMinIdx <= filterMaxIdx && matchMaxIdx >= filterMinIdx
        }
    }

    private var favoriteMatches: [Match] {
        filteredMatches.filter { FavoriteGymService.shared.isFavorite($0.gym) }
    }

    private var otherMatches: [Match] {
        filteredMatches.filter { !FavoriteGymService.shared.isFavorite($0.gym) }
    }

    private func isDateSelected(_ date: Date) -> Bool {
        guard let selected = matchVM.selectedDate else { return false }
        return Calendar.current.isDate(date, inSameDayAs: selected)
    }
}

// MARK: - 已結束球局列（待評分）

struct CompletedMatchRow: View {
    let match: Match

    var body: some View {
        HStack(spacing: 12) {
            // 圖示
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.orange.opacity(0.12))
                    .frame(width: 44, height: 44)
                Image(systemName: "star.bubble.fill")
                    .font(.title3)
                    .foregroundStyle(.orange)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(match.gym.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color(hex: "#1A1A1A"))
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Label(match.formattedDate, systemImage: "calendar")
                    Label(match.formattedTimeRange, systemImage: "clock")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("待評分")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.orange)
                    .clipShape(Capsule())

                Text("\(match.totalPlayerCount) 人")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.orange.opacity(0.25), lineWidth: 1)
        )
    }
}

// MARK: - Filter Chip

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .fontWeight(isSelected ? .semibold : .medium)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(isSelected ? BadmintonTheme.coral : Color(hex: "#F0F0F0"))
                .foregroundStyle(isSelected ? .white : BadmintonTheme.darkText)
                .clipShape(Capsule())
        }
    }
}

#Preview {
    MatchListView()
        .environment(MatchViewModel())
        .environment(AuthViewModel())
}
