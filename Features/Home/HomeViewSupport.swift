import SwiftUI

struct ToolbarLogoFrameKey: PreferenceKey {
    static var defaultValue: CGRect? = nil

    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        if let next = nextValue() {
            value = next
        }
    }
}

struct HomeActivityMetrics {
    /// Backend-reported total open item counts. Nil means the backend did not report a
    /// count, in which case the hero drops the number rather than showing a truncated one.
    var oweMeCount: Int?
    var iOweCount: Int?
}

/// Resolves the natural drill-in destination for an obligation row (Home recent activity,
/// Receive/Pay lists): the source detail screen when one exists, otherwise the scoped chat.
enum HomeObligationDestinationSupport {
    static func scope(for item: MeBalanceItem?) -> ScopeContext? {
        guard let item, let scopeType = item.scopeType, let scopeId = item.scopeId else {
            return nil
        }

        switch scopeType {
        case .group:
            return .group(scopeId)
        case .pair:
            return .pair(scopeId)
        }
    }

    /// The group/pair name the row already displayed. Handed to the destination so a
    /// group the app has not cached yet opens on its real name instead of "Group".
    static func scopeTitle(for item: MeBalanceItem?) -> String? {
        guard let raw = item?.scopeTitle else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    @MainActor
    @ViewBuilder
    static func destination(
        sourceType: ObligationSourceType?,
        sourceId: Int?,
        scope: ScopeContext,
        scopeTitle: String? = nil
    ) -> some View {
        if let sourceType, let sourceId, sourceId > 0 {
            switch sourceType {
            case .debt:
                DebtDetailView(scope: scope, debtId: sourceId)
            case .expense:
                ExpenseDetailView(scope: scope, expenseId: sourceId)
            case .expenseBundle:
                if case let .group(groupId) = scope {
                    BundleDetailView(groupId: groupId, bundleId: sourceId)
                } else {
                    chatDestination(for: scope, title: scopeTitle)
                }
            case .borrowRequest, .consolidation:
                // No dedicated detail screen; the scoped money chat carries the history.
                chatDestination(for: scope, title: scopeTitle)
            }
        } else {
            chatDestination(for: scope, title: scopeTitle)
        }
    }

    @MainActor
    @ViewBuilder
    private static func chatDestination(for scope: ScopeContext, title: String? = nil) -> some View {
        switch scope {
        case .pair(let pairId):
            PairChatView(pairId: pairId)
        case .group(let groupId):
            // Both scopes land in the money thread the tapped row implies. The group
            // *profile* (GroupDetailView) has no transactions, no Pay action and
            // exactly one outbound link — Add Members — so routing a balance row there
            // ended the journey one screen short of the money. The group chat's own
            // toolbar carries a labelled link back to the profile, so it stays one tap
            // away. `title` is unused on this branch only because GroupDetailChatView
            // cannot yet be seeded with a name; it resolves its own from the snapshot.
            GroupDetailChatView(groupId: groupId)
        }
    }
}

/// Chevron-free row link: no trailing decoration, but a clear pressed state so the
/// tappable affordance matches behavior.
struct HomeRowLinkButtonStyle: ButtonStyle {
    // Every other ButtonStyle in the app gates its press motion on Reduce Motion;
    // this row keeps its distinct full-width highlight but now speaks the same
    // grammar — AppMotion.quick, dropped under Reduce Motion — and answers the
    // pointer on iPad without touching the phone experience.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color.primary.opacity(0.08) : Color.clear)
            .animation(reduceMotion ? nil : AppMotion.quick, value: configuration.isPressed)
            .contentShape(Rectangle())
            .hoverEffect(.highlight)
    }
}

enum HomeBalancePolarity {
    case receivable
    case payable
    case settled

    init(netMinorUnits: Int) {
        if netMinorUnits > 0 {
            self = .receivable
        } else if netMinorUnits < 0 {
            self = .payable
        } else {
            self = .settled
        }
    }

    /// A single-direction list/tile is always one polarity: Receive is money owed to
    /// you, Pay is money you owe. Used so the bento tiles can wear the same
    /// colorblind-safe money hue as the rest of the ledger.
    init(direction: BalanceType) {
        self = direction == .receive ? .receivable : .payable
    }

    var title: String {
        switch self {
        case .receivable:
            return "home_balance_receivable".localized
        case .payable:
            return "home_balance_payable".localized
        case .settled:
            return "home_balance_settled".localized
        }
    }

    var systemImage: String {
        switch self {
        case .receivable:
            return "arrow.down.left.circle.fill"
        case .payable:
            return "arrow.up.right.circle.fill"
        case .settled:
            return "checkmark.circle"
        }
    }

    var color: Color {
        switch self {
        case .receivable:
            return AppColors.moneyPositive
        case .payable:
            return AppColors.moneyNegative
        case .settled:
            return .secondary
        }
    }
}

struct HomeQuickPayRequest: Identifiable {
    let id = UUID()
    let scope: ScopeContext
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

/// Initials and tint no longer travel with the summary: AppAvatar derives the
/// initials from the display name so every avatar in the app reads the same.
struct HomeContactSummary: Identifiable {
    let pairId: Int
    let displayName: String

    var id: Int { pairId }
}

/// The counterparty chosen for a debt started from Home. A debt always has two
/// sides, so the create flow resolves the person before it opens the form.
struct HomeNewDebtTarget: Identifiable, Equatable {
    let pairId: Int
    let displayName: String

    var id: Int { pairId }
}

struct HomeRecentActivityEntry: Identifiable {
    let obligation: Obligation
    let item: MeBalanceItem?
    let payRequest: HomeQuickPayRequest?

    var id: Int { obligation.id }
}
