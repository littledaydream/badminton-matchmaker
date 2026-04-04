import SwiftUI

struct RatingView: View {
    @State var ratingVM = RatingViewModel()
    let targetUser: AppUser
    let match: Match
    let targetRole: RatingRole
    let onDismiss: () -> Void

    init(targetUser: AppUser, match: Match, targetRole: RatingRole, onDismiss: @escaping () -> Void) {
        self.targetUser = targetUser
        self.match = match
        self.targetRole = targetRole
        self.onDismiss = onDismiss
        _ratingVM = State(initialValue: RatingViewModel())
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {

                    // MARK: - 被評者資訊
                    ratingTargetHeader

                    // MARK: - 缺席觸發器
                    absentToggleSection

                    // MARK: - 行為分 B（依角色動態標題）
                    behaviorScoreSection

                    // MARK: - 態度分 A
                    if !ratingVM.isZeroOut {
                        attitudeScoreSection
                    }

                    // MARK: - 留言（選填）
                    if !ratingVM.isZeroOut {
                        commentSection
                    }

                    // MARK: - 分數預覽
                    scoreSummaryCard

                    // MARK: - 訊息
                    if let err = ratingVM.errorMessage {
                        HStack {
                            Image(systemName: "exclamationmark.circle.fill")
                            Text(err).font(.caption)
                        }
                        .foregroundStyle(.red)
                        .padding(.horizontal)
                    }
                    if let ok = ratingVM.successMessage {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                            Text(ok).font(.caption)
                        }
                        .foregroundStyle(.green)
                        .padding(.horizontal)
                    }

                    // MARK: - 提交
                    submitButton
                }
                .padding()
            }
            .navigationTitle("評分 \(targetRole.label)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { onDismiss() }
                }
            }
            .onAppear {
                ratingVM.targetRole = targetRole
            }
        }
    }

    // MARK: - 被評者 Header

    private var ratingTargetHeader: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.12))
                    .frame(width: 54, height: 54)
                Text(String(targetUser.displayName.prefix(1)))
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundStyle(.green)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(targetUser.displayName)
                    .font(.headline)
                HStack(spacing: 6) {
                    Label(targetRole.label, systemImage: targetRole == .host ? "crown.fill" : "person.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    CreditScoreView(rating: targetUser.creditRating, compact: true)
                }
            }
            Spacer()
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - 缺席 Toggle

    private var absentToggleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $ratingVM.isAbsent) {
                Label(targetRole.absentLabel, systemImage: "person.slash.fill")
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            .tint(.red)

            // 豁免問題
            if ratingVM.isAbsent {
                VStack(alignment: .leading, spacing: 8) {
                    Divider()
                    Toggle(isOn: $ratingVM.hasReportedInAdvance) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("活動前已預先告知群組？")
                                .font(.subheadline)
                            Text("事先回報可獲得部分分數，否則直接判 0 分")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(.orange)

                    // 歸零警告
                    if ratingVM.isZeroOut {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                            Text("此次評分直接計為 0 分（嚴重違規）")
                                .font(.caption)
                                .fontWeight(.medium)
                        }
                        .foregroundStyle(.white)
                        .padding(10)
                        .background(Color.red)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    // 豁免說明
                    if ratingVM.isAmnesty {
                        HStack(spacing: 6) {
                            Image(systemName: "info.circle.fill")
                            Text("行為分強制降為 1 分，但仍保留態度評分")
                                .font(.caption)
                                .fontWeight(.medium)
                        }
                        .foregroundStyle(.white)
                        .padding(10)
                        .background(Color.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - 行為分 B

    private var behaviorScoreSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(targetRole.behaviorLabel)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text(targetRole.behaviorDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("× 75%")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(.systemGray5))
                    .clipShape(Capsule())
            }

            if ratingVM.isZeroOut {
                // 歸零 → 鎖定顯示 0
                lockedScoreRow(score: 0, label: "放鳥記錄", color: .red)
            } else if ratingVM.isAmnesty {
                // 豁免 → 鎖定 1 分
                lockedScoreRow(score: 1, label: "豁免最低分", color: .orange)
            } else {
                // 正常 → 可選 1-5
                starPicker(score: $ratingVM.behaviorScore)
                    .disabled(ratingVM.isAbsent)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - 態度分 A

    private var attitudeScoreSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("態度友善度")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text("球品、溝通語氣，是否配合現場安排")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("× 25%")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(.systemGray5))
                    .clipShape(Capsule())
            }
            starPicker(score: $ratingVM.attitudeScore)
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - 留言

    private var commentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("留言（選填）")
                .font(.subheadline)
                .fontWeight(.semibold)
            TextEditor(text: $ratingVM.comment)
                .frame(height: 80)
                .padding(8)
                .background(Color(.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color(.systemGray4), lineWidth: 1)
                )
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - 分數預覽卡

    private var scoreSummaryCard: some View {
        VStack(spacing: 12) {
            Text("最終分數預覽")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(ratingVM.scorePreviewText)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(scoreColor)

            if !ratingVM.isZeroOut {
                Text(String(format: "(行為 %.1f × 75%%) + (態度 %.1f × 25%%)",
                     ratingVM.effectiveBehaviorScore, ratingVM.attitudeScore))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                Text("缺席且未預先告知 → 強制 0 分")
                    .font(.caption2)
                    .foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(scoreColor.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(scoreColor.opacity(0.3), lineWidth: 1)
                )
        )
    }

    private var scoreColor: Color {
        let s = ratingVM.finalScore
        if s == 0       { return .red }
        if s >= 4.5     { return .yellow }
        if s >= 3.5     { return .green }
        if s >= 2.0     { return .orange }
        return .red
    }

    // MARK: - 提交按鈕

    private var submitButton: some View {
        Button(action: {
            Task {
                await ratingVM.submitRating(for: targetUser, in: match)
                if ratingVM.successMessage != nil {
                    try? await Task.sleep(nanoseconds: 800_000_000)
                    onDismiss()
                }
            }
        }) {
            Group {
                if ratingVM.isSubmitting {
                    ProgressView().frame(maxWidth: .infinity)
                } else {
                    Label("提交評分", systemImage: "checkmark.circle.fill")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .buttonStyle(.borderedProminent)
        .tint(ratingVM.isZeroOut ? .red : Color(hex: "#4CAF50"))
        .disabled(ratingVM.isSubmitting)
        .padding(.top, 4)
    }

    // MARK: - 星星選擇器（1-5 顆）

    @ViewBuilder
    private func starPicker(score: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                ForEach(1...5, id: \.self) { i in
                    Button(action: { score.wrappedValue = Double(i) }) {
                        Image(systemName: i <= Int(score.wrappedValue) ? "star.fill" : "star")
                            .font(.title2)
                            .foregroundStyle(i <= Int(score.wrappedValue) ? Color.yellow : Color(.systemGray4))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                Text(starLabel(Int(score.wrappedValue)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func starLabel(_ s: Int) -> String {
        switch s {
        case 5: return "非常好"
        case 4: return "良好"
        case 3: return "普通"
        case 2: return "不好"
        default: return "很差"
        }
    }

    // MARK: - 鎖定分數列

    @ViewBuilder
    private func lockedScoreRow(score: Int, label: String, color: Color) -> some View {
        HStack {
            ForEach(1...5, id: \.self) { i in
                Image(systemName: "star.fill")
                    .font(.title2)
                    .foregroundStyle(i <= score ? color : Color(.systemGray5))
            }
            Spacer()
            Text(label)
                .font(.caption)
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(color.opacity(0.15))
                .clipShape(Capsule())
        }
    }
}

#Preview {
    RatingView(
        targetUser: AppUser(
            id: "user1",
            displayName: "測試球友",
            avatarURL: nil,
            skillLevel: .intermediate8,
            creditRating: 4.2,
            joinedCount: 12,
            createdAt: Date()
        ),
        match: Match(
            id: "match1",
            gym: Gym(id: "g1", name: "台北羽球館", address: "台北市", latitude: 25.0, longitude: 121.5),
            hostID: "host1",
            hostName: "主揪",
            startTime: Date(),
            endTime: Date().addingTimeInterval(7200),
            price: 150,
            playerIDs: ["host1", "user1"],
            guestPlayers: [],
            minPlayers: 4,
            maxPlayers: 8,
            status: .completed,
            minLevel: nil,
            maxLevel: nil,
            courtNumber: nil,
            note: nil
        ),
        targetRole: .member,
        onDismiss: {}
    )
}
