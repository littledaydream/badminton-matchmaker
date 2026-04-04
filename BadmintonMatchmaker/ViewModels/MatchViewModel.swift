import Foundation
import SwiftUI
import MapKit
import FirebaseAuth
import FirebaseFirestore

@Observable
class MatchViewModel {
    var matches: [Match] = []
    var selectedMatch: Match?
    var isLoading = false
    var searchText = ""
    var alertMessage: String?

    // 篩選 state
    var selectedDate: Date? = nil
    var selectedCity: String? = nil

    // Map state
    var mapRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 25.0330, longitude: 121.5654), // Taipei
        span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
    )

    // Create match form
    var selectedGym: Gym?
    var startDate = Date().addingTimeInterval(7200)
    var endDate = Date().addingTimeInterval(14400)
    var price: Int = 150
    var minPlayers: Int = 4
    var maxPlayers: Int = 8
    var minLevel: SkillLevel?
    var maxLevel: SkillLevel?
    var teamName: String = ""
    var courtNumber: String = ""
    var note: String = ""
    var shuttleType: String = ""
    var parkingInfo: ParkingInfo?
    var airConditioning: AirConditioning?

    private let gymProvider = GymDataProvider.shared
    private let firestore = FirestoreService.shared
    private var expireTimer: Timer?
    private var matchListener: ListenerRegistration?

    init() {
        startListening()
        // 每 60 秒檢查一次自動流團
        expireTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.checkAutoExpire()
        }
    }

    deinit {
        expireTimer?.invalidate()
        matchListener?.remove()
    }

    // MARK: - 即時監聽 Firestore

    func startListening() {
        isLoading = true
        matchListener = firestore.listenToActiveMatches { [weak self] matches in
            guard let self else { return }
            self.matches = matches
            self.isLoading = false
            self.checkAutoExpire()
            // 背景預載所有參與者的 User profile（讓評分按鈕秒開）
            Task {
                let allPlayerIDs = Set(matches.flatMap { $0.playerIDs })
                await UserCacheService.shared.preloadUsers(ids: Array(allPlayerIDs))
            }
        }
    }

    var filteredMatches: [Match] {
        let calendar = Calendar.current
        var result = matches.filter { $0.status == .open || $0.status == .full }

        // 日期篩選
        if let date = selectedDate {
            result = result.filter { calendar.isDate($0.startTime, inSameDayAs: date) }
        }

        // 城市篩選
        if let city = selectedCity {
            result = result.filter { $0.gym.city == city }
        }

        // 搜尋文字篩選
        if !searchText.isEmpty {
            result = result.filter {
                $0.gym.name.localizedCaseInsensitiveContains(searchText) ||
                $0.hostName.localizedCaseInsensitiveContains(searchText) ||
                $0.gym.address.localizedCaseInsensitiveContains(searchText)
            }
        }

        // 排序：收藏球館優先 → 時間由早到晚
        let favService = FavoriteGymService.shared
        result.sort { a, b in
            let aFav = favService.isFavorite(a.gym)
            let bFav = favService.isFavorite(b.gym)
            if aFav != bFav { return aFav }
            return a.startTime < b.startTime
        }

        return result
    }

    /// 本週日期列表（週一到週日）
    var weekDates: [(date: Date, label: String, dayLabel: String)] {
        let calendar = Calendar.current
        let today = Date()
        // 找到本週一
        var startOfWeek = today
        while calendar.component(.weekday, from: startOfWeek) != 2 { // 2 = Monday
            startOfWeek = calendar.date(byAdding: .day, value: -1, to: startOfWeek)!
        }
        startOfWeek = calendar.startOfDay(for: startOfWeek)

        let weekdayNames = ["週一", "週二", "週三", "週四", "週五", "週六", "週日"]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.dateFormat = "M/d"

        return (0..<7).map { offset in
            let date = calendar.date(byAdding: .day, value: offset, to: startOfWeek)!
            return (date: date, label: weekdayNames[offset], dayLabel: formatter.string(from: date))
        }
    }

    /// 有球館的城市列表（始終顯示，方便篩選）
    var activeCities: [String] {
        let gymCities = Set(GymDataProvider.shared.gyms.map { $0.city })
        return Gym.allCities.filter { gymCities.contains($0) }
    }

    /// 收藏球館的活動
    var favoriteMatches: [Match] {
        filteredMatches.filter { FavoriteGymService.shared.isFavorite($0.gym) }
    }

    /// 非收藏球館的活動
    var otherMatches: [Match] {
        filteredMatches.filter { !FavoriteGymService.shared.isFavorite($0.gym) }
    }

    var mapAnnotations: [Match] {
        filteredMatches
    }

    var availableGyms: [Gym] {
        gymProvider.gyms
    }

    // MARK: - 報名 / 退出

    private var currentUserID: String {
        Auth.auth().currentUser?.uid ?? ""
    }

    private var currentUserName: String {
        Auth.auth().currentUser?.displayName ?? "球友"
    }

    /// 報名（可帶朋友）
    func joinMatch(_ match: Match, guestNames: [String] = []) {
        guard let idx = matches.firstIndex(where: { $0.id == match.id }) else { return }
        let userID = currentUserID
        let userName = currentUserName

        if !matches[idx].playerIDs.contains(userID) {
            matches[idx].playerIDs.append(userID)
        }

        for name in guestNames where !name.isEmpty {
            let guest = GuestPlayer(
                id: UUID().uuidString,
                name: name,
                addedByUserID: userID,
                addedByName: userName
            )
            matches[idx].guestPlayers.append(guest)
        }

        if matches[idx].isFull {
            matches[idx].status = .full
        }

        // 排程活動提醒通知
        NotificationService.shared.scheduleMatchReminder(
            matchID: matches[idx].id,
            gymName: matches[idx].gym.name,
            startTime: matches[idx].startTime
        )

        syncMatch(matches[idx])
    }

    /// 取消報名（同時移除自己帶的朋友）
    func leaveMatch(_ match: Match) {
        guard let idx = matches.firstIndex(where: { $0.id == match.id }) else { return }
        let userID = currentUserID
        matches[idx].playerIDs.removeAll { $0 == userID }
        matches[idx].guestPlayers.removeAll { $0.addedByUserID == userID }
        if matches[idx].status == .full {
            matches[idx].status = .open
        }
        // 取消活動提醒
        NotificationService.shared.cancelMatchReminder(matchID: match.id)
        syncMatch(matches[idx])
    }

    /// 團主預加線下報名者
    func addGuestPlayer(to match: Match, name: String) {
        guard let idx = matches.firstIndex(where: { $0.id == match.id }) else { return }
        guard !matches[idx].isFull else { return }
        let guest = GuestPlayer(
            id: UUID().uuidString,
            name: name,
            addedByUserID: currentUserID,
            addedByName: currentUserName
        )
        matches[idx].guestPlayers.append(guest)
        if matches[idx].isFull {
            matches[idx].status = .full
        }
        syncMatch(matches[idx])
    }

    /// 團主批次預加線下報名者（一次 Firestore 同步）
    func addGuestPlayers(to match: Match, names: [String]) {
        guard let idx = matches.firstIndex(where: { $0.id == match.id }) else { return }
        let userID = currentUserID
        let userName = currentUserName
        for name in names where !name.isEmpty {
            guard !matches[idx].isFull else { break }
            matches[idx].guestPlayers.append(GuestPlayer(
                id: UUID().uuidString, name: name,
                addedByUserID: userID, addedByName: userName
            ))
        }
        if matches[idx].isFull { matches[idx].status = .full }
        syncMatch(matches[idx])
    }

    /// 團主移除線下報名者
    func removeGuestPlayer(from match: Match, guestID: String) {
        guard let idx = matches.firstIndex(where: { $0.id == match.id }) else { return }
        matches[idx].guestPlayers.removeAll { $0.id == guestID }
        if matches[idx].status == .full && !matches[idx].isFull {
            matches[idx].status = .open
        }
        syncMatch(matches[idx])
    }

    // MARK: - 流團機制

    /// 主揪取消揪團
    func cancelMatch(_ match: Match) {
        guard let idx = matches.firstIndex(where: { $0.id == match.id }) else { return }
        matches[idx].status = .cancelled
        syncMatch(matches[idx])
        print("❌ [Match] 主揪取消揪團：\(match.gym.name)")
    }

    /// 檢查自動流團 + 自動結束
    func checkAutoExpire() {
        for i in matches.indices {
            // 自動流團：開始前 1 小時，人數不足
            if matches[i].status == .open && matches[i].isExpired {
                matches[i].status = .expired
                syncMatch(matches[i])
                print("⏰ [Match] 自動流團：\(matches[i].gym.name)（僅 \(matches[i].totalPlayerCount) 人報名）")
            }
            // 自動結束：活動結束時間已過（開放評分）
            if (matches[i].status == .open || matches[i].status == .full)
                && Date() > matches[i].endTime {
                matches[i].status = .completed
                syncMatch(matches[i])
                print("✅ [Match] 活動已結束，開放評分：\(matches[i].gym.name)")
            }
        }
    }

    /// 近期已結束的揪團（供評分用）
    var completedMatches: [Match] {
        let uid = Auth.auth().currentUser?.uid ?? ""
        let sevenDaysAgo = Date().addingTimeInterval(-7 * 24 * 3600)
        return matches
            .filter { $0.status == .completed && $0.playerIDs.contains(uid) && $0.endTime > sevenDaysAgo }
            .sorted { $0.endTime > $1.endTime }
    }

    // MARK: - 建立揪團

    func createMatch() {
        guard let gym = selectedGym else { return }
        let newMatch = Match(
            id: "match_\(UUID().uuidString.prefix(8))",
            gym: gym,
            hostID: currentUserID,
            hostName: currentUserName,
            startTime: startDate,
            endTime: endDate,
            price: price,
            playerIDs: [currentUserID],
            guestPlayers: [],
            minPlayers: minPlayers,
            maxPlayers: maxPlayers,
            status: .open,
            minLevel: minLevel,
            maxLevel: maxLevel,
            teamName: teamName.isEmpty ? nil : teamName,
            courtNumber: courtNumber.isEmpty ? nil : courtNumber,
            note: note.isEmpty ? nil : note,
            shuttleType: shuttleType.isEmpty ? nil : shuttleType,
            parkingInfo: parkingInfo,
            airConditioning: airConditioning
        )
        matches.insert(newMatch, at: 0)

        // 寫入 Firestore
        Task {
            do {
                try await firestore.createMatch(newMatch)
            } catch {
                await MainActor.run { alertMessage = "建立揪團失敗：\(error.localizedDescription)" }
                print("⚠️ [Match] 建立揪團失敗：\(error)")
            }
        }

        // 儲存為模板
        MatchTemplateService.shared.saveTemplate(from: newMatch)
        resetForm()
    }

    func isCurrentUserJoined(_ match: Match) -> Bool {
        match.playerIDs.contains(currentUserID)
    }

    func isCurrentUserHost(_ match: Match) -> Bool {
        match.hostID == currentUserID
    }

    // MARK: - Firestore 同步

    private func syncMatch(_ match: Match) {
        Task {
            do {
                try await firestore.updateMatch(match)
            } catch {
                await MainActor.run { alertMessage = "同步失敗：\(error.localizedDescription)" }
                print("⚠️ [Match] 同步失敗：\(error)")
            }
        }
    }

    private func resetForm() {
        selectedGym = nil
        startDate = Date().addingTimeInterval(86400)
        endDate = Date().addingTimeInterval(86400 + 7200)
        price = 150
        minPlayers = 4
        maxPlayers = 8
        minLevel = nil
        maxLevel = nil
        teamName = ""
        courtNumber = ""
        note = ""
        shuttleType = ""
        parkingInfo = nil
        airConditioning = nil
    }
}
