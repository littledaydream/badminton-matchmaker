import SwiftUI

// MARK: - 信用評分視覺元件

struct CreditScoreView: View {
    let rating: Double
    var compact: Bool = false
    var hasZeroRecord: Bool = false  // 是否有 0 分紀錄（最嚴重）

    // MARK: - 分級

    enum CreditTier {
        case perfect    // 5.0
        case good       // 4.0 - 4.9
        case fair       // 3.0 - 3.9
        case warning    // 2.0 - 2.9
        case danger     // < 2.0
        case zero       // 有 0 分紀錄

        var color: Color {
            switch self {
            case .perfect:  return Color(red: 1.0, green: 0.75, blue: 0.0) // 金色
            case .good:     return .green
            case .fair:     return Color(red: 0.3, green: 0.7, blue: 0.9)  // 藍色
            case .warning:  return .orange
            case .danger:   return .red
            case .zero:     return .red
            }
        }

        var badge: String? {
            switch self {
            case .perfect:  return "🥇"
            case .good:     return nil
            case .fair:     return nil
            case .warning:  return "⚠️"
            case .danger:   return "⚠️"
            case .zero:     return "🔴"
            }
        }

        var label: String {
            switch self {
            case .perfect:  return "金牌球友"
            case .good:     return "信用良好"
            case .fair:     return "信用普通"
            case .warning:  return "信用不佳"
            case .danger:   return "信用危險"
            case .zero:     return "嚴重違規"
            }
        }
    }

    var tier: CreditTier {
        if hasZeroRecord { return .zero }
        switch rating {
        case 5.0...5.0:    return .perfect
        case 4.0..<5.0:    return .good
        case 3.0..<4.0:    return .fair
        case 2.0..<3.0:    return .warning
        default:           return .danger
        }
    }

    // MARK: - Body

    var body: some View {
        if compact {
            compactView
        } else {
            fullView
        }
    }

    // MARK: - Compact（用於列表、卡片）

    private var compactView: some View {
        HStack(spacing: 3) {
            if let badge = tier.badge {
                Text(badge)
                    .font(.caption2)
            } else {
                Image(systemName: "star.fill")
                    .font(.caption2)
                    .foregroundStyle(tier.color)
            }
            Text(String(format: "%.1f", rating))
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(tier.color)
        }
    }

    // MARK: - Full（用於個人頁面）

    private var fullView: some View {
        VStack(spacing: 10) {
            // 圓形進度
            ZStack {
                Circle()
                    .stroke(Color(.systemGray5), lineWidth: 7)
                    .frame(width: 90, height: 90)

                Circle()
                    .trim(from: 0, to: min(rating / 5.0, 1.0))
                    .stroke(
                        tier.color,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .frame(width: 90, height: 90)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.6), value: rating)

                VStack(spacing: 1) {
                    if let badge = tier.badge {
                        Text(badge)
                            .font(.title3)
                    } else {
                        Text(String(format: "%.1f", rating))
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(tier.color)
                        Text("/ 5.0")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // 標籤
            Text(tier.label)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(tier.color)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(tier.color.opacity(0.12))
                .clipShape(Capsule())

            // 零分警告條
            if hasZeroRecord {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text("有嚴重違規紀錄")
                }
                .font(.caption2)
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.red)
                .clipShape(Capsule())
            }
        }
    }
}

// MARK: - 預覽

#Preview {
    VStack(spacing: 24) {
        HStack(spacing: 24) {
            CreditScoreView(rating: 5.0)
            CreditScoreView(rating: 4.2)
            CreditScoreView(rating: 3.5)
        }
        HStack(spacing: 24) {
            CreditScoreView(rating: 1.8)
            CreditScoreView(rating: 2.5, hasZeroRecord: true)
        }

        Divider()

        // Compact 模式
        VStack(spacing: 10) {
            CreditScoreView(rating: 5.0, compact: true)
            CreditScoreView(rating: 4.2, compact: true)
            CreditScoreView(rating: 1.8, compact: true, hasZeroRecord: true)
        }
    }
    .padding()
}
