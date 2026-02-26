import Foundation

struct MoneyChatDetailTextConfig {
    let positiveFormatKey: String
    let negativeFormatKey: String
    let settledKey: String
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
}
