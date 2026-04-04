import SwiftUI

// MARK: - 羽球主題配色（與 MatchListView 共用）
private enum CardTheme {
    static let mint = Color(hex: "#4CAF50")
    static let coral = Color(hex: "#FF7043")
    static let softMint = Color(hex: "#E8F5E9")
    static let softCoral = Color(hex: "#FFF3E0")
    static let birdie = Color(hex: "#8BC34A")       // 羽球黃綠
}

struct MatchCard: View {
    let match: Match
    private let favoriteService = FavoriteGymService.shared

    private var statusColor: Color {
        switch match.status {
        case .open: return CardTheme.mint
        case .full: return CardTheme.coral
        default: return .gray
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            // Left accent bar
            RoundedRectangle(cornerRadius: 3)
                .fill(
                    LinearGradient(
                        colors: [statusColor, statusColor.opacity(0.5)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 4)
                .padding(.vertical, 6)

            VStack(alignment: .leading, spacing: 9) {
                // Row 1: 主揪名 / 隊名 + 剩餘名額
                HStack {
                    HStack(spacing: 5) {
                        Image(systemName: "figure.badminton")
                            .font(.caption2)
                            .foregroundStyle(CardTheme.mint)
                        Text(match.teamName ?? match.hostName)
                            .font(.caption)
                            .fontWeight(.semibold)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(CardTheme.softMint)
                    .foregroundStyle(CardTheme.mint)
                    .clipShape(Capsule())

                    Spacer()

                    SpotsIndicator(current: match.totalPlayerCount, max: match.maxPlayers)
                }

                // Row 2: 場館名稱 + 價格
                HStack(alignment: .firstTextBaseline) {
                    HStack(spacing: 5) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.caption)
                            .foregroundStyle(CardTheme.coral.opacity(0.8))

                        Text(match.gym.name)
                            .font(.headline)
                            .fontWeight(.bold)
                            .lineLimit(1)
                            .foregroundStyle(Color(hex: "#1A1A1A"))

                        if favoriteService.isFavorite(match.gym) {
                            Image(systemName: "heart.fill")
                                .font(.caption2)
                                .foregroundStyle(.red)
                        }
                    }

                    Spacer()

                    HStack(spacing: 2) {
                        Text("$")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Text("\(match.price)")
                            .font(.title3)
                            .fontWeight(.bold)
                    }
                    .foregroundStyle(CardTheme.coral)
                }

                // Row 3: 日期時間
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                        .font(.caption2)
                        .foregroundStyle(CardTheme.mint.opacity(0.7))
                    Text("\(match.formattedDate)  \(match.formattedTimeRange)")
                        .font(.subheadline)
                        .foregroundStyle(Color(hex: "#555555"))
                }

                // Row 4: 級數範圍
                if let levelText = levelRangeText(min: match.minLevel, max: match.maxLevel) {
                    HStack(spacing: 5) {
                        Image(systemName: "chart.bar.fill")
                            .font(.caption2)
                        Text(levelText)
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    .foregroundStyle(CardTheme.coral)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(CardTheme.softCoral)
                    .clipShape(Capsule())
                }

                // Row 5: 設施 icons
                let hasShuttle = (match.shuttleType ?? "").isEmpty == false
                if hasShuttle || match.parkingInfo != nil || match.airConditioning != nil {
                    AmenityIconsRow(match: match)
                }
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 14)
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: 4)
        )
        // Force light rendering so white card always has dark text
        .environment(\.colorScheme, .light)
    }
}

// MARK: - 級數範圍文字

private func levelRangeText(min: SkillLevel?, max: SkillLevel?) -> String? {
    switch (min, max) {
    case (.none, .none): return nil
    case let (.some(lo), .some(hi)) where lo == hi: return "\(lo.shortLabel)"
    case let (.some(lo), .some(hi)): return "\(lo.shortLabel) ~ \(hi.shortLabel)"
    case let (.some(lo), nil): return "\(lo.shortLabel) 以上"
    case let (nil, .some(hi)): return "\(hi.shortLabel) 以下"
    }
}

// MARK: - 設施圖示列

struct AmenityIconsRow: View {
    let match: Match

    var body: some View {
        HStack(spacing: 8) {
            if let shuttle = match.shuttleType, !shuttle.isEmpty {
                AmenityTag(icon: "🏸", text: shuttle)
            }
            if let parking = match.parkingInfo {
                AmenityTag(icon: parking.icon, text: parking.shortLabel)
            }
            if let ac = match.airConditioning {
                AmenityTag(icon: ac.icon, text: ac.displayName)
            }
            Spacer()
        }
    }
}

// MARK: - 設施小標籤

struct AmenityTag: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 3) {
            Text(icon)
                .font(.caption2)
            Text(text)
                .font(.caption2)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(hex: "#E8F5E9"))
        .foregroundStyle(Color(hex: "#2E7D32"))
        .clipShape(Capsule())
    }
}

// MARK: - Status Badge

struct StatusBadge: View {
    let status: MatchStatus

    var color: Color {
        switch status {
        case .open: return Color(hex: "#4CAF50")
        case .full: return Color(hex: "#FF7043")
        case .completed: return .gray
        case .cancelled: return .red
        case .expired: return .gray
        }
    }

    var body: some View {
        Text(status.rawValue)
            .font(.caption2)
            .fontWeight(.semibold)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }
}

// MARK: - Spots Indicator

struct SpotsIndicator: View {
    let current: Int
    let max: Int

    private var spotsLeft: Int { Swift.max(0, max - current) }
    private var isFull: Bool { current >= max }

    private var indicatorColor: Color {
        isFull ? Color(hex: "#FF7043") : (spotsLeft <= 2 ? Color(hex: "#FF7043") : Color(hex: "#4CAF50"))
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: isFull ? "person.crop.circle.badge.xmark" : "person.crop.circle.badge.checkmark")
                .font(.caption2)
            Text(isFull ? "已額滿" : "剩 \(spotsLeft) 位")
                .font(.caption2)
                .fontWeight(.semibold)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(indicatorColor.opacity(0.12))
        .foregroundStyle(indicatorColor)
        .clipShape(Capsule())
    }
}

#Preview {
    let sampleMatch = Match(
        id: "preview_001",
        gym: GymDataProvider.shared.gyms[0],
        hostID: "user_001", hostName: "龍教練の週末零打團",
        startTime: Date().addingTimeInterval(86400),
        endTime: Date().addingTimeInterval(86400 + 7200),
        price: 250, playerIDs: ["user_001"],
        guestPlayers: [], minPlayers: 4, maxPlayers: 12,
        status: .open, minLevel: .beginner3, maxLevel: .intermediate8,
        courtNumber: nil, note: nil,
        shuttleType: "鵝毛", parkingInfo: .free, airConditioning: .yes
    )
    VStack(spacing: 12) {
        MatchCard(match: sampleMatch)
    }
    .padding()
    .background(Color(hex: "#FAFFF5"))
}
