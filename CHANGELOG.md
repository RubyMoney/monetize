# Changelog

## Unreleased
- Add `Monetize.register_currency_symbol`, `Monetize.unregister_currency_symbol`, and `Monetize.reset_currency_symbols!` to customize currency symbols detected with `assume_from_symbol`. `register_currency_symbol` strips symbols, raises `Monetize::ArgumentError` for blank or non-string inputs, and raises `Money::Currency::UnknownCurrency` for unknown ISO codes.
- **Breaking change**: Freeze `Monetize::Parser::CURRENCY_SYMBOLS` (mutating it raises `FrozenError`; use `register_currency_symbol` / `unregister_currency_symbol` instead).
- **Breaking change**: Remove `Monetize::Parser::CURRENCY_SYMBOL_REGEX` (replaced by `Monetize::Parser.currency_symbol_regex`).
- Fix parsing when a currency symbol containing uppercase letters precedes an ISO code. `Monetize.parse('HK$5.95 HKD')` now returns 5.95 HKD instead of the default currency when `assume_from_symbol` is off.
- Fix parsing of currency symbols that end in a multiplier letter (K, M, B, or T). `Monetize.parse('10B/.', 'PAB')` returned 10,000,000,000.00 PAB instead of 10.00 PAB.
- Fix parsing of four-letter ISO codes. `Monetize.parse('20.00 USDC')` returned 20.00 USD instead of 20.00 USDC.
- Fix parsing when a currency symbol containing a dot does not start the input. `Monetize.parse('-Rs.1,500', 'NPR')` returned -1.50 NPR instead of -1,500.00 NPR.
- Fix removing currency symbols when a matched symbol is also present. `Monetize.parse('Rs.10 $', 'NPR')` returned 0.10 NPR instead of 10.00 NPR. The currency symbol is now removed too, and a symbol that is only a multiplier letter (such as ZMW's `K`) is kept, so `Monetize.parse('10K', 'ZMW')` returns 10,000.00 ZMW. When such a symbol is registered and `assume_from_symbol` is on, it is not matched directly after a digit (`10K` reads as a multiplier in the fallback currency, while `K10` and `10 K` detect `ZMW`).
- Stop matching two-letter uppercase sequences as ISO codes, since `Money::Currency.find` does not recognize any two-letter ISO codes. Only three- and four-letter codes are matched, so a two-letter word before a code no longer hides it, e.g. `Monetize.parse('EU 20.00 EUR')` returns 20.00 EUR instead of the default currency.

## 2.0.1
- Fix parsing of ISO codes not in `Monetize::Parser::CURRENCY_SYMBOLS`. `Monetize.parse('20.00 DKK')` returned 20.00 in the default currency instead of 20.00 DKK.

## 2.0.0
- **Breaking change**: Remove deprecated `Monetize.extract_cents`.
- **Breaking change**: Update Money gem dependency to ~> 7.0. See the [Money 7.0 upgrading guide](https://github.com/RubyMoney/money/blob/main/UPGRADING-7.0.md)
- **Breaking change**: Drop support for Ruby < 3.1
- Fix parsing multiple delimeters in the amount, after BigDecimal updates
- Fix unused variable `possible_major` Ruby warning.

## 1.13.0
- **Breaking change**: check ISO currency code validity when parsing strings with `to_money`
- Adds `expect_whole_subunits` option when fractional subunits are expected
- Add MYR, IDR, SGD, HKD, TWD, and PHP symbol to currency conversion

## 1.12.0
- Update `to_money` to match money-rails to_hash.

## 1.11.0
- When parsing a string assume a single separator to be a decimal mark when number starts with 0

## 1.10.0
- When using the `assume_from_symbol` option, the currency in the input string will be used over the assumed currency based on symbol. For example, `$1.05 CAD` will use `CAD` instead of `USD`.

## 1.9.4
- Fix symbol parsing that are surrounded by other characters

## 1.9.3
- Fix input parsing when currency symbol after the amount

## 1.9.2
- Respect Money.rounding_mode when parsing strings
- Deprecate Monetize.extract_cents

## 1.9.1
- Ruby 2.6 support

## 1.9.0
- Relax Money gem dependency to ~> 6.12
- Refactor `Monetize::Parser`
- Ruby 2.5 support

## 1.8.0
- Money version updated to 6.11.2
- Fix rounding problem in `.from_bigdecimal`

## 1.7.0
- Add South Korean Won currency
- Money version updated to 6.9
- Coveralls version update to 0.8.20
- Add South Korean Won currency
- Improve conversion to Money from Hash

## 1.6.0
- Ruby 2.4.0 support
- Money version updated to 6.8

## 1.5.0
- Fix issue where parsing a Money object resulted in a Money object with its currency set to `Money.default_currency`,
  rather than the currency that it was sent in as.
- Add extra currencies:
  - Azerbaijani manat
  - Chinese yuan
  - Czech koruna
  - Hungarian forint
  - Indian rupee
  - Russian ruble
  - Turkish Lira
  - Ukrainian Hryvnia
  - Swiss Frank
  - Polish Zloty
  - Kazakhstani Tenge
- Fix issue with losing precision on BigDecimal input
- Add Swedish krona
- Exclude ambiguous kr symbol from parsing
- Fix JPY parsing
- Subclass all errors to Monetize::Error
- Fix ruby 1.9.3 compatibility
- Suppress errors when using parse. Use `parse!` instead
- Strip currency symbol prefix when parsing input

## 1.4.0
- Fixed support for <code>Money.infinite_precision = true</code> in .to_money
- Add Rubocop config to project
- Reformat code to adapt to Rubocop guidelines
- Add config setting to always enforce currency delimiters
- Add rake console task
- Required Forwardable on Collection to resolve NameError [\#44](https://github.com/RubyMoney/monetize/issues/44)
- Add capability to parse currency amounts given with suffixes (K, M, B, and T)

## 1.3.1
- Updated Money version dependency to 6.6

## 1.3.0
- Add Lira Sign (₤) as a symbol for GBP

## 1.2.0
- Add support for parsing Yen symbol
- Add `Monetize.parse_collection` and `Monetize::Collection` class for parsing multiple values
- Add parsing of C$ for Canadian Dollar
- Add NilClass extension
- Add Hash extension

## 1.1.0
- Add :assume_from_symbol option to #parse
- Enable #parse to detect currency with signed amounts
- Updated Money version dependency to 6.5.0

## 1.0.0
- Updated Money version dependency to 6.4.0

## 0.4.1
- Updated Money version dependency to 6.2.1

## 0.4.0
- Added correct parsing of Brazilian Real $R symbol
- Add testing task for  Brazilian Real parsing
- Updated Money version dependency to 6.2.0
