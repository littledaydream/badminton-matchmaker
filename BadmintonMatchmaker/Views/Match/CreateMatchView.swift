import SwiftUI

struct CreateMatchView: View {
    @Environment(MatchViewModel.self) private var matchVM
    @Environment(\.dismiss) private var dismiss

    var preselectedGym: Gym? = nil

    @State private var selectedGym: Gym?
    @State private var startDate: Date = {
        // 預設為今天最近的整點，至少 2 小時後（避免立即流團）
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day, .hour], from: Date().addingTimeInterval(7200))
        comps.minute = 0; comps.second = 0
        return cal.date(from: comps) ?? Date().addingTimeInterval(7200)
    }()
    @State private var endDate: Date = {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day, .hour], from: Date().addingTimeInterval(14400))
        comps.minute = 0; comps.second = 0
        return cal.date(from: comps) ?? Date().addingTimeInterval(14400)
    }()
    @State private var showTimeAlert = false
    @State private var price: Int = 150
    @State private var minPlayers: Int = 4
    @State private var maxPlayers: Int = 8
    @State private var minLevel: SkillLevel?
    @State private var maxLevel: SkillLevel?
    @State private var teamName: String = ""
    @State private var courtNumber: String = ""
    @State private var note: String = ""
    @State private var shuttleType: String = ""
    @State private var parkingInfo: ParkingInfo?
    @State private var airConditioning: AirConditioning?
    @State private var showGymPicker = false
    @State private var showLevelPicker = false

    private let templateService = MatchTemplateService.shared

    var body: some View {
        NavigationStack {
            Form {
                // 複製上次開團
                if !templateService.templates.isEmpty {
                    Section {
                        ForEach(templateService.templates) { template in
                            Button {
                                applyTemplate(template)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "doc.on.doc")
                                        .foregroundStyle(BadmintonTheme.mint)
                                        .font(.subheadline)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(template.gymName)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                            .foregroundStyle(.primary)
                                        Text(template.summary)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.right.circle.fill")
                                        .foregroundStyle(BadmintonTheme.mint.opacity(0.6))
                                }
                            }
                        }
                    } header: {
                        Label("複製上次開團", systemImage: "clock.arrow.circlepath")
                            .font(.caption)
                    } footer: {
                        Text("點選可快速套用設定，時間會自動調整為明天同時段")
                            .font(.caption2)
                    }
                }

                // Gym selection
                Section("場地") {
                    Button {
                        showGymPicker = true
                    } label: {
                        HStack {
                            Label(
                                selectedGym?.name ?? "選擇場地",
                                systemImage: "building.2"
                            )
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .foregroundStyle(selectedGym == nil ? .secondary : .primary)

                    if let gym = selectedGym {
                        Text(gym.address)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                // Time
                Section("時間") {
                    DatePicker("開始時間", selection: $startDate, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                    DatePicker("結束時間", selection: $endDate, in: startDate..., displayedComponents: [.date, .hourAndMinute])
                }

                // Details
                Section("活動設定") {
                    HStack {
                        Label("費用", systemImage: "dollarsign.circle")
                        Spacer()
                        TextField("NT$", value: $price, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("元")
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Label("人數範圍", systemImage: "person.2")
                            .font(.subheadline)

                        HStack(spacing: 12) {
                            // 下限
                            VStack(spacing: 4) {
                                Text("最少")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Stepper(value: $minPlayers, in: 2...maxPlayers) {
                                    Text("\(minPlayers) 人")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                        .frame(width: 50)
                                }
                            }

                            Divider()
                                .frame(height: 40)

                            // 上限
                            VStack(spacing: 4) {
                                Text("最多")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Stepper(value: $maxPlayers, in: minPlayers...30) {
                                    Text("\(maxPlayers) 人")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                        .frame(width: 50)
                                }
                            }
                        }

                        Text("不足 \(minPlayers) 人將於開始前 1 小時自動流團")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }

                    Button {
                        showLevelPicker = true
                    } label: {
                        HStack {
                            Label("程度要求", systemImage: "chart.bar")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text(levelRangeLabel)
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }

                // 場地資訊
                Section("場地資訊（選填）") {
                    HStack {
                        Label("球種", systemImage: "sportscourt")
                        TextField("例如：鵝毛、尼龍、自備", text: $shuttleType)
                            .multilineTextAlignment(.trailing)
                    }

                    Picker("停車資訊", selection: $parkingInfo) {
                        Text("未指定").tag(ParkingInfo?.none)
                        ForEach(ParkingInfo.allCases, id: \.self) { info in
                            Text("\(info.icon) \(info.displayName)").tag(Optional(info))
                        }
                    }
                    .pickerStyle(.menu)

                    Picker("冷氣", selection: $airConditioning) {
                        Text("未指定").tag(AirConditioning?.none)
                        ForEach(AirConditioning.allCases, id: \.self) { ac in
                            Text("\(ac.icon) \(ac.displayName)").tag(Optional(ac))
                        }
                    }
                    .pickerStyle(.menu)
                }

                // Team name
                Section("隊名（選填）") {
                    TextField("例如：週末快樂打球隊、新手友善團", text: $teamName)
                }

                // Court number
                Section("場地編號（選填）") {
                    TextField("例如：A場、3號場、5樓羽球場", text: $courtNumber)
                }

                // Note
                Section("備註（選填）") {
                    TextField("歡迎新手、需自備球拍...", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                }

                // 程度要求說明
                if minLevel != nil || maxLevel != nil {
                    Section {
                        HStack(spacing: 8) {
                            Image(systemName: "chart.bar.fill")
                                .font(.title3)
                                .foregroundStyle(.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(levelRangeLabel)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Text("參加者需符合此程度範圍")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                // Preview
                if let gym = selectedGym {
                    Section("預覽") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(gym.name)
                                .font(.headline)

                            let formatter = DateFormatter()
                            let _ = formatter.dateFormat = "M/d HH:mm"
                            Text("\(formatter.string(from: startDate)) - \(formatter.string(from: endDate))")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)

                            HStack {
                                Text("NT$\(price)")
                                    .foregroundStyle(.green)
                                Spacer()
                                if minLevel != nil || maxLevel != nil {
                                    Text(levelRangeLabel)
                                        .font(.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(.orange.opacity(0.15))
                                        .foregroundStyle(.orange)
                                        .clipShape(Capsule())
                                }
                                Text("\(minPlayers)~\(maxPlayers) 人")
                            }
                            .font(.subheadline)
                        }
                    }
                }
            }
            .navigationTitle("揪人打球")
            .navigationBarTitleDisplayMode(.inline)
            .tint(BadmintonTheme.mint)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(BadmintonTheme.coral)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("發布") {
                        // 驗證：開始時間至少 30 分鐘後（否則馬上流團）
                        guard startDate >= Date().addingTimeInterval(1800) else {
                            showTimeAlert = true
                            return
                        }
                        matchVM.selectedGym = selectedGym
                        matchVM.startDate = startDate
                        matchVM.endDate = endDate
                        matchVM.price = price
                        matchVM.minPlayers = minPlayers
                        matchVM.maxPlayers = maxPlayers
                        matchVM.minLevel = minLevel
                        matchVM.maxLevel = maxLevel
                        matchVM.teamName = teamName
                        matchVM.courtNumber = courtNumber
                        matchVM.note = note
                        matchVM.shuttleType = shuttleType
                        matchVM.parkingInfo = parkingInfo
                        matchVM.airConditioning = airConditioning
                        matchVM.createMatch()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(BadmintonTheme.mint)
                    .disabled(selectedGym == nil)
                }
            }
            .sheet(isPresented: $showGymPicker) {
                GymPickerView(selectedGym: $selectedGym)
            }
            .sheet(isPresented: $showLevelPicker) {
                LevelRangePickerView(minLevel: $minLevel, maxLevel: $maxLevel)
            }
            .alert("開始時間太近", isPresented: $showTimeAlert) {
                Button("確定", role: .cancel) {}
            } message: {
                Text("開始時間至少需在 30 分鐘後，否則揪團可能立即流團。")
            }
            .onAppear {
                if let preselectedGym, selectedGym == nil {
                    selectedGym = preselectedGym
                }
            }
        }
    }

    // MARK: - 級數範圍標籤

    private var levelRangeLabel: String {
        switch (minLevel, maxLevel) {
        case (.none, .none): return "不限"
        case let (.some(lo), .some(hi)) where lo == hi: return lo.shortLabel
        case let (.some(lo), .some(hi)): return "\(lo.shortLabel) ~ \(hi.shortLabel)"
        case let (.some(lo), nil): return "\(lo.shortLabel) 以上"
        case let (nil, .some(hi)): return "\(hi.shortLabel) 以下"
        }
    }

    // MARK: - 套用模板

    private func applyTemplate(_ template: MatchTemplateService.MatchTemplate) {
        if let gym = templateService.gym(for: template) {
            selectedGym = gym
        }
        let newStart = templateService.nextStartDate(for: template)
        startDate = newStart
        endDate = templateService.endDate(for: template, startDate: newStart)
        price = template.price
        minPlayers = template.minPlayers
        maxPlayers = template.maxPlayers
        minLevel = template.minLevel
        maxLevel = template.maxLevel
        courtNumber = template.courtNumber ?? ""
        note = template.note ?? ""
        shuttleType = template.shuttleTypeRaw ?? ""
        parkingInfo = template.parkingInfo
        airConditioning = template.airConditioning
    }
}

// MARK: - Gym Picker（收藏優先 = 省 API）

struct GymPickerView: View {
    @Binding var selectedGym: Gym?
    @Environment(\.dismiss) private var dismiss
    private let favoriteService = FavoriteGymService.shared
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            List {
                // 收藏球館優先顯示（零 API 成本）
                if !filteredFavorites.isEmpty {
                    Section {
                        ForEach(filteredFavorites) { gym in
                            GymPickerRow(gym: gym, isSelected: selectedGym?.id == gym.id) {
                                selectedGym = gym
                                dismiss()
                            }
                        }
                    } header: {
                        Label("我的最愛", systemImage: "heart.fill")
                            .foregroundStyle(.red)
                            .font(.caption)
                    } footer: {
                        Text("從收藏選擇不消耗 API 額度")
                            .font(.caption2)
                    }
                }

                // 其他球館
                Section("所有球館") {
                    ForEach(filteredOtherGyms) { gym in
                        GymPickerRow(gym: gym, isSelected: selectedGym?.id == gym.id) {
                            selectedGym = gym
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("選擇場地")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "搜尋球館名稱")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }

    private var filteredFavorites: [Gym] {
        let favs = favoriteService.favoriteGyms
        if searchText.isEmpty { return favs }
        return favs.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.address.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var filteredOtherGyms: [Gym] {
        let favoriteIDs = Set(favoriteService.favoriteGyms.map(\.id))
        let others = GymDataProvider.shared.gyms.filter { !favoriteIDs.contains($0.id) }
        if searchText.isEmpty { return others }
        return others.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.address.localizedCaseInsensitiveContains(searchText)
        }
    }
}

// MARK: - 球館選擇列

struct GymPickerRow: View {
    let gym: Gym
    let isSelected: Bool
    let onTap: () -> Void
    private let favoriteService = FavoriteGymService.shared

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(gym.name)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundStyle(.primary)

                        if favoriteService.isFavorite(gym) {
                            Image(systemName: "heart.fill")
                                .font(.caption2)
                                .foregroundStyle(.red)
                        }
                    }
                    Text(gym.address)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }
        }
    }
}

// MARK: - 程度範圍選擇器（最低 ~ 最高）

struct LevelRangePickerView: View {
    @Binding var minLevel: SkillLevel?
    @Binding var maxLevel: SkillLevel?
    @Environment(\.dismiss) private var dismiss
    @State private var pickingMin = true

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $pickingMin) {
                    Text("最低程度").tag(true)
                    Text("最高程度").tag(false)
                }
                .pickerStyle(.segmented)
                .padding()

                List {
                    let current = pickingMin ? minLevel : maxLevel
                    Button {
                        if pickingMin { minLevel = nil } else { maxLevel = nil }
                    } label: {
                        HStack {
                            Text("🌟")
                                .font(.title3)
                            Text("不限")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundStyle(.primary)
                            Spacer()
                            if current == nil {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }
                        }
                    }

                    ForEach(SkillLevel.groupedLevels, id: \.stage) { group in
                        Section(group.stage) {
                            ForEach(group.levels) { level in
                                Button {
                                    if pickingMin { minLevel = level } else { maxLevel = level }
                                } label: {
                                    HStack(spacing: 10) {
                                        Text(level.icon)
                                            .font(.title3)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(level.shortLabel)
                                                .font(.subheadline)
                                                .fontWeight(.medium)
                                                .foregroundStyle(.primary)
                                            Text(level.levelDescription)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer()
                                        if current == level {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(.green)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("選擇程度範圍")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
}

#Preview {
    CreateMatchView()
        .environment(MatchViewModel())
}
