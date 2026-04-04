import SwiftUI
import MapKit

struct MatchDetailView: View {
    let match: Match
    @Environment(MatchViewModel.self) private var matchVM
    @Environment(AuthViewModel.self) private var authVM
    @Environment(ChatViewModel.self) private var chatVM
    @State private var showNavigationOptions = false
    @State private var showCancelConfirm = false
    @State private var showGuestSheet = false
    @State private var showJoinWithFriends = false
    @State private var friendNames: [String] = [""]
    @State private var showRatingView = false
    @State private var ratingTargetUser: AppUser?
    @State private var ratingTargetRole: RatingRole = .member
    @State private var chatRoomDestination: ChatRoom?
    @State private var loadedPlayers: [String: AppUser] = [:]  // 預載玩家快取

    private var isJoined: Bool { matchVM.isCurrentUserJoined(liveMatch) }
    private var isHost: Bool { matchVM.isCurrentUserHost(liveMatch) }
    private var isCompleted: Bool { liveMatch.status == .completed }
    private var canRate: Bool { isCompleted && isJoined }

    /// 從 ViewModel 取得最新版 match（狀態可能已被更新）
    private var liveMatch: Match {
        matchVM.matches.first(where: { $0.id == match.id }) ?? match
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                mapAndGymSection
                Divider()
                detailsSection
                if let note = match.note, !note.isEmpty {
                    noteSection(note)
                }
                Divider()
                playersSection
            }
            .padding()
        }
        .navigationTitle("活動詳情")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: liveMatch.id) {
            // 立即檢查活動是否應標記為已結束（避免等待 60s timer）
            matchVM.checkAutoExpire()
            // 預載所有參與者的 User 資料，讓評分按鈕能正確顯示
            await withTaskGroup(of: (String, AppUser?).self) { group in
                for pid in liveMatch.playerIDs {
                    group.addTask {
                        let user = await UserCacheService.shared.fetchUser(uid: pid)
                        return (pid, user)
                    }
                }
                for await (pid, user) in group {
                    if let user {
                        await MainActor.run { loadedPlayers[pid] = user }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            // Action button
            if liveMatch.status == .expired {
                // 已流團提示
                VStack(spacing: 4) {
                    Text("此活動已流團")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("報名人數不足，活動自動取消")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(.ultraThinMaterial)
            } else if liveMatch.status == .cancelled {
                Text("此活動已被主揪取消")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.ultraThinMaterial)
            } else if liveMatch.status == .open || liveMatch.status == .full {
                VStack(spacing: 6) {
                    // 已加入者（含主揪）顯示聊天室入口
                    if isJoined || isHost {
                        Button {
                            chatRoomDestination = chatVM.ensureChatRoom(for: liveMatch)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "bubble.left.and.bubble.right.fill")
                                Text("進入聊天室")
                            }
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.blue)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .padding(.horizontal)
                    }

                    if isHost {
                        // 主揪：顯示取消按鈕或已過期限提示
                        if liveMatch.hostCanCancel {
                            Button {
                                showCancelConfirm = true
                            } label: {
                                Text("取消揪團")
                                    .fontWeight(.semibold)
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(.red)
                                    .foregroundStyle(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                            .padding(.horizontal)

                            Text(liveMatch.timeUntilDeadline)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("你是這場活動的主揪（已過取消期限）")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                                .padding()
                        }
                    } else if isJoined {
                        Button {
                            matchVM.leaveMatch(match)
                        } label: {
                            Text("取消報名")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(.red)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .disabled(!match.canCancel)
                        .padding(.horizontal)

                        if !match.canCancel {
                            Text("活動開始前 2 小時內無法取消")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    } else if !liveMatch.isFull {
                        // 我要參加
                        Button {
                            guard authVM.requireAuth() else { return }
                            matchVM.joinMatch(liveMatch)
                        } label: {
                            Text("我要參加 \u{1F3F8}")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(.green)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .padding(.horizontal)

                        // 帶朋友一起報名
                        if liveMatch.spotsLeft > 1 {
                            Button {
                                guard authVM.requireAuth() else { return }
                                friendNames = [""]
                                showJoinWithFriends = true
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "person.2.badge.plus")
                                    Text("帶朋友一起報名")
                                }
                                .font(.subheadline)
                                .foregroundStyle(.blue)
                            }
                        }
                    }
                }
                .padding(.vertical, 8)
                .background(.ultraThinMaterial)
            }
        }
        .sheet(isPresented: $showRatingView) {
            if let targetUser = ratingTargetUser {
                RatingView(
                    targetUser: targetUser,
                    match: liveMatch,
                    targetRole: ratingTargetRole,
                    onDismiss: {
                        showRatingView = false
                    }
                )
            }
        }
        .navigationDestination(item: $chatRoomDestination) { room in
            ChatRoomView(room: room)
                .environment(chatVM)
        }
        .confirmationDialog("選擇導航方式", isPresented: $showNavigationOptions) {
            Button("Apple 地圖") {
                openAppleMaps()
            }
            Button("Google 地圖") {
                openGoogleMaps()
            }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog("確定要取消揪團嗎？", isPresented: $showCancelConfirm) {
            Button("確定取消", role: .destructive) {
                matchVM.cancelMatch(liveMatch)
            }
            Button("不取消", role: .cancel) {}
        } message: {
            Text("取消後所有參加者將收到通知，此操作無法復原。")
        }
        // 團主預加線下報名者（批次新增）
        .sheet(isPresented: $showGuestSheet) {
            AddGuestSheet(match: liveMatch) { names in
                matchVM.addGuestPlayers(to: liveMatch, names: names)
            }
        }
        // 帶朋友一起報名
        .sheet(isPresented: $showJoinWithFriends) {
            JoinWithFriendsSheet(
                match: liveMatch,
                friendNames: $friendNames,
                onJoin: { names in
                    matchVM.joinMatch(liveMatch, guestNames: names)
                }
            )
        }
    }

    @ViewBuilder
    private var mapAndGymSection: some View {
        Map {
            Marker(match.gym.name, coordinate: match.gym.coordinate)
                .tint(.green)
        }
        .frame(height: 200)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .onTapGesture {
            showNavigationOptions = true
        }

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(match.gym.name)
                    .font(.title2)
                    .fontWeight(.bold)
                Spacer()
                FavoriteButton(gym: match.gym)
                StatusBadge(status: liveMatch.status)
            }
            Label(match.gym.address, systemImage: "mappin.circle")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var detailsSection: some View {
        VStack(spacing: 14) {
            DetailRow(icon: "calendar", title: "日期", value: match.formattedDate)
            DetailRow(icon: "clock", title: "時間", value: match.formattedTimeRange)
            DetailRow(icon: "dollarsign.circle", title: "費用", value: match.formattedPrice)
            DetailRow(icon: "person.circle", title: "主揪", value: match.hostName)
            if let team = match.teamName {
                DetailRow(icon: "shield.fill", title: "隊名", value: team)
            }
            if let court = match.courtNumber {
                DetailRow(icon: "sportscourt", title: "場地", value: court)
            }
            if let levelText = levelRangeText(min: match.minLevel, max: match.maxLevel) {
                DetailRow(icon: "chart.bar", title: "程度要求", value: levelText)
            }
            if let shuttle = match.shuttleType, !shuttle.isEmpty {
                DetailRow(icon: "sportscourt", title: "球種", value: shuttle)
            }
            if let parking = match.parkingInfo {
                DetailRow(icon: "car", title: "停車", value: "\(parking.icon) \(parking.displayName)")
            }
            if let ac = match.airConditioning {
                DetailRow(icon: "snowflake", title: "冷氣", value: "\(ac.icon) \(ac.displayName)")
            }
        }
    }

    @ViewBuilder
    private func noteSection(_ note: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("備註")
                .font(.headline)
            Text(note)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    @ViewBuilder
    private var playersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("參加者")
                    .font(.headline)
                Spacer()
                Text("\(liveMatch.totalPlayerCount)/\(liveMatch.maxPlayers)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("（\(liveMatch.minPlayers)~\(liveMatch.maxPlayers) 人）")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            if liveMatch.totalPlayerCount < liveMatch.minPlayers && liveMatch.status == .open {
                playerCountWarning
            }

            if liveMatch.hasMinimumPlayers && !liveMatch.isFull && liveMatch.status == .open {
                playerCountSuccess
            }

            playerProgressBar

            playersList

            if !liveMatch.guestPlayers.isEmpty {
                Divider()
                guestPlayersList
            }

            if isHost && !liveMatch.isFull && (liveMatch.status == .open) {
                addGuestButton
            }

            if canRate {
                ratingSection
            }
        }
    }

    @ViewBuilder
    private var playerCountWarning: some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text("至少需要 \(liveMatch.minPlayers) 人才能成團（目前 \(liveMatch.totalPlayerCount) 人）")
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }

    @ViewBuilder
    private var playerCountSuccess: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Text("已達成團人數！還可加入 \(liveMatch.spotsLeft) 人")
                .font(.caption)
                .foregroundStyle(.green)
        }
    }

    @ViewBuilder
    private var playerProgressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(.systemGray5))

                RoundedRectangle(cornerRadius: 4)
                    .fill(liveMatch.isFull ? .orange : (liveMatch.hasMinimumPlayers ? .green : .yellow))
                    .frame(width: geo.size.width * Double(liveMatch.totalPlayerCount) / Double(liveMatch.maxPlayers))

                Rectangle()
                    .fill(.orange.opacity(0.8))
                    .frame(width: 2)
                    .offset(x: geo.size.width * Double(liveMatch.minPlayers) / Double(liveMatch.maxPlayers) - 1)
            }
        }
        .frame(height: 8)
    }

    @ViewBuilder
    private var playersList: some View {
        ForEach(liveMatch.playerIDs, id: \.self) { playerID in
            let user = loadedPlayers[playerID] ?? UserCacheService.shared.cachedUser(for: playerID)
            if let user {
                PlayerRow(user: user, isHost: playerID == liveMatch.hostID)
            } else {
                // 載入中佔位
                HStack(spacing: 12) {
                    Circle().fill(Color(.systemGray5)).frame(width: 40, height: 40)
                    RoundedRectangle(cornerRadius: 4).fill(Color(.systemGray5)).frame(width: 100, height: 14)
                    Spacer()
                }
                .padding(.vertical, 2)
                .redacted(reason: .placeholder)
            }
        }
    }

    @ViewBuilder
    private var guestPlayersList: some View {
        ForEach(liveMatch.guestPlayers) { guest in
            GuestPlayerRow(
                guest: guest,
                canRemove: isHost,
                onRemove: {
                    matchVM.removeGuestPlayer(from: liveMatch, guestID: guest.id)
                }
            )
        }
    }

    @ViewBuilder
    private var addGuestButton: some View {
        Button {
            showGuestSheet = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "person.badge.plus")
                Text("預加線下報名者")
            }
            .font(.subheadline)
            .foregroundStyle(.blue)
            .padding(.vertical, 6)
        }
    }

    private func levelRangeText(min: SkillLevel?, max: SkillLevel?) -> String? {
        switch (min, max) {
        case (.none, .none): return nil
        case let (.some(lo), .some(hi)) where lo == hi: return "\(lo.icon) \(lo.shortLabel)"
        case let (.some(lo), .some(hi)): return "\(lo.shortLabel) ~ \(hi.shortLabel)"
        case let (.some(lo), nil): return "\(lo.shortLabel) 以上"
        case let (nil, .some(hi)): return "\(hi.shortLabel) 以下"
        }
    }

    @ViewBuilder
    private var ratingSection: some View {
        Divider()
        HStack {
            Text("評分")
                .font(.headline)
            Spacer()
            Text("互相評價本次體驗")
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        VStack(spacing: 8) {
            ForEach(liveMatch.playerIDs, id: \.self) { playerID in
                let myID = authVM.currentUser?.id ?? ""
                if playerID != myID {
                    let user = loadedPlayers[playerID]
                    let isHostPlayer = (playerID == liveMatch.hostID)
                    let displayName = user?.displayName ?? (isHostPlayer ? liveMatch.hostName : "球友")
                    Button {
                        let target = user ?? AppUser(
                            id: playerID,
                            displayName: displayName,
                            avatarURL: nil,
                            skillLevel: .beginner1,
                            creditRating: 5.0,
                            joinedCount: 0,
                            createdAt: Date()
                        )
                        ratingTargetUser = target
                        ratingTargetRole = isHostPlayer ? .host : .member
                        showRatingView = true
                    } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(Color(.systemGray5))
                                    .frame(width: 40, height: 40)
                                Text(String(displayName.prefix(1)))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(displayName)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Text(user?.skillLevel.shortLabel ?? (isHostPlayer ? "主揪" : "參加者"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Label("評分", systemImage: "star.fill")
                                .font(.caption2)
                                .foregroundStyle(.blue)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }   // ratingSection end

    private func openAppleMaps() {
        let addr = match.gym.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "http://maps.apple.com/?daddr=\(addr)") {
            UIApplication.shared.open(url)
        }
    }

    private func openGoogleMaps() {
        let addr = match.gym.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let googleURL = "comgooglemaps://?daddr=\(addr)&directionsmode=driving"
        let webURL = "https://www.google.com/maps/dir/?api=1&destination=\(addr)"

        if let url = URL(string: googleURL), UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else if let url = URL(string: webURL) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Detail Row

struct DetailRow: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        HStack {
            Label(title, systemImage: icon)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 120, alignment: .leading)

            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)

            Spacer()
        }
    }
}

// MARK: - Player Row

struct PlayerRow: View {
    let user: AppUser
    let isHost: Bool

    var body: some View {
        HStack(spacing: 12) {
            // Avatar
            ZStack {
                Circle()
                    .fill(Color(.systemGray5))
                    .frame(width: 40, height: 40)
                Text(String(user.displayName.prefix(1)))
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(user.displayName)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    if isHost {
                        Text("主揪")
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.blue.opacity(0.15))
                            .foregroundStyle(.blue)
                            .clipShape(Capsule())
                    }
                }
                HStack(spacing: 3) {
                    Text(user.skillLevel.icon)
                    Text("\(user.skillLevel.shortLabel) \(user.skillLevel.stageName)")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            CreditScoreView(rating: user.creditRating, compact: true)
        }
    }
}

// MARK: - 線下報名者列

struct GuestPlayerRow: View {
    let guest: GuestPlayer
    let canRemove: Bool
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Avatar（灰底虛線框）
            ZStack {
                Circle()
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4]))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 40)
                Text(String(guest.name.prefix(1)))
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(guest.name)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    Text("線下報名")
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.purple.opacity(0.15))
                        .foregroundStyle(.purple)
                        .clipShape(Capsule())
                }
                Text("\(guest.addedByName) 代為報名")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if canRemove {
                Button(role: .destructive) {
                    onRemove()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.red.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - 批次預加線下報名者 Sheet

struct AddGuestSheet: View {
    let match: Match
    let onAdd: ([String]) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var stepperCount = 1
    @State private var batchText = ""
    @State private var mode = 0 // 0 = stepper, 1 = batch

    private var spotsAvailable: Int { max(1, match.spotsLeft) }

    var body: some View {
        NavigationStack {
            Form {
                Picker("新增方式", selection: $mode) {
                    Text("快速新增").tag(0)
                    Text("批次匯入").tag(1)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))

                if mode == 0 {
                    Section("快速新增") {
                        Stepper(
                            value: $stepperCount,
                            in: 1...spotsAvailable
                        ) {
                            HStack {
                                Text("新增人數")
                                Spacer()
                                Text("\(stepperCount) 位")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section {
                        ForEach(1...stepperCount, id: \.self) { i in
                            Label("球友\(i)", systemImage: "person")
                                .foregroundStyle(.secondary)
                        }
                    } header: {
                        Text("將新增以下名稱（報名後可由主揪修改）")
                    }
                } else {
                    Section("批次匯入") {
                        TextEditor(text: $batchText)
                            .frame(minHeight: 120)
                        Text("每行一個名字，或用逗號、頓號分隔")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if !parsedNames.isEmpty {
                        Section("將新增 \(parsedNames.count) 位球友") {
                            ForEach(parsedNames, id: \.self) { name in
                                Label(name, systemImage: "person")
                            }
                        }
                    }
                }
            }
            .navigationTitle("預加線下報名者")
            .navigationBarTitleDisplayMode(.inline)
            .tint(.green)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加入") {
                        onAdd(mode == 0
                            ? (1...stepperCount).map { "球友\($0)" }
                            : parsedNames
                        )
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(mode == 1 && parsedNames.isEmpty)
                }
            }
        }
    }

    private var parsedNames: [String] {
        Array(
            batchText
                .components(separatedBy: CharacterSet(charactersIn: "\n,，、 "))
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .prefix(spotsAvailable)
        )
    }
}

// MARK: - 帶朋友報名 Sheet

struct JoinWithFriendsSheet: View {
    let match: Match
    @Binding var friendNames: [String]
    let onJoin: ([String]) -> Void
    @Environment(\.dismiss) private var dismiss

    /// 最多可帶的朋友數 = 剩餘位置 - 自己（1）
    private var maxFriends: Int {
        max(0, match.spotsLeft - 1)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("你可以帶最多 \(maxFriends) 位朋友一起報名")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Section("朋友名字") {
                    ForEach(friendNames.indices, id: \.self) { idx in
                        HStack {
                            TextField("朋友 \(idx + 1) 的名字", text: $friendNames[idx])
                            if friendNames.count > 1 {
                                Button {
                                    friendNames.remove(at: idx)
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if friendNames.count < maxFriends {
                        Button {
                            friendNames.append("")
                        } label: {
                            HStack {
                                Image(systemName: "plus.circle.fill")
                                Text("再加一位朋友")
                            }
                            .font(.subheadline)
                            .foregroundStyle(.blue)
                        }
                    }
                }
            }
            .navigationTitle("帶朋友報名")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("一起報名") {
                        let validNames = friendNames.filter { !$0.isEmpty }
                        onJoin(validNames)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(friendNames.allSatisfy { $0.isEmpty })
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        MatchDetailView(match: Match(
            id: "preview_001",
            gym: GymDataProvider.shared.gyms[0],
            hostID: "user_001",
            hostName: "Roy",
            startTime: Date().addingTimeInterval(86400),
            endTime: Date().addingTimeInterval(86400 + 7200),
            price: 150,
            playerIDs: ["user_001"],
            guestPlayers: [],
            minPlayers: 4,
            maxPlayers: 8,
            status: .open,
            minLevel: nil,
            maxLevel: nil,
            courtNumber: nil,
            note: nil
        ))
    }
    .environment(MatchViewModel())
    .environment(AuthViewModel())
}
