import SwiftUI

/// The thread's empty card. It is now just `AppEmptyState` on a chat surface,
/// so the glyph, type ramp and CTA treatment match every other empty state in
/// the app instead of being a fourth hand-rolled variant.
struct MoneyChatEmptyState: View {
    let title: String
    let subtitle: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        AppEmptyState(
            systemImage: "bubble.left.and.bubble.right.fill",
            title: title,
            subtitle: subtitle,
            actionTitle: actionTitle,
            action: action
        )
        .chatCardStyle(cornerRadius: AppRadius.large)
    }
}

struct MoneyChatTransactionAction: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    /// Whether this is the way people normally record money in THIS thread (a debt
    /// in a 1:1, a shared cost in a group). Everything else is a specialist
    /// instrument and moves behind one "More ways to record…" row, so the add menu
    /// stops asking a first-time user to classify their money into five products.
    let isPrimary: Bool
    let action: () -> Void

    init(
        id: String? = nil,
        title: String,
        systemImage: String,
        isPrimary: Bool = true,
        action: @escaping () -> Void
    ) {
        self.id = id ?? title.lowercased()
        self.title = title
        self.systemImage = systemImage
        self.isPrimary = isPrimary
        self.action = action
    }
}

/// Communicates whether the surrounding money thread has zero timeline items,
/// so the bottom action bar can make CTA emphasis state-aware: in an empty
/// thread "Add" is the only action that can move the user forward, so it takes
/// the filled inverse pill while "Pay" is demoted to the quiet outline style.
private struct MoneyChatThreadIsEmptyKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var moneyChatThreadIsEmpty: Bool {
        get { self[MoneyChatThreadIsEmptyKey.self] }
        set { self[MoneyChatThreadIsEmptyKey.self] = newValue }
    }
}

struct MoneyChatTransactionActions: View {
    let actions: [MoneyChatTransactionAction]
    @Environment(\.moneyChatThreadIsEmpty) private var threadIsEmpty
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var payAction: MoneyChatTransactionAction? {
        actions.first { $0.id == "pay" }
    }

    private var addActions: [MoneyChatTransactionAction] {
        actions.filter { $0.id != "pay" }
    }

    @ViewBuilder
    var body: some View {
        if !actions.isEmpty {
            pillRow
            .padding(.top, AppSpacing.small)
            .appScreenGutter()
            .padding(.vertical, AppSpacing.small)
            // Floating chrome over the scrolling thread: Liquid Glass on iOS 26 so the
            // bubbles refract under the bar, and the opaque background + hairline the
            // bar carried before on everything older (the two share one page colour,
            // so without a defined edge the cards under it looked clipped by nothing).
            .modifier(MoneyChatComposerBarBackground(colorScheme: colorScheme))
        }
    }

    /// The Add / Pay pills. On iOS 26 they share one GlassEffectContainer so the
    /// two capsules refract as a single glass pass and morph coherently; older
    /// systems just lay them out in the row.
    @ViewBuilder
    private var pillRow: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: AppSpacing.medium) {
                pills
            }
        } else {
            pills
        }
    }

    @ViewBuilder
    private var pills: some View {
        HStack(spacing: AppSpacing.medium) {
            if !addActions.isEmpty {
                Menu {
                    // The everyday way to record money in this thread sits at the top
                    // level; the specialist instruments nest one row down so the menu
                    // presents a choice a person can make, not a product taxonomy.
                    ForEach(addActions.filter(\.isPrimary)) { item in
                        Button(action: item.action) {
                            Label(item.title, systemImage: item.systemImage)
                        }
                    }

                    let secondaryActions = addActions.filter { !$0.isPrimary }
                    if !secondaryActions.isEmpty {
                        Menu {
                            ForEach(secondaryActions) { item in
                                Button(action: item.action) {
                                    Label(item.title, systemImage: item.systemImage)
                                }
                            }
                        } label: {
                            Label("menu_more_ways".localized, systemImage: "ellipsis.circle")
                        }
                    }
                } label: {
                    actionPill(
                        title: "chat_add".localized,
                        systemImage: "plus",
                        isProminent: threadIsEmpty
                    )
                }
                .buttonStyle(.plain)
            }

            if let payAction {
                Button(action: payAction.action) {
                    actionPill(
                        title: payAction.title,
                        systemImage: "arrow.up.right",
                        isProminent: !threadIsEmpty
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func actionPill(
        title: String,
        systemImage: String,
        isProminent: Bool
    ) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // At accessibility sizes the SF Symbol alone is taller than the
                // pill ever was, and two glyph-led pills side by side leave the
                // words no room on a narrow phone. The verb is the affordance
                // here, so the glyph steps aside rather than the label.
                Text(title)
            } else {
                Label(title, systemImage: systemImage)
            }
        }
        .font(.headline.weight(.semibold))
        // A long localized label ("Qo'shish", a wordy Pay title) must shrink to
        // one line rather than wrap into a vertical character-stack.
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .foregroundStyle(isProminent ? AppColors.onPrimary : Color.primary)
        .frame(maxWidth: .infinity)
        // A FLOOR, not a fixed height — the same shape AppPrimaryButtonStyle
        // uses. At 56pt fixed, content that outgrew the box was cut by the
        // pill's clipShape below iOS 26 and spilled over the thread on 26, so
        // the app's two core verbs were the least legible thing on screen for
        // the reader who asked for bigger text.
        .padding(.vertical, AppSpacing.small)
        .frame(minHeight: 56)
        .modifier(MoneyChatActionPillBackground(isProminent: isProminent, colorScheme: colorScheme))
        // On iOS 26 `glassEffect(in:)` paints the pill but establishes no hit
        // region, so only the label's intrinsic bounds were tappable and most
        // of the 56pt target was dead. Below 26 the `.background` did that job.
        // Same shape the background uses; matches AuthViews.swift:257 and
        // MoneyChatScreenScaffold.swift:173.
        .contentShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
    }
}

/// The composer's floating-bar dress. On iOS 26 the glass lives on the Add / Pay
/// controls themselves (see MoneyChatActionPillBackground); behind them the thread
/// dissolves into the page through a short bottom fade — the same pinned-bar fade
/// used across the create/detail flows — so scrolling bubbles never show messily
/// around or beneath the floating buttons, yet there is no flat glass tray. The
/// fade extends under the home indicator so nothing bleeds through that strip.
/// Below 26 it keeps the opaque page fill and the single top hairline.
private struct MoneyChatComposerBarBackground: ViewModifier {
    let colorScheme: ColorScheme

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.background(alignment: .top) {
                AppColors.background
                    // The fill must reach under the home indicator, or scrolling
                    // bubbles bleed through the gap below the bar.
                    .ignoresSafeArea(.container, edges: .bottom)
                    .overlay(alignment: .top) {
                        // A FIXED lead-in, not a proportion: the frame here is the
                        // bar plus the bottom safe inset, so a proportional stop
                        // left the pills themselves sitting in the see-through part.
                        LinearGradient(
                            colors: [AppColors.background.opacity(0), AppColors.background],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: AppSpacing.xLarge)
                        .alignmentGuide(.top) { $0[.bottom] }
                        .allowsHitTesting(false)
                    }
            }
        } else {
            content
                .background(AppColors.background)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(AppColors.border)
                        .frame(height: AppHairline.width(for: colorScheme))
                }
        }
    }
}

/// Liquid Glass on the action controls themselves, the way iOS 26 intends: the
/// primary action wears a primary-tinted prominent glass, the secondary action a
/// clear interactive glass. Below 26 it is the original solid/outline pill pair.
private struct MoneyChatActionPillBackground: ViewModifier {
    let isProminent: Bool
    let colorScheme: ColorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous)
        if #available(iOS 26.0, *) {
            if isProminent {
                content.glassEffect(.regular.tint(AppColors.primary).interactive(), in: shape)
            } else {
                content.glassEffect(.regular.interactive(), in: shape)
            }
        } else {
            content
                .background(isProminent ? AppColors.primary : AppColors.surface)
                .overlay {
                    if !isProminent {
                        shape.stroke(AppColors.border, lineWidth: AppHairline.width(for: colorScheme))
                    }
                }
                .clipShape(shape)
        }
    }
}
