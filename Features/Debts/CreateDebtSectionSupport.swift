import Foundation

struct CreateDebtLenderPresentation: Equatable {
    let displayName: String
}

/// Field caps both create endpoints already enforce, mirrored client-side so a
/// finished form is never refused for a length the screen never mentioned.
/// `CreateDebtRequest.php:45-47` and `CreatePairDebtController.php:53-56` both
/// validate `title` and `period` as `max:255`; `note` is `nullable|string` with no
/// cap on either route, so it carries none here.
enum CreateDebtFieldLimits {
    static let title = 255
    static let period = 255
}

enum CreateDebtSectionSupport {
    static func lenderPresentation(for member: GroupMember) -> CreateDebtLenderPresentation {
        let displayName = member.resolvedFullName
            ?? "member".localized

        return CreateDebtLenderPresentation(displayName: displayName)
    }

    static func lenderNamesById(from members: [GroupMember]) -> [Int: String] {
        Dictionary(
            uniqueKeysWithValues: members.map { member in
                (member.userId, lenderPresentation(for: member).displayName)
            }
        )
    }

    /// Short, name-based summary of who must accept the debt. Returns the
    /// joined names for one or two lenders; nil for none or 3+ so callers can
    /// fall back to a generic plural phrase instead of clumsy count grammar.
    static func acceptanceNamesSummary(
        selectedMemberIds: Set<Int>,
        lenderNamesById: [Int: String]
    ) -> String? {
        let names = selectedMemberIds.sorted().compactMap { lenderNamesById[$0] }
        guard !names.isEmpty, names.count <= 2 else { return nil }
        return names.joined(separator: ", ")
    }

    /// The custom-split rows that still carry no usable figure, in the same order
    /// the section renders them.
    ///
    /// The parse is deliberately the one `CreateGroupDebtDraft.totalAmountForRequestMinor`
    /// uses, so "which rows are missing" can never disagree with "why the CTA is
    /// disabled": under `.custom` the Total hero is read-only, and the disabled
    /// caption used to point at it ("Enter an amount to continue") while the empty
    /// field was a participant row further down.
    static func missingCustomAmountLenderIds(
        lenderIds: [Int],
        customAmountInputs: [Int: String]
    ) -> [Int] {
        lenderIds.filter { lenderId in
            guard let raw = customAmountInputs[lenderId],
                  let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                  parsed > 0 else {
                return true
            }
            return false
        }
    }

    /// Up to two names, then "+N" — the same grammar the lender picker's own
    /// summary uses, so one list never reads two ways on one screen.
    static func namesSummary(_ names: [String]) -> String? {
        guard !names.isEmpty else { return nil }
        guard names.count > 2 else { return names.joined(separator: ", ") }
        return String(
            format: "names_plus_more".localized,
            names.prefix(2).joined(separator: ", "),
            names.count - 2
        )
    }
}
