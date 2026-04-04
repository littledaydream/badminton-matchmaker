import Foundation
import FirebaseAuth
import FirebaseFirestore

@Observable
class RatingViewModel {
    // MARK: - 被評對象資訊
    var targetRole: RatingRole = .member

    // MARK: - 評分輸入

    /// 行為分 B（1-5），歸零/豁免時由系統決定
    var behaviorScore: Double = 5.0

    /// 態度分 A（1-5）
    var attitudeScore: Double = 5.0

    // MARK: - 歸零 & 豁免機制

    /// 是否缺席（member：放鳥；host：缺席或遲到超過 10 分鐘）
    var isAbsent: Bool = false {
        didSet { if !isAbsent { hasReportedInAdvance = false } }
    }

    /// 是否在違規前預先回報（豁免條款）
    var hasReportedInAdvance: Bool = false

    var comment: String = ""
    var isSubmitting = false
    var successMessage: String?
    var errorMessage: String?

    private let firestore = FirestoreService.shared

    private var currentUserID: String {
        Auth.auth().currentUser?.uid ?? ""
    }
    private var currentUserName: String {
        Auth.auth().currentUser?.displayName ?? "球友"
    }

    // MARK: - 計算邏輯（對應規格書公式）

    /// 觸發歸零：缺席且未事先回報 → 0 分
    var isZeroOut: Bool {
        isAbsent && !hasReportedInAdvance
    }

    /// 豁免條款：缺席但有事先回報 → B 強制 1 分
    var isAmnesty: Bool {
        isAbsent && hasReportedInAdvance
    }

    /// 有效行為分（用於公式計算）
    var effectiveBehaviorScore: Double {
        if isZeroOut  { return 0 }
        if isAmnesty  { return 1 }
        return behaviorScore
    }

    /// 最終分數 S = (B × 0.75) + (A × 0.25)
    var finalScore: Double {
        if isZeroOut { return 0 }
        let b = isAmnesty ? 1.0 : behaviorScore
        return (b * 0.75) + (attitudeScore * 0.25)
    }

    /// 即時分數字串（用於 UI 預覽）
    var scorePreviewText: String {
        if isZeroOut {
            return "0 分（放鳥）"
        } else if isAmnesty {
            let b = 1.0
            let a = attitudeScore
            let s = (b * 0.75) + (a * 0.25)
            return String(format: "%.2f 分", s)
        } else {
            return String(format: "%.2f 分", finalScore)
        }
    }

    // MARK: - 提交

    func submitRating(for targetUser: AppUser, in match: Match) async {
        isSubmitting = true
        errorMessage = nil
        successMessage = nil

        do {
            // Step 1：寫入評分記錄（核心操作，失敗則中止）
            try await firestore.submitRatingV2(
                matchID: match.id,
                raterID: currentUserID,
                raterName: currentUserName,
                targetID: targetUser.id,
                targetName: targetUser.displayName,
                targetRole: targetRole,
                behaviorScore: effectiveBehaviorScore,
                attitudeScore: isZeroOut ? 0 : attitudeScore,
                finalScore: finalScore,
                isAbsent: isAbsent,
                hasReportedInAdvance: hasReportedInAdvance,
                comment: comment.isEmpty ? nil : comment
            )
            // Step 2：更新用戶平均分（非核心，失敗不影響評分結果）
            do {
                try await firestore.updateUserCreditRating(uid: targetUser.id)
            } catch {
                print("⚠️ [Rating] creditRating 更新失敗（非關鍵）：\(error.localizedDescription)")
            }
            successMessage = "評分已提交"
            resetForm()
        } catch {
            errorMessage = "評分失敗：\(error.localizedDescription)"
            print("❌ [Rating] 提交失敗：\(error)")
        }

        isSubmitting = false
    }

    private func resetForm() {
        behaviorScore = 5.0
        attitudeScore = 5.0
        isAbsent = false
        hasReportedInAdvance = false
        comment = ""
    }
}
