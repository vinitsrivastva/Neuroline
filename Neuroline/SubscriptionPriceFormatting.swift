import Foundation

struct SubscriptionIntroOfferDisplay: Equatable {
    let headline: String
    let detail: String
    let shortBadge: String
}

/// Formats StoreKit/RevenueCat prices for display in the user's locale and currency.
enum SubscriptionPriceFormatting {
    /// Divides yearly price by 12, rounds up for display, and formats in the product currency.
    static func yearlyEquivalentPerMonth(
        yearlyAmount: Decimal,
        currencyCode: String,
        locale: Locale = .current
    ) -> String? {
        guard yearlyAmount > 0 else { return nil }
        let perMonth = divide(yearlyAmount, by: Decimal(12))
        let digits = fractionDigits(for: currencyCode, locale: locale)
        let roundedUp = roundUp(perMonth, fractionDigits: digits)
        return format(amount: roundedUp, currencyCode: currencyCode, locale: locale)
    }

    /// Percent saved vs paying monthly for 12 months (whole percent, rounded down).
    static func savingsPercent(
        monthlyAmount: Decimal,
        yearlyAmount: Decimal
    ) -> Int? {
        guard monthlyAmount > 0, yearlyAmount > 0 else { return nil }
        let annualIfMonthly = multiply(monthlyAmount, by: Decimal(12))
        guard annualIfMonthly > yearlyAmount else { return nil }
        let savings = divide(annualIfMonthly - yearlyAmount, by: annualIfMonthly)
        let savingsPercent = multiply(savings, by: Decimal(100))
        let rounded = roundDown(savingsPercent, fractionDigits: 0)
        let value = NSDecimalNumber(decimal: rounded).intValue
        return value >= 1 ? value : nil
    }

    static func introOffer(
        isFreeTrial: Bool,
        localizedIntroPrice: String,
        durationPhrase: String,
        regularPriceLine: String
    ) -> SubscriptionIntroOfferDisplay {
        if isFreeTrial {
            return SubscriptionIntroOfferDisplay(
                headline: "\(durationPhrase) free",
                detail: "Then \(regularPriceLine)",
                shortBadge: "Trial"
            )
        }
        return SubscriptionIntroOfferDisplay(
            headline: localizedIntroPrice,
            detail: "\(durationPhrase), then \(regularPriceLine)",
            shortBadge: "Intro"
        )
    }

    static func durationPhrase(unitCount: Int, unitName: String) -> String {
        let count = max(unitCount, 1)
        if count == 1 {
            return "1 \(unitName)"
        }
        return "\(count) \(unitName)s"
    }

    static func format(
        amount: Decimal,
        currencyCode: String,
        locale: Locale = .current
    ) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.locale = locale
        formatter.roundingMode = .halfUp
        let digits = fractionDigits(for: currencyCode, locale: locale)
        formatter.maximumFractionDigits = digits
        formatter.minimumFractionDigits = digits
        return formatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
    }

    static func roundUp(_ value: Decimal, fractionDigits: Int) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, fractionDigits, .up)
        return result
    }

    static func roundDown(_ value: Decimal, fractionDigits: Int) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, fractionDigits, .down)
        return result
    }

    private static func fractionDigits(for currencyCode: String, locale: Locale) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.locale = locale
        return formatter.maximumFractionDigits
    }

    private static func divide(_ lhs: Decimal, by rhs: Decimal) -> Decimal {
        var left = lhs
        var right = rhs
        var result = Decimal()
        NSDecimalDivide(&result, &left, &right, .plain)
        return result
    }

    private static func multiply(_ lhs: Decimal, by rhs: Decimal) -> Decimal {
        var left = lhs
        var right = rhs
        var result = Decimal()
        NSDecimalMultiply(&result, &left, &right, .plain)
        return result
    }
}
