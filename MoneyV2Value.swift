import Foundation

struct MoneyV2Value: Sendable, Equatable {
    let minorUnits: Int64
    let currencyCode: String
    let minorUnitScale: Int

    init(minorUnits: Int64, currencyCode: String, minorUnitScale: Int) {
        precondition(minorUnitScale >= 0)
        self.minorUnits = minorUnits
        self.currencyCode = currencyCode
        self.minorUnitScale = minorUnitScale
    }

    var decimalValue: Decimal {
        let divisor = Self.pow10(minorUnitScale)
        return Decimal(minorUnits) / Decimal(divisor)
    }

    init(
        decimalValue: Decimal,
        currencyCode: String,
        minorUnitScale: Int,
        roundingMode: Decimal.RoundingMode = .bankers
    ) {
        precondition(minorUnitScale >= 0)
        self.currencyCode = currencyCode
        self.minorUnitScale = minorUnitScale

        var rounded = decimalValue * Decimal(Self.pow10(minorUnitScale))
        var result = Decimal()
        NSDecimalRound(&result, &rounded, 0, roundingMode)
        self.minorUnits = NSDecimalNumber(decimal: result).int64Value
    }

    init(
        legacyDouble value: Double,
        currencyCode: String,
        minorUnitScale: Int,
        roundingMode: Decimal.RoundingMode = .bankers
    ) {
        let decimal = Decimal(string: String(value), locale: Locale(identifier: "en_US_POSIX")) ?? Decimal(value)
        self.init(
            decimalValue: decimal,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale,
            roundingMode: roundingMode
        )
    }

    private static func pow10(_ scale: Int) -> Int64 {
        (0..<scale).reduce(1) { partialResult, _ in partialResult * 10 }
    }
}
