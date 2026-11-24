import SwiftUI

extension BudgetHealth {
    var label: String {
        switch self {
        case .onTrack: "on track"
        case .spendingFast: "spending fast"
        case .over: "over budget"
        }
    }
}

extension MonthKey {
    private static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "en_US")
        return c
    }()
    var name: String { Self.calendar.standaloneMonthSymbols[month - 1] }
    var shortName: String { Self.calendar.shortStandaloneMonthSymbols[month - 1] }
}

/// The translucent pill used on banners ("● $445 left in budgets · on track").
struct GlassPill: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.footnote.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(.white.opacity(0.2), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
    }
}

/// A round translucent button on banners.
struct BannerButton: View {
    let systemImage: String?
    var text: String?
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage { Image(systemName: systemImage) } else { Text(text ?? "") }
            }
            .font(.footnote.weight(.semibold))
            .frame(width: 32, height: 32)
            .foregroundStyle(.white)
            .background(.white.opacity(0.22), in: Circle())
        }
        .accessibilityLabel(label)
    }
}

/// Lays out content over a health banner at the top of a scrolling screen (V-5).
struct BannerScreen<Header: View, Content: View>: View {
    let health: BudgetHealth
    var bannerHeight: CGFloat = 300
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header.foregroundStyle(.white)
                content
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
            .background(alignment: .top) {
                GradientBanner(health: health)
                    .frame(height: bannerHeight + 400)
                    .padding(.horizontal, -Theme.gutter)
                    .offset(y: -400)
            }
        }
        .background(Theme.background)
    }
}
