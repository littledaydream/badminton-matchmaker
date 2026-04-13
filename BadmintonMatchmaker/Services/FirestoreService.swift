import Foundation
import FirebaseFirestore

/// Firestore 統一資料層 — 雲端資料讀寫
class FirestoreService {
    static let shared = FirestoreService()
    private let db = Firestore.firestore()

    private init() {}

    // MARK: - Collections
    private var usersRef: CollectionReference { db.collection("users") }
    private var matchesRef: CollectionReference { db.collection("matches") }

    // ──────────────────────────────────────────────
    // MARK: - User CRUD
    // ──────────────────────────────────────────────

    /// 建立或更新使用者資料
    func saveUser(_ user: AppUser) async throws {
        let data: [String: Any] = [
            "displayName": user.displayName,
            "avatarURL": user.avatarURL ?? "",
            "skillLevel": user.skillLevel.rawValue,
            "creditRating": user.creditRating,
            "joinedCount": user.joinedCount,
            "createdAt": Timestamp(date: user.createdAt),
        ]
        try await usersRef.document(user.id).setData(data, merge: true)
    }

    /// 讀取使用者
    func fetchUser(uid: String) async throws -> AppUser? {
        let doc = try await usersRef.document(uid).getDocument()
        guard let d = doc.data() else { return nil }
        return AppUser(
            id: uid,
            displayName: d["displayName"] as? String ?? "球友",
            avatarURL: (d["avatarURL"] as? String)?.isEmpty == true ? nil : d["avatarURL"] as? String,
            skillLevel: SkillLevel(rawValue: d["skillLevel"] as? String ?? "") ?? .beginner1,
            creditRating: d["creditRating"] as? Double ?? 5.0,
            joinedCount: d["joinedCount"] as? Int ?? 0,
            createdAt: (d["createdAt"] as? Timestamp)?.dateValue() ?? Date()
        )
    }

    /// 刪除使用者資料（帳號刪除時用）
    func deleteUser(uid: String) async throws {
        try await usersRef.document(uid).delete()
    }

    /// 儲存 FCM Token（推播通知用）
    func saveFCMToken(uid: String, token: String) async throws {
        try await usersRef.document(uid).setData([
            "fcmToken": token,
            "fcmTokenUpdatedAt": Timestamp(date: Date()),
        ], merge: true)
    }

    /// 更新用戶頭像 URL
    func updateAvatarURL(uid: String, url: String) async throws {
        try await usersRef.document(uid).updateData([
            "avatarURL": url,
        ])
    }

    /// 移除 FCM Token（登出時用）
    func removeFCMToken(uid: String) async throws {
        try await usersRef.document(uid).updateData([
            "fcmToken": FieldValue.delete(),
        ])
    }

    /// 監聽新用戶加入（用於通知）
    func listenToNewUsers(
        onNewUser: @escaping (AppUser) -> Void
    ) -> ListenerRegistration {
        let thirtySecondsAgo = Date(timeIntervalSinceNow: -30)
        return usersRef
            .whereField("createdAt", isGreaterThan: Timestamp(date: thirtySecondsAgo))
            .order(by: "createdAt", descending: true)
            .addSnapshotListener { snapshot, error in
                if let error {
                    print("❌ [Firestore] 監聽新用戶失敗：\(error.localizedDescription)")
                    return
                }
                guard let docs = snapshot?.documentChanges else { return }

                for change in docs where change.type == .added {
                    let data = change.document.data()
                    let uid = change.document.documentID
                    let user = AppUser(
                        id: uid,
                        displayName: data["displayName"] as? String ?? "球友",
                        avatarURL: (data["avatarURL"] as? String)?.isEmpty == true ? nil : data["avatarURL"] as? String,
                        skillLevel: SkillLevel(rawValue: data["skillLevel"] as? String ?? "") ?? .beginner1,
                        creditRating: data["creditRating"] as? Double ?? 5.0,
                        joinedCount: data["joinedCount"] as? Int ?? 0,
                        createdAt: (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
                    )
                    print("✅ [Firestore] 偵測到新用戶：\(user.displayName)")
                    onNewUser(user)
                }
            }
    }

    // ──────────────────────────────────────────────
    // MARK: - Match CRUD
    // ──────────────────────────────────────────────

    /// 建立新揪團
    func createMatch(_ match: Match) async throws {
        let data = matchToDict(match)
        do {
            try await matchesRef.document(match.id).setData(data)
            print("✅ [Firestore] 揪團建立成功: \(match.id)")
        } catch {
            print("❌ [Firestore] 揪團建立失敗: \(error.localizedDescription)")
            throw error
        }
    }

    /// 更新揪團（報名、取消、狀態變更等）
    func updateMatch(_ match: Match) async throws {
        let data = matchToDict(match)
        do {
            try await matchesRef.document(match.id).setData(data, merge: true)
            print("✅ [Firestore] 揪團更新成功: \(match.id)")
        } catch {
            print("❌ [Firestore] 揪團更新失敗: \(error.localizedDescription)")
            throw error
        }
    }

    /// 讀取揪團（進行中 + 近期已結束）
    func fetchActiveMatches() async throws -> [Match] {
        let snapshot = try await matchesRef
            .whereField("status", in: ["開放中", "已額滿", "已結束"])
            .order(by: "startTime", descending: false)
            .getDocuments()
        return snapshot.documents.compactMap { dictToMatch($0.data(), id: $0.documentID) }
    }

    /// 即時監聽揪團（進行中 + 近期已結束，供評分用）
    func listenToActiveMatches(onChange: @escaping ([Match]) -> Void) -> ListenerRegistration {
        return matchesRef
            .whereField("status", in: ["開放中", "已額滿", "已結束"])
            .order(by: "startTime", descending: false)
            .addSnapshotListener { snapshot, error in
                if let error {
                    print("❌ [Firestore] listenToActiveMatches 錯誤: \(error.localizedDescription)")
                    return
                }
                guard let docs = snapshot?.documents else {
                    print("⚠️ [Firestore] listenToActiveMatches: snapshot 為空")
                    return
                }
                print("✅ [Firestore] 收到 \(docs.count) 筆揪團資料")
                let matches = docs.compactMap { self.dictToMatch($0.data(), id: $0.documentID) }
                print("✅ [Firestore] 成功解析 \(matches.count)/\(docs.count) 筆")
                onChange(matches)
            }
    }

    /// 讀取用戶參與的揪團（歷史記錄）
    func fetchUserMatches(uid: String) async throws -> [Match] {
        let snapshot = try await matchesRef
            .whereField("playerIDs", arrayContains: uid)
            .order(by: "startTime", descending: true)
            .limit(to: 50)
            .getDocuments()
        return snapshot.documents.compactMap { dictToMatch($0.data(), id: $0.documentID) }
    }

    /// 監聽新揪團發布（用於通知）
    func listenToNewMatches(
        onNewMatch: @escaping (Match) -> Void
    ) -> ListenerRegistration {
        return matchesRef
            .whereField("status", in: ["開放中", "已額滿"])
            .order(by: "startTime", descending: false)
            .addSnapshotListener { snapshot, error in
                if let error {
                    print("❌ [Firestore] 監聽新揪團失敗：\(error.localizedDescription)")
                    return
                }
                guard let docs = snapshot?.documentChanges else { return }

                for change in docs where change.type == .added {
                    let data = change.document.data()
                    let matchID = change.document.documentID
                    if let match = self.dictToMatch(data, id: matchID) {
                        print("✅ [Firestore] 偵測到新揪團：\(match.gym.name) - \(match.hostName)")
                        onNewMatch(match)
                    }
                }
            }
    }

    // MARK: Match ↔ Dictionary 轉換

    private func matchToDict(_ m: Match) -> [String: Any] {
        var d: [String: Any] = [
            "gymId": m.gym.id,
            "gymName": m.gym.name,
            "gymAddress": m.gym.address,
            "gymLatitude": m.gym.latitude,
            "gymLongitude": m.gym.longitude,
            "hostID": m.hostID,
            "hostName": m.hostName,
            "startTime": Timestamp(date: m.startTime),
            "endTime": Timestamp(date: m.endTime),
            "price": m.price,
            "playerIDs": m.playerIDs,
            "guestPlayers": m.guestPlayers.map { guestToDict($0) },
            "minPlayers": m.minPlayers,
            "maxPlayers": m.maxPlayers,
            "status": m.status.rawValue,
        ]
        if let level = m.minLevel { d["minLevel"] = level.rawValue }
        if let level = m.maxLevel { d["maxLevel"] = level.rawValue }
        if let team = m.teamName { d["teamName"] = team }
        if let court = m.courtNumber { d["courtNumber"] = court }
        if let note = m.note { d["note"] = note }
        if let shuttle = m.shuttleType, !shuttle.isEmpty { d["shuttleType"] = shuttle }
        if let parking = m.parkingInfo { d["parkingInfo"] = parking.rawValue }
        if let ac = m.airConditioning { d["airConditioning"] = ac.rawValue }
        return d
    }

    private func dictToMatch(_ d: [String: Any], id: String) -> Match? {
        guard let gymId = d["gymId"] as? String,
              let gymName = d["gymName"] as? String,
              let gymAddress = d["gymAddress"] as? String,
              let startTS = d["startTime"] as? Timestamp,
              let endTS = d["endTime"] as? Timestamp,
              let statusRaw = d["status"] as? String,
              let status = MatchStatus(rawValue: statusRaw)
        else { return nil }

        let gym = Gym(
            id: gymId,
            name: gymName,
            address: gymAddress,
            latitude: d["gymLatitude"] as? Double ?? 25.033,
            longitude: d["gymLongitude"] as? Double ?? 121.565
        )

        let guestDicts = d["guestPlayers"] as? [[String: Any]] ?? []
        let guests = guestDicts.compactMap { dictToGuest($0) }

        // Backward compat: old docs may have "requiredLevel" instead of minLevel/maxLevel
        let legacyLevel = SkillLevel(rawValue: d["requiredLevel"] as? String ?? "")
        let minLevel = SkillLevel(rawValue: d["minLevel"] as? String ?? "") ?? legacyLevel
        let maxLevel = SkillLevel(rawValue: d["maxLevel"] as? String ?? "") ?? legacyLevel

        return Match(
            id: id,
            gym: gym,
            hostID: d["hostID"] as? String ?? "",
            hostName: d["hostName"] as? String ?? "",
            startTime: startTS.dateValue(),
            endTime: endTS.dateValue(),
            price: d["price"] as? Int ?? 0,
            playerIDs: d["playerIDs"] as? [String] ?? [],
            guestPlayers: guests,
            minPlayers: d["minPlayers"] as? Int ?? 4,
            maxPlayers: d["maxPlayers"] as? Int ?? 8,
            status: status,
            minLevel: minLevel,
            maxLevel: maxLevel,
            teamName: d["teamName"] as? String,
            courtNumber: d["courtNumber"] as? String,
            note: d["note"] as? String,
            shuttleType: d["shuttleType"] as? String,
            parkingInfo: ParkingInfo(rawValue: d["parkingInfo"] as? String ?? ""),
            airConditioning: AirConditioning(rawValue: d["airConditioning"] as? String ?? "")
        )
    }

    private func guestToDict(_ g: GuestPlayer) -> [String: Any] {
        ["id": g.id, "name": g.name, "addedByUserID": g.addedByUserID, "addedByName": g.addedByName]
    }

    private func dictToGuest(_ d: [String: Any]) -> GuestPlayer? {
        guard let id = d["id"] as? String, let name = d["name"] as? String else { return nil }
        return GuestPlayer(
            id: id, name: name,
            addedByUserID: d["addedByUserID"] as? String ?? "",
            addedByName: d["addedByName"] as? String ?? ""
        )
    }

    // ──────────────────────────────────────────────
    // MARK: - Chat Messages
    // ──────────────────────────────────────────────

    /// 發送聊天訊息（子集合）
    func sendMessage(_ msg: Message) async throws {
        let data: [String: Any] = [
            "senderID": msg.senderID,
            "senderName": msg.senderName,
            "content": msg.content,
            "timestamp": Timestamp(date: msg.timestamp),
        ]
        try await matchesRef
            .document(msg.chatRoomID)
            .collection("messages")
            .document(msg.id)
            .setData(data)

        // 更新聊天室最後訊息預覽
        try await matchesRef.document(msg.chatRoomID).setData([
            "lastMessage": msg.content,
            "lastMessageTime": Timestamp(date: msg.timestamp),
        ], merge: true)
    }

    /// 即時監聽聊天訊息
    func listenToMessages(matchID: String, onChange: @escaping ([Message]) -> Void) -> ListenerRegistration {
        return matchesRef
            .document(matchID)
            .collection("messages")
            .order(by: "timestamp", descending: false)
            .addSnapshotListener { snapshot, error in
                guard let docs = snapshot?.documents else { return }
                let msgs = docs.compactMap { doc -> Message? in
                    let d = doc.data()
                    return Message(
                        id: doc.documentID,
                        chatRoomID: matchID,
                        senderID: d["senderID"] as? String ?? "",
                        senderName: d["senderName"] as? String ?? "",
                        content: d["content"] as? String ?? "",
                        timestamp: (d["timestamp"] as? Timestamp)?.dateValue() ?? Date()
                    )
                }
                onChange(msgs)
            }
    }

    // ──────────────────────────────────────────────
    // MARK: - 評分
    // ──────────────────────────────────────────────

    /// 儲存活動後的評分（新版，含雙維度公式）
    func submitRatingV2(
        matchID: String,
        raterID: String,
        raterName: String,
        targetID: String,
        targetName: String,
        targetRole: RatingRole,
        behaviorScore: Double,
        attitudeScore: Double,
        finalScore: Double,
        isAbsent: Bool,
        hasReportedInAdvance: Bool,
        comment: String?
    ) async throws {
        let data: [String: Any] = [
            "matchID":              matchID,
            "raterID":              raterID,
            "raterName":            raterName,
            "targetID":             targetID,
            "targetName":           targetName,
            "targetRole":           targetRole.rawValue,
            "behaviorScore":        behaviorScore,
            "attitudeScore":        attitudeScore,
            "finalScore":           finalScore,
            "score":                Int(finalScore.rounded()),  // 向後兼容
            "isAbsent":             isAbsent,
            "hasReportedInAdvance": hasReportedInAdvance,
            "comment":              comment ?? "",
            "timestamp":            Timestamp(date: Date()),
        ]
        try await db.collection("ratings").addDocument(data: data)
    }

    /// 舊版（向後相容）
    func submitRating(matchID: String, raterID: String, targetID: String, score: Int, comment: String?) async throws {
        let data: [String: Any] = [
            "matchID": matchID,
            "raterID": raterID,
            "targetID": targetID,
            "score": score,
            "finalScore": Double(score),
            "comment": comment ?? "",
            "timestamp": Timestamp(date: Date()),
        ]
        try await db.collection("ratings").addDocument(data: data)
    }

    /// 讀取某用戶收到的所有評分 → 計算加權平均（優先使用 finalScore）
    func fetchAverageRating(uid: String) async throws -> (average: Double, count: Int) {
        let snapshot = try await db.collection("ratings")
            .whereField("targetID", isEqualTo: uid)
            .getDocuments()
        guard !snapshot.documents.isEmpty else { return (5.0, 0) }

        let scores: [Double] = snapshot.documents.compactMap { doc in
            let data = doc.data()
            if let fs = data["finalScore"] as? Double { return fs }
            if let s = data["score"] as? Int { return Double(s) }
            return nil
        }
        guard !scores.isEmpty else { return (5.0, 0) }
        let avg = scores.reduce(0, +) / Double(scores.count)
        return (avg, scores.count)
    }

    /// 檢查用戶是否有 0 分記錄（嚴重違規）
    func checkHasZeroRating(uid: String) async throws -> Bool {
        let snapshot = try await db.collection("ratings")
            .whereField("targetID", isEqualTo: uid)
            .whereField("finalScore", isEqualTo: 0.0)
            .getDocuments()
        return !snapshot.documents.isEmpty
    }

    /// 更新使用者信用評分（在評分提交後調用）
    /// 使用 setData(merge:) 支援 document 不存在的情況
    func updateUserCreditRating(uid: String) async throws {
        let (average, _) = try await fetchAverageRating(uid: uid)
        // merge: true → document 不存在時建立，存在時只更新 creditRating
        try await usersRef.document(uid).setData(["creditRating": average], merge: true)
    }

    // ──────────────────────────────────────────────
    // MARK: - 踢人
    // ──────────────────────────────────────────────

    /// 更新被踢用戶列表
    func kickUser(matchID: String, kickedUserIDs: [String]) async throws {
        try await matchesRef.document(matchID).updateData([
            "kickedUserIDs": kickedUserIDs
        ])
    }
}
