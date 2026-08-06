import Foundation

// MARK: - Resolving who the other person is

/// Which user id a pair row is *about*, from the viewer's side.
///
/// Every block control needs this and no screen in the app held it: `GET /pairs`
/// answers `other: {id, full_name}` (wepay `app/Domain/Pairs/Actions/ListPairsAction.php:70-75`)
/// while `ShowPairAction.php:77-86` answers the fuller `users: [{id, full_name}]`,
/// so the same pair reaches two screens in two shapes. Both are optional on the
/// wire — `ListPairsAction.php:44-57` has a defensive arm that emits
/// `other: {id: 0, full_name: ""}` for a pair the actor is somehow not in — which
/// is why this returns `Int?` and every caller hides its controls rather than
/// showing a button that would POST a user id of zero.
enum BlockedPairSupport {
    static func counterpartyUserId(in pair: Pair?, currentUserId: Int?) -> Int? {
        // `other` first: it is the field the list endpoint fills and it is
        // already resolved against the actor server-side, so it needs no
        // comparison here. Id 0 is the defensive arm above, not a user.
        if let id = pair?.other?.id, id > 0 { return id }

        // `users` is the pair-detail shape and carries BOTH members, so it can
        // only be disambiguated with the viewer's own id. Without one there is
        // no honest answer — picking `first` would name the viewer half the time.
        guard let currentUserId else { return nil }
        return pair?.users?.first { $0.id != currentUserId && $0.id > 0 }?.id
    }

    /// Whether this thread must be presented as blocked.
    ///
    /// Two signals, deliberately OR-ed. `is_blocked` on the row is the server's
    /// answer and is **symmetric** — `UserBlockRegistry::relatedUserIds`
    /// (`app/Domain/Moderation/Support/UserBlockRegistry.php:35-55`) returns ids
    /// blocked in *either* direction, so a row can be blocked because the other
    /// party blocked the viewer. The local set is the viewer's own blocks and is
    /// written optimistically, which is what makes suppression land on the frame
    /// of the tap instead of one `/pairs` refetch later.
    ///
    /// `BlockedContentMasking.Registry` rather than `ModerationStore.shared`: the
    /// store is `@MainActor` and this is called from row-building code that is
    /// not. The registry is the store's own mirror — `applyBlockedIds`
    /// (`Core/ModerationStore.swift:231-239`) writes it before anything else — so
    /// reading it here is reading the store, one actor hop cheaper.
    static func isSuppressed(serverFlag: Bool, counterpartyUserId: Int?) -> Bool {
        serverFlag || BlockedContentMasking.Registry.contains(counterpartyUserId)
    }
}

// MARK: - What a block actually does

/// The four sentences a block confirmation must say, in the server's own terms.
///
/// Handoff §13.8 is explicit: "Render the confirmation dialog from `effects`."
/// The shape comes back on `POST /me/blocks`
/// (`app/Http/Controllers/Api/Moderation/StoreUserBlockController.php:38-43`),
/// which is *after* the decision the user is being asked to make — so the
/// pre-block dialog states the same four facts from the server's documented
/// defaults, and any response that disagrees overrides them on the way out.
///
/// `changesBalances` is the one that matters and it is the reason this is a
/// shared helper rather than four literals in a dialog: blocking someone you owe
/// money to does not erase the debt, and `BlockMoneyInvariantTest.php` is the
/// server-side test of exactly that. Saying it plainly is the difference between
/// a safety control a debt user will actually use and one they will not touch.
enum BlockedUserEffectsCopy {
    /// One localized sentence per effect the server asserts, in the order a
    /// person needs them: what changes, then what does not.
    ///
    /// A nil flag means "the server stopped asserting this", which is not the
    /// same as `false` — those lines are dropped rather than negated, so a
    /// server that trims its payload can never make this dialog claim the
    /// opposite of what it does.
    static func lines(for effects: UserBlockEffects?) -> [String] {
        let effects = effects ?? .documentedDefault
        var lines: [String] = []

        if effects.hidesAuthoredText == true {
            lines.append("block_effect_hides_text".localized)
        }
        if effects.hidesConversation == true {
            lines.append("block_effect_hides_conversation".localized)
        }
        if effects.preventsNewObligations == true {
            lines.append("block_effect_prevents_new_records".localized)
        }
        // Only stated when the server says balances are untouched. If it ever
        // says otherwise, the promise is off and the app must not print it.
        if effects.changesBalances == false {
            lines.append("block_effect_keeps_balances".localized)
        }

        return lines
    }

    /// The four sentences as one paragraph, for a `confirmationDialog` message —
    /// which renders a single `Text` and cannot host a list.
    static func message(for effects: UserBlockEffects?) -> String {
        lines(for: effects).joined(separator: "\n\n")
    }

    /// Whether the app may still make the money promise.
    ///
    /// Screens state "your balances do not change" in their own words as well as
    /// through `lines(for:)`, and that sentence has to stop being printed the
    /// moment the server stops asserting it. A nil payload means the server has
    /// not answered yet, which falls back to its documented `false`.
    static func keepsBalances(_ effects: UserBlockEffects?) -> Bool {
        (effects ?? .documentedDefault).changesBalances == false
    }
}

private extension UserBlockEffects {
    /// `StoreUserBlockController.php:38-43` verbatim. Used only before the first
    /// response exists; it is never used to contradict one that does.
    static var documentedDefault: UserBlockEffects {
        UserBlockEffects(
            hidesAuthoredText: true,
            hidesConversation: true,
            preventsNewObligations: true,
            changesBalances: false
        )
    }
}
