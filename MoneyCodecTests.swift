import Testing
@testable import Qarz_Qurs

@Suite("MoneyCodec Parsing and Formatting")
struct MoneyCodecTests {
    @Test("Parse major string to minor units")
    func testParseMajorStringToMinorUnits() throws {
        #expect(MoneyCodec.minorUnits(fromMajorString: "123.45") == 12345)
        #expect(MoneyCodec.minorUnits(fromMajorString: "0.99") == 99)
        #expect(MoneyCodec.minorUnits(fromMajorString: "0") == 0)
        #expect(MoneyCodec.minorUnits(fromMajorString: "-10.50") == -1050)
        #expect(MoneyCodec.minorUnits(fromMajorString: "1,234.56") == 123456)
        #expect(MoneyCodec.minorUnits(fromMajorString: "1.234,56") == 123456)
        #expect(MoneyCodec.minorUnits(fromMajorString: "invalid") == nil)
    }

    @Test("Format minor units to decimal string")
    func testDecimalStringFromMinorUnits() {
        #expect(MoneyCodec.decimalString(fromMinorUnits: 12345) == "123.45")
        #expect(MoneyCodec.decimalString(fromMinorUnits: -99) == "-0.99")
        #expect(MoneyCodec.decimalString(fromMinorUnits: 0) == "0.00")
    }

    @Test("Input string from minor units omits zero fraction")
    func testInputStringFromMinorUnits() {
        #expect(MoneyCodec.inputString(fromMinorUnits: 100) == "1")
        #expect(MoneyCodec.inputString(fromMinorUnits: 1050) == "10.50")
    }

    @Test("Currency string formatting")
    func testCurrencyStringFormatting() {
        let usd = MoneyCodec.currencyString(fromMinorUnits: 123456, code: "USD")
        let usdDigits = String(usd.filter(\.isNumber))
        #expect(usdDigits.hasPrefix("1234"))
        #expect(MoneyCodec.currencyString(fromMinorUnits: 0, code: "UZS").contains("0"))
        #expect(MoneyCodec.currencyString(fromMinorUnits: -500, code: "UZS").contains("-"))
    }

    @Test("Normalized currency code")
    func testNormalizedCurrencyCode() {
        #expect(MoneyCodec.normalizedCurrencyCode(" usd ") == "USD")
        #expect(MoneyCodec.normalizedCurrencyCode("") == nil)
        #expect(MoneyCodec.normalizedCurrencyCode(nil) == nil)
    }
}
