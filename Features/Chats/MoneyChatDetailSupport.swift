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

    var detailTextConfig: MoneyChatDetailTextConfig {
        switch self {
        case .pair:
            return MoneyChatDetailTextConfig(
                positiveFormatKey: "you_are_owed",
                negativeFormatKey: "you_owe",
                settledKey: "settled"
            )
        case .group:
            return MoneyChatDetailTextConfig(
                positiveFormatKey: "detail_you_owed",
                negativeFormatKey: "detail_you_owe",
                settledKey: "label_settled"
            )
        }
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
