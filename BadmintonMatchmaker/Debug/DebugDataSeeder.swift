// ⚠️ DEBUG ONLY — 正式上架前請勿啟用
#if DEBUG
import Foundation
import FirebaseFirestore
import FirebaseAuth

/// 注入假資料到 Firestore，用於測試評分系統
class DebugDataSeeder {
    static let shared = DebugDataSeeder()
    private let db = Firestore.firestore()

    /// 建立一筆「已結束」的假揪團
    /// playerIDs 只包含當前用戶（避免 Security Rules 限制），測試評分介面用
    func seedCompletedMatch() async throws -> String {
        guard let currentUID = Auth.auth().currentUser?.uid,
              let currentName = Auth.auth().currentUser?.displayName else {
            throw NSError(domain: "Debug", code: 0, userInfo: [NSLocalizedDescriptionKey: "請先登入"])
        }

        // 建立已結束的揪團（只含自己，避免寫入他人 user document 被 Security Rules 擋）
        let matchID = "debug_match_\(Int(Date().timeIntervalSince1970))"
        let now = Date()
        let startTime = now.addingTimeInterval(-7200) // 2 小時前開始
        let endTime = now.addingTimeInterval(-600)    // 10 分鐘前結束

        // 用當前用戶作為 hostID + 第二個 playerID（重複，僅供 UI 測試）
        // 實際意義：確保 isJoined = true，且 ratingSection 有可評對象（hostID != currentUser）
        let matchData: [String: Any] = [
            "gymId":        "debug_gym_001",
            "gymName":      "🏸 Debug 測試球館",
            "gymAddress":   "台北市信義區測試路 1 號",
            "gymLat":       25.0330,
            "gymLng":       121.5654,
            "hostID":       "debug_host_placeholder",  // 非當前用戶 → 會顯示評分按鈕
            "hostName":     "測試主揪",
            "startTime":    Timestamp(date: startTime),
            "endTime":      Timestamp(date: endTime),
            "price":        150,
            "playerIDs":    [currentUID, "debug_host_placeholder"],
            "minPlayers":   4,
            "maxPlayers":   8,
            "status":       "已結束",
            "minLevel":     NSNull(),
            "maxLevel":     NSNull(),
            "courtNumber":  NSNull(),
            "note":         "這是測試用的假揪團，用於測試評分系統",
            "shuttleType":  "羽協球",
            "createdAt":    Timestamp(date: startTime.addingTimeInterval(-3600)),
        ]

        try await db.collection("matches").document(matchID).setData(matchData)
        print("✅ [Debug] 假揪團建立成功：\(matchID)")
        return matchID
    }

    /// 清除所有 debug 假資料
    func cleanupDebugData() async throws {
        // 清除假揪團
        let matches = try await db.collection("matches")
            .whereField("note", isEqualTo: "這是測試用的假揪團，用於測試評分系統")
            .getDocuments()
        for doc in matches.documents {
            try await doc.reference.delete()
        }
        // 清除假用戶
        try await db.collection("users").document("debug_user_alice_001").delete()
        try await db.collection("users").document("debug_user_bob_002").delete()
        print("🧹 [Debug] 假資料已清除")
    }
}
#endif
