import Foundation

struct MoneyChatDetailTextConfig {
    let positiveFormatKey: String
    let negativeFormatKey: String
    let settledKey: String
}

enum MoneyChatSurfaceCopy {
    case pair
    case group

    var draftTextKey: String {
        switch self {
        case .pair:
            return "finalize_to_calculate"
        case .group:
            return "detail_finalize_calculate"
        }
    }

    /// One key set for both surfaces. "You owe 500 000 so'm" is the same fact in
    /// a 1:1 and in a group, and the two key sets that used to say it were
    /// byte-identical in en and ru — the duplication bought nothing and let the
    /// Uzbek halves drift into two different, partly ungrammatical sentences for
    /// the same number. Anything genuinely group-specific belongs in the group
    /// hero labels, not in a second copy of this sentence.
    var detailTextConfig: MoneyChatDetailTextConfig {
        MoneyChatDetailTextConfig(
            positiveFormatKey: "you_are_owed",
            negativeFormatKey: "you_owe",
            settledKey: "settled"
        )
    }

    var expenseMetaFormatKey: String {
        switch self {
        case .pair:
            return "expense_meta_format"
        case .group:
            return "meta_people_count"
        }
    }
}

enum MoneyChatDetailSupport {
    static func detailLine(
        for net: Int,
        currencyCode: String?,
        textConfig: MoneyChatDetailTextConfig
    ) -> MoneyChatDetail {
        if net > 0 {
            return MoneyChatDetail(
                text: String(
                    format: textConfig.positiveFormatKey.localized,
                    MoneyCodec.currencyString(fromMinorUnits: net, code: currencyCode ?? "UZS")
                ),
                tone: .positive
            )
        }
        if net < 0 {
            return MoneyChatDetail(
                text: String(
                    format: textConfig.negativeFormatKey.localized,
                    MoneyCodec.currencyString(fromMinorUnits: -net, code: currencyCode ?? "UZS")
                ),
                tone: .negative
            )
        }
        return MoneyChatDetail(text: textConfig.settledKey.localized, tone: .neutral)
    }

    static func draftAwareDetailLine(
        isDraft: Bool,
        draftTextKey: String,
        netAmount: Int?,
        currencyCode: String?,
        textConfig: MoneyChatDetailTextConfig
    ) -> MoneyChatDetail? {
        if isDraft {
            return MoneyChatDetail(text: draftTextKey.localized, tone: .neutral)
        }
        guard let netAmount else { return nil }
        return detailLine(for: netAmount, currencyCode: currencyCode, textConfig: textConfig)
    }

    static func contextualDetailLine(
        isDraft: Bool,
        netAmount: Int?,
        currencyCode: String?,
        copyStyle: MoneyChatSurfaceCopy
    ) -> MoneyChatDetail? {
        draftAwareDetailLine(
            isDraft: isDraft,
            draftTextKey: copyStyle.draftTextKey,
            netAmount: netAmount,
            currencyCode: currencyCode,
            textConfig: copyStyle.detailTextConfig
        )
    }
}
