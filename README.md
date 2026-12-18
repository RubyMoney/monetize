# Monetize

[![Gem Version](https://badge.fury.io/rb/monetize.svg)](https://rubygems.org/gems/monetize)
[![Ruby](https://github.com/RubyMoney/monetize/actions/workflows/ruby.yml/badge.svg)](https://github.com/RubyMoney/monetize/actions/workflows/ruby.yml)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](https://opensource.org/license/MIT)

A library for converting various objects into `Money` objects.

## Installation

Run:

    bundle add monetize

Or install it yourself as:

    $ gem install monetize

## Usage

When the input has no currency, `Money.default_currency` is used, so set it first:

```ruby
Money.default_currency = "USD"

Monetize.parse("USD 100")    == Money.new(100_00, "USD")
Monetize.parse("EUR 100")    == Money.new(100_00, "EUR")
Monetize.parse("GBP 100")    == Money.new(100_00, "GBP")
Monetize.parse("100")        == Money.new(100_00, "USD")
Monetize.parse("7.21K")      == Money.new(7_210_00, "USD")
Monetize.parse("1m")         == Money.new(1_000_000_00, "USD")
Monetize.parse("3.1415927M") == Money.new(3_141_592_70, "USD")
Monetize.parse(".42B")       == Money.new(420_000_000_00, "USD")
Monetize.parse("5T")         == Money.new(5_000_000_000_000_00, "USD")

"100".to_money == Money.new(100_00, "USD")
```

Optionally, enable the ability to assume the currency from a passed symbol. Otherwise, currency symbols will be ignored, and `Money.default_currency` (USD in these examples) used:

```ruby
Monetize.parse("£100") == Money.new(100_00, "USD")

Monetize.assume_from_symbol = true

Monetize.parse("£100") == Money.new(100_00, "GBP")
"€100".to_money == Money.new(100_00, "EUR")
```

Custom currency symbols can also be registered. To use them during parsing, set `Monetize.assume_from_symbol = true`:

```ruby
Monetize.parse("S/19.90") == Money.new(19_90, "USD")

Monetize.assume_from_symbol = true
Monetize.register_currency_symbol("S/", "PEN")

Monetize.parse("S/19.90") == Money.new(19_90, "PEN")
```

Parsing can be improved where the input is not expected to contain fractional subunits.
To do this, set `Monetize.expect_whole_subunits = true`

```ruby
Monetize.parse('EUR 10,000') == Money.new(100_00, "EUR")

Monetize.expect_whole_subunits = true
Monetize.parse('EUR 10,000') == Money.new(10_000_00, "EUR")
```

Why does this work?  If we expect fractional subunits then the parser will treat a single
delimiter as a decimal marker if it matches the currency's decimal marker.  But often
this is not the case - a European site will show $10.000 because that's the local format.
As a human, if this was a stock ticker we might expect fractional cents.  If it's a retail price we know it's actually an incorrect thousands separator.


Monetize can also parse a list of values, returning an array-like object ([Monetize::Collection](lib/monetize/collection.rb)):

```ruby
Monetize.parse_collection("€80/$100") == [Money.new(80_00, "EUR"), Money.new(100_00, "USD")]
Monetize.parse_collection("€80, $100") == [Money.new(80_00, "EUR"), Money.new(100_00, "USD")]

# The #range? method detects the presence of a hyphen
Monetize.parse_collection("€80-$100").range? == true
```

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for details.
