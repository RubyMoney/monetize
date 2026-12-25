require 'spec_helper'
require 'monetize'

describe Monetize do
  def with_assume_from_symbol(value)
    previous = Monetize.assume_from_symbol
    Monetize.assume_from_symbol = value
    yield
  ensure
    Monetize.assume_from_symbol = previous
  end

  bar = <<-JSON
    {
      "priority": 1,
      "iso_code": "BAR",
      "iso_numeric": "840",
      "name": "Dollar with 4 decimal places",
      "symbol": "$",
      "subunit": "Cent",
      "subunit_to_unit": 10000,
      "symbol_first": true,
      "html_entity": "$",
      "decimal_mark": ".",
      "thousands_separator": ","
    }
  JSON

  eu4 = <<-JSON
    {
      "priority": 1,
      "iso_code": "EU4",
      "iso_numeric": "841",
      "name": "Euro with 4 decimal places",
      "symbol": "€",
      "subunit": "Cent",
      "subunit_to_unit": 10000,
      "symbol_first": true,
      "html_entity": "€",
      "decimal_mark": ",",
      "thousands_separator": "."
    }
  JSON

  describe '.parse' do
    it 'parses european-formatted inputs under 10EUR' do
      expect(Monetize.parse('EUR 5,95')).to eq Money.new(595, 'EUR')
    end

    it 'parses european-formatted inputs with multiple thousands-seperators' do
      expect(Monetize.parse('EUR 1.234.567,89')).to eq Money.new(1_234_567_89, 'EUR')
      expect(Monetize.parse('EUR 1.111.234.567,89')).to eq Money.new(1_111_234_567_89, 'EUR')
    end

    describe 'currency detection' do
      context 'opted in' do
        before :all do
          Monetize.assume_from_symbol = true
        end

        after :all do
          Monetize.assume_from_symbol = false
        end

        Monetize::Parser.currency_symbols.each_pair do |symbol, iso_code|
          context iso_code do
            let(:currency) { Money::Currency.find(iso_code) }
            let(:amount) { 5_95 }
            let(:amount_in_units) { amount.to_f / currency.subunit_to_unit }

            it "ensures correct amount calculations for test" do
              expect(amount_in_units * currency.subunit_to_unit).to eq(amount)
            end

            context "currency symbol (#{symbol})" do
              around { |example| with_assume_from_symbol(true, &example) }

              it "parses formatted inputs with #{iso_code} passed as a symbol" do
                expect(Monetize.parse("#{symbol}#{amount_in_units}")).to eq Money.new(amount, iso_code)
              end

              it "parses formatted inputs with #{iso_code} symbol is after the amount" do
                expect(Monetize.parse("#{amount_in_units}#{symbol}")).to eq Money.new(amount, iso_code)
              end

              context "prefix" do
                it "parses formatted inputs with plus sign and currency as a symbol" do
                  expect(Monetize.parse("+#{symbol}#{amount_in_units}")).to eq Money.new(amount, iso_code)
                end

                it "parses formatted inputs with minus sign and currency as a symbol" do
                  expect(Monetize.parse("-#{symbol}#{amount_in_units}")).to eq Money.new(-amount, iso_code)
                end
              end

              context "postfix" do
                it "parses formatted inputs with currency symbol and postfix minus sign" do
                  expect(Monetize.parse("#{symbol}#{amount_in_units}-")).to eq Money.new(-amount, iso_code)
                end

                it "parses formatted inputs with currency symbol and postfix plus sign" do
                  expect(Monetize.parse("#{symbol}#{amount_in_units}+")).to eq Money.new(amount, iso_code)
                end
              end

              context "amount suffixes" do
                it "parses formatted inputs with amounts given with suffixes" do
                  expect(Monetize.parse("#{symbol}1.26K")).to eq Money.new(1_260 * currency.subunit_to_unit, iso_code)
                  expect(Monetize.parse("#{symbol}126.36M")).to eq Money.new(126_360_000 * currency.subunit_to_unit, iso_code)
                  expect(Monetize.parse("#{symbol}.45B")).to eq Money.new(450_000_000 * currency.subunit_to_unit, iso_code)
                  expect(Monetize.parse("-#{symbol}2.45B")).to eq Money.new(-2_450_000_000 * currency.subunit_to_unit, iso_code)
                  expect(Monetize.parse("#{symbol}1.65T")).to eq Money.new(1_650_000_000_000 * currency.subunit_to_unit, iso_code)
                end
              end

              it "parses formatted inputs with symbol and surrounding spaces" do
                expect(Monetize.parse(" #{symbol}#{amount_in_units} ")).to eq Money.new(amount, iso_code)
              end

              it "parses formatted inputs without currency detection when overridden" do
                expect(Monetize.parse("#{symbol}5.95", nil, assume_from_symbol: false)).to eq Money.new(amount, 'USD')
              end
            end

            context "iso code (#{iso_code})" do
              around { |example| with_assume_from_symbol(false, &example) }

              it "detects the code on the left" do
                expect(Monetize.parse("#{iso_code} #{amount_in_units}")).to eq Money.new(amount, iso_code)
              end

              it "detects the code on the right" do
                expect(Monetize.parse("#{amount_in_units} #{iso_code}")).to eq Money.new(amount, iso_code)
              end

              it "detects the code without a space before the amount" do
                expect(Monetize.parse("#{iso_code}#{amount_in_units}")).to eq Money.new(amount, iso_code)
                expect(Monetize.parse("#{iso_code}1.26K")).to eq Money.new(1_260 * currency.subunit_to_unit, iso_code)
              end

              it "detects a negative amount" do
                expect(Monetize.parse("-#{amount_in_units} #{iso_code}")).to eq Money.new(-amount, iso_code)
              end

              it "works with a multiplier" do
                expect(Monetize.parse("#{iso_code} 1.26K")).to eq Money.new(1_260 * currency.subunit_to_unit, iso_code)
                expect(Monetize.parse("1.26K #{iso_code}")).to eq Money.new(1_260 * currency.subunit_to_unit, iso_code)
              end

              it "takes the code over the symbol" do
                expect(Monetize.parse("#{symbol}#{amount_in_units} #{iso_code}")).to eq Money.new(amount, iso_code)
              end
            end
          end
        end

        it 'should assume default currency if not a recognised symbol' do
          expect(Monetize.parse('L9.99')).to eq Money.new(999, 'USD')
        end

        it 'should use provided currency over symbol' do
          expect(Monetize.parse('$1.05 CAD')).to eq Money.new(105, 'CAD')
          expect(Monetize.parse('$1.05 DKK')).to eq Money.new(105, 'DKK')
        end

        it 'ignores ZAR symbols that is part of a text' do
          expect(Monetize.parse('EUR 9.99')).to eq Money.new(999, 'EUR')
          expect(Monetize.parse('9.99 EUR')).to eq Money.new(999, 'EUR')
        end

        context 'negatives' do
          it 'ignores the ambiguous kr symbol' do
            # Could mean either of DKK, EEK, ISK, NOK, SEK
            expect(Monetize.parse('kr9.99')).to eq Money.new(999, 'USD')
          end
        end

        context "registered custom symbols and unregistering" do
          after { Monetize.reset_currency_symbols! }

          it "parses registered custom currency symbol" do
            Monetize.register_currency_symbol("S/", "PEN")

            expect(Monetize.parse("S/19.90")).to eq Money.new(1990, "PEN")
          end

          it "overrides existing currency symbol when registering" do
            Monetize.register_currency_symbol("€", "USD")

            expect(Monetize.parse("€19.90")).to eq Money.new(1990, "USD")
          end

          it "registers currency symbol before currency_symbols is accessed" do
            Monetize::Parser.class_variable_set(:@@currency_symbols, nil)

            expect {
              Monetize.register_currency_symbol("S/", "PEN")
            }.not_to raise_error

            expect(Monetize.parse("S/19.90")).to eq Money.new(1990, "PEN")
          end

          it "unregisters custom currency symbol" do
            Monetize.register_currency_symbol("S/", "PEN")

            expect(Monetize.parse("S/19.90")).to eq Money.new(1990, "PEN")

            Monetize.unregister_currency_symbol("S/")

            expect(Monetize.parse("S/19.90")).to eq Money.new(1990, "USD")
          end

          it "unregisters existing currency symbol" do
            Monetize.unregister_currency_symbol("€")

            expect(Monetize.parse("€19.90")).to eq Money.new(1990, "USD")
          end

          it "unregisters non-registered currency symbol without errors" do
            expect {
              Monetize.unregister_currency_symbol("XYZ")
            }.not_to raise_error
          end

          it "resets currency symbols to original set" do
            Monetize.register_currency_symbol("S/", "PEN")
            Monetize.unregister_currency_symbol("€")

            expect(Monetize.parse("S/19.90")).to eq Money.new(1990, "PEN")
            expect(Monetize.parse("€19.90")).to eq Money.new(1990, "USD")

            Monetize.reset_currency_symbols!

            expect(Monetize.parse("€19.90")).to eq Money.new(1990, "EUR")
            expect(Monetize.parse("S/19.90")).to eq Money.new(1990, "USD")
          end

          it "strips surrounding whitespace from the symbol and normalizes the ISO code" do
            Monetize.register_currency_symbol("  S/ ", "pen")

            expect(Monetize.parse("S/19.90")).to eq Money.new(1990, "PEN")
          end

          it "accepts a symbol as the ISO code" do
            Monetize.register_currency_symbol("S/", :PEN)

            expect(Monetize.parse("S/19.90")).to eq Money.new(1990, "PEN")
          end

          it "raises when the symbol is nil or blank" do
            expect { Monetize.register_currency_symbol(nil, "PEN") }.to raise_error(Monetize::ArgumentError)
            expect { Monetize.register_currency_symbol("", "PEN") }.to raise_error(Monetize::ArgumentError)
            expect { Monetize.register_currency_symbol("   ", "PEN") }.to raise_error(Monetize::ArgumentError)
          end

          it "raises when the symbol is not valid UTF-8" do
            expect { Monetize.register_currency_symbol("€".b, "EUR") }.to raise_error(Monetize::ArgumentError)
            expect { Monetize.register_currency_symbol("\xE2\x82".dup, "EUR") }.to raise_error(Monetize::ArgumentError)
            expect { Monetize.register_currency_symbol("€".encode("UTF-16LE"), "EUR") }.to raise_error(Monetize::ArgumentError)
          end

          it "keeps parsing after a symbol that is not valid UTF-8 is rejected" do
            expect { Monetize.register_currency_symbol("€".b, "EUR") }.to raise_error(Monetize::ArgumentError)

            expect(Monetize.parse("€10")).to eq Money.new(10_00, "EUR")
          end

          it "raises when the ISO code is nil or blank" do
            expect { Monetize.register_currency_symbol("S/", nil) }.to raise_error(Monetize::ArgumentError)
            expect { Monetize.register_currency_symbol("S/", "") }.to raise_error(Monetize::ArgumentError)
            expect { Monetize.register_currency_symbol("S/", "   ") }.to raise_error(Monetize::ArgumentError)
          end

          it "raises when the ISO code is unknown" do
            expect { Monetize.register_currency_symbol("S/", "XXX") }.to raise_error(Money::Currency::UnknownCurrency)
            expect { Monetize.register_currency_symbol("S/", "XXXX") }.to raise_error(Money::Currency::UnknownCurrency)
          end

          it "leaves the registry unchanged when registration fails" do
            expect { Monetize.register_currency_symbol("S/", "XXXX") }.to raise_error(Money::Currency::UnknownCurrency)

            expect(Monetize.parse("S/19.90")).to eq Money.new(1990, "USD")
          end
        end
      end

      context 'opted out' do
        before do
          Monetize.assume_from_symbol = false
        end

        it 'ignores the Euro symbol' do
          expect(Monetize.parse('€5.95')).to eq Money.new(595, 'USD')
        end

        it 'ignores the South African Rand symbol' do
          expect(Monetize.parse('R5.95')).to eq Money.new(595, 'USD')
        end

        it 'ignores the Euro symbol with surrounding spaces' do
          expect(Monetize.parse(' €5.95 ')).to eq Money.new(595, 'USD')
        end

        it 'ignores the British Pounds Sterling symbol' do
          expect(Monetize.parse('£9.99')).to eq Money.new(999, 'USD')
        end

        it 'parses formatted inputs with currency detection when overridden' do
          expect(Monetize.parse('£9.99', nil, assume_from_symbol: true)).to eq Money.new(999, 'GBP')
        end
      end

      it 'should opt out by default' do
        expect(Monetize.assume_from_symbol).to be_falsy
      end

      context 'ISO code' do
        it 'parses currency in CURRENCY_SYMBOLS given as ISO code' do
          expect('20.00 USD'.to_money).to eq Money.new(20_00, 'USD')
          expect('20.00 EUR'.to_money).to eq Money.new(20_00, 'EUR')
          expect('20.00 GBP'.to_money).to eq Money.new(20_00, 'GBP')
        end

        it 'parses currency not in CURRENCY_SYMBOLS given as ISO code' do
          expect(Monetize::Parser.currency_symbols).to_not have_value('DKK')
          expect('20.00 DKK'.to_money).to eq Money.new(20_00, 'DKK')
        end

        it 'parses four-letter ISO codes' do
          expect('20.00 USDC'.to_money).to eq Money.new(20_000_000, 'USDC')
        end

        context 'with default currency' do
          before do
            Money.default_currency = Money::Currency.new('USD')
          end

          it 'parses currency given using default currency' do
            expect('20.00 OMG'.to_money).to eq Money.new(20_00, 'USD')
          end
        end

        context 'without default currency' do
          before do
            Money.default_currency = nil
          end

          after do
            Money.default_currency = Money::Currency.new('USD')
          end

          it 'raises an error if currency code is invalid' do
            expect { '20.00 OMG'.to_money }.to raise_error(Monetize::ParseError)
          end
        end
      end
    end

    it 'parses USD-formatted inputs under $10' do
      five_ninety_five = Money.new(595, 'USD')

      expect(Monetize.parse(5.95)).to eq five_ninety_five
      expect(Monetize.parse('5.95')).to eq five_ninety_five
      expect(Monetize.parse('$5.95')).to eq five_ninety_five
      expect(Monetize.parse("\n $5.95 \n")).to eq five_ninety_five
      expect(Monetize.parse('$ 5.95')).to eq five_ninety_five
      expect(Monetize.parse('$5.95 ea.')).to eq five_ninety_five
      expect(Monetize.parse('$5.95, each')).to eq five_ninety_five
    end

    it 'parses USD-formatted inputs with multiple thousands-seperators' do
      expect(Monetize.parse('1,234,567.89')).to eq Money.new(1_234_567_89, 'USD')
      expect(Monetize.parse('1,111,234,567.89')).to eq Money.new(1_111_234_567_89, 'USD')
    end

    it 'parses DKK-formatted inputs' do
      expect(Monetize.parse('kr.123,45', 'DKK')).to eq Money.new(123_45, 'DKK')
      expect(Monetize.parse('kr.123.45', 'DKK')).to eq Money.new(123_45, 'DKK')
      expect(Monetize.parse('kr.45k', 'DKK')).to eq Money.new(45_000_00, 'DKK')
    end

    it 'ignores the dot of a currency symbol that does not start the input' do
      expect(Monetize.parse('-kr.10', 'DKK')).to eq Money.new(-10_00, 'DKK')
      expect(Monetize.parse('NPR Rs.10')).to eq Money.new(10_00, 'NPR')
      expect(Monetize.parse('-Rs.1,500', 'NPR')).to eq Money.new(-1_500_00, 'NPR')
    end

    it "removes a currency symbol before reading a multiplier suffix" do
      expect(Monetize.parse("B/.1.5B", "PAB")).to eq Money.new(1_500_000_000_00, "PAB")
      expect(Monetize.parse("1.5BB/.", "PAB")).to eq Money.new(1_500_000_000_00, "PAB")
    end

    describe "removing the currency symbol of every currency in the table" do
      around { |example| with_assume_from_symbol(false, &example) }
      after { Monetize.reset_currency_symbols! }

      it "removes both the matched symbol and the currency symbol" do
        expect(Monetize.parse!("Rs.10 $", "NPR")).to eq Money.new(10_00, "NPR")
        expect(Monetize.parse!("-Rs.1,500 $", "NPR")).to eq Money.new(-1_500_00, "NPR")
      end

      it "removes the longest symbol first when a shorter symbol is a prefix of it" do
        expect(Monetize.parse!("Rs. 10 R", "NPR")).to eq Money.new(10_00, "NPR")
      end

      Money::Currency.table.each_value do |currency|
        iso_code = currency[:iso_code]
        symbol = currency[:symbol].to_s
        multiplier = Monetize::Parser::MULTIPLIER_SUFFIXES[symbol.upcase]

        it "removes the #{symbol.inspect} symbol before the amount of #{iso_code}" do
          expect(Monetize.parse!("#{symbol}10", iso_code)).to eq Money.from_amount(10, iso_code)
        end

        it "removes the #{symbol.inspect} symbol after the amount of #{iso_code}" do
          expect(Monetize.parse!("10#{symbol}", iso_code)).to eq Money.from_amount(10 * 10**multiplier, iso_code)
        end

        it "reads a multiplier suffix with the #{symbol.inspect} symbol of #{iso_code} before or after it" do
          expect(Monetize.parse!("#{symbol}10K", iso_code)).to eq Money.from_amount(10_000, iso_code)
          expect(Monetize.parse!("10K #{symbol}", iso_code)).to eq Money.from_amount(10_000, iso_code)
        end

        it "detects a registered symbol for #{iso_code} with and without a multiplier suffix" do
          registered = "§#{iso_code}"
          Monetize.register_currency_symbol(registered, iso_code)

          expect(Monetize.parse!("#{registered}10", nil, assume_from_symbol: true)).to eq Money.from_amount(10, iso_code)
          expect(Monetize.parse!("10#{registered}", nil, assume_from_symbol: true)).to eq Money.from_amount(10, iso_code)
          expect(Monetize.parse!("#{registered}10K", nil, assume_from_symbol: true)).to eq Money.from_amount(10_000, iso_code)
        end
      end
    end

    context "registered symbol that is also a multiplier letter" do
      before { Monetize.register_currency_symbol("K", "ZMW") }
      after { Monetize.reset_currency_symbols! }

      it "reads a K directly after a digit as a multiplier, not as the symbol" do
        expect(Monetize.parse("10K", nil, assume_from_symbol: true)).to eq Money.new(10_000_00, "USD")
        expect(Monetize.parse("10K-", nil, assume_from_symbol: true)).to eq Money.new(-10_000_00, "USD")
        expect(Monetize.parse("10K K", nil, assume_from_symbol: true)).to eq Money.new(10_000_00, "ZMW")
        expect(Monetize.parse("K10K", nil, assume_from_symbol: true)).to eq Money.new(10_000_00, "ZMW")
      end

      it "removes the symbol when no digit comes directly before it" do
        expect(Monetize.parse("K10", nil, assume_from_symbol: true)).to eq Money.new(10_00, "ZMW")
        expect(Monetize.parse("10 K", nil, assume_from_symbol: true)).to eq Money.new(10_00, "ZMW")
      end

      it "reads the multiplier when the currency argument's symbol is K" do
        expect(Monetize.parse("10K", "ZMW", assume_from_symbol: true)).to eq Money.new(10_000_00, "ZMW")
        expect(Monetize.parse("K10K", "ZMW", assume_from_symbol: true)).to eq Money.new(10_000_00, "ZMW")
      end
    end

    context "input in an encoding that is not compatible with the symbols" do
      it "keeps the given currency and skips its symbol" do
        expect(Monetize.parse("10€".b, "EUR")).to eq Money.new(10_00, "EUR")
        expect(Monetize.parse("€10K".b, "EUR")).to eq Money.new(10_000_00, "EUR")
        expect(Monetize.parse("-€1,500.50".b, "EUR")).to eq Money.new(-1_500_50, "EUR")
        expect(Monetize.parse("Rs.10 €".b, "NPR")).to eq Money.new(10_00, "NPR")
      end

      it "falls back to the default currency when none is given" do
        expect(Monetize.parse("€10".b)).to eq Money.new(10_00, "USD")
        expect(Monetize.parse("€10".b, nil, assume_from_symbol: true)).to eq Money.new(10_00, "USD")
      end

      it "parses input with ASCII symbols" do
        expect(Monetize.parse("$10".b, nil, assume_from_symbol: true)).to eq Money.new(10_00, "USD")
      end
    end

    context "registered symbol that ends in a multiplier letter" do
      before { Monetize.register_currency_symbol("B/.", "PAB") }
      after { Monetize.reset_currency_symbols! }

      it "detects the symbol before a multiplier suffix" do
        expect(Monetize.parse("B/.10", nil, assume_from_symbol: true)).to eq Money.new(10_00, "PAB")
        expect(Monetize.parse("10B/.", nil, assume_from_symbol: true)).to eq Money.new(10_00, "PAB")
      end

      it "detects the symbol with a multiplier suffix" do
        expect(Monetize.parse("B/.1.5B", nil, assume_from_symbol: true)).to eq Money.new(1_500_000_000_00, "PAB")
        expect(Monetize.parse("1.5B B/.", nil, assume_from_symbol: true)).to eq Money.new(1_500_000_000_00, "PAB")
      end
    end

    context "registered symbol that ends with a dot" do
      after { Monetize.reset_currency_symbols! }

      {
        "Rs." => "INR",
        "din." => "RSD",
        "S/." => "PEN",
        "Fr." => "CHF"
      }.each do |symbol, iso_code|
        it "detects #{symbol} for #{iso_code} and does not read its dot as a decimal mark" do
          Monetize.register_currency_symbol(symbol, iso_code)

          expect(Monetize.parse("#{symbol}10", nil, assume_from_symbol: true)).to eq Money.new(10_00, iso_code)
          expect(Monetize.parse("#{symbol} 10", nil, assume_from_symbol: true)).to eq Money.new(10_00, iso_code)
          expect(Monetize.parse("10 #{symbol}", nil, assume_from_symbol: true)).to eq Money.new(10_00, iso_code)
          expect(Monetize.parse("-#{symbol}1500", nil, assume_from_symbol: true)).to eq Money.new(-1_500_00, iso_code)
        end
      end

      it "removes the longest of S/ and S/. first" do
        Monetize.register_currency_symbol("S/", "PEN")
        Monetize.register_currency_symbol("S/.", "PEN")

        expect(Monetize.parse("S/.10", nil, assume_from_symbol: true)).to eq Money.new(10_00, "PEN")
        expect(Monetize.parse("S/10", nil, assume_from_symbol: true)).to eq Money.new(10_00, "PEN")
      end
    end

    context "ISO code that contains another currency's code" do
      it "reads EUR inside EURO as the currency code" do
        expect(Monetize.parse("10 EURO")).to eq Money.new(10_00, "EUR")
        expect(Monetize.parse("10 EURO", "EUR")).to eq Money.new(10_00, "EUR")
        expect(Monetize.parse("10 EURO", nil, assume_from_symbol: true)).to eq Money.new(10_00, "EUR")
      end
    end

    it 'returns nil if input is a price range' do
      expect(Monetize.parse('$5.95-10.95')).to be_nil
      expect(Monetize.parse('$5.95 - 10.95')).to be_nil
      expect(Monetize.parse('$5.95 - $10.95')).to be_nil
    end

    it 'does not return a price for completely invalid input' do
      expect(Monetize.parse(nil)).to eq Money.empty
      expect(Monetize.parse('hellothere')).to eq Money.empty
      expect(Monetize.parse('')).to eq Money.empty
    end

    it 'handles negative inputs' do
      five_ninety_five = Money.new(-595, 'USD')

      expect(Monetize.parse('$-5.95')).to eq five_ninety_five
      expect(Monetize.parse('-$5.95')).to eq five_ninety_five
      expect(Monetize.parse('$5.95-')).to eq five_ninety_five
    end

    it 'returns nil when unable to detect polarity' do
      expect(Monetize.parse('-$5.95-')).to be_nil
    end

    it 'returns nil when more than 2 digit separators are used' do
      expect(Monetize.parse("123.34,56'89 EUR")).to be_nil
    end

    it 'parses correctly strings with repeated digit separator' do
      expect(Monetize.parse('19.12.89', 'EUR')).to eq Money.new(191_289_00, 'EUR')
    end

    context "parses with enforce_currency_delimiters enabled" do
      before(:all) { Monetize.enforce_currency_delimiters = true }
      after(:all)  { Monetize.enforce_currency_delimiters = false }

      it "parses strings with correct currency delimiters" do
        expect(Monetize.parse("34,56 EUR")).to eq Money.new(34_56, "EUR")
        expect(Monetize.parse("34.56 USD")).to eq Money.new(34_56, "USD")
      end

      it "parses strings with incorrect currency delimiters" do
        expect(Monetize.parse("6.53 EUR")).to eq Money.new(653_00, "EUR")
        expect(Monetize.parse("6,53 USD")).to eq Money.new(653_00, "USD")
      end

      it "parses strings with exactly 3 digits after the separator" do
        expect(Monetize.parse('6,534', 'EUR')).to eq Money.new(6_53, 'EUR')
        expect(Monetize.parse('6,534', 'USD')).to eq Money.new(6_534_00, 'USD')

        expect(Monetize.parse('6.534', 'EUR')).to eq Money.new(6_534_00, 'EUR')
        expect(Monetize.parse('6.534', 'USD')).to eq Money.new(6_53, 'USD')
      end

      it "parses strings with multiple thousands separators" do
        expect(Monetize.parse("1.234.567", "EUR")).to eq Money.new(1_234_567_00, "EUR")
        expect(Monetize.parse("1,234,567", "USD")).to eq Money.new(1_234_567_00, "USD")
      end

      it "returns nil for strings with invalid thousands separators" do
        expect(Monetize.parse("12,34,56 EUR")).to be_nil
        expect(Monetize.parse("12.34.56 USD")).to be_nil
      end
    end

    context 'Money object attempting to be parsed' do
      let(:money) { Money.new(595, 'GBP') }

      it 'returns the original Money object' do
        expect(Monetize.parse(money)).to eq money
        expect(Monetize.parse(money).currency).to eq 'GBP'
        expect(Monetize.parse(money).cents).to eq 595
      end
    end

    context 'parsing an instance of Numeric class' do
      let(:integer)     { 10 }
      let(:float)       { 10.0 }
      let(:big_decimal) { BigDecimal('10') }

      [:integer, :float, :big_decimal].each do |type|
        it "returns a new Money object based on the #{type} input" do
          money = Monetize.parse(send(type), 'USD')

          expect(money).to be_instance_of(Money)
          expect(money.currency).to eq('USD')
          expect(money.cents).to eq(10_00)
        end
      end
    end

    context 'custom currencies with 4 decimal places' do
      before :each do
        Money::Currency.register(JSON.parse(bar, symbolize_names: true))
        Money::Currency.register(JSON.parse(eu4, symbolize_names: true))
      end

      after :each do
        Money::Currency.unregister(JSON.parse(bar, symbolize_names: true))
        Money::Currency.unregister(JSON.parse(eu4, symbolize_names: true))
      end

      # String#to_money(Currency) is equivalent to Monetize.parse(String, Currency)
      it 'parses strings respecting subunit to unit, decimal and thousands separator' do
        expect('$0.4'.to_money('BAR')).to eq Money.new(4000, 'BAR')
        expect('€0,4'.to_money('EU4')).to eq Money.new(4000, 'EU4')

        expect('$0.04'.to_money('BAR')).to eq Money.new(400, 'BAR')
        expect('€0,04'.to_money('EU4')).to eq Money.new(400, 'EU4')

        expect('$0.004'.to_money('BAR')).to eq Money.new(40, 'BAR')
        expect('€0,004'.to_money('EU4')).to eq Money.new(40, 'EU4')

        expect('$0.0004'.to_money('BAR')).to eq Money.new(4, 'BAR')
        expect('€0,0004'.to_money('EU4')).to eq Money.new(4, 'EU4')

        expect('$0.0024'.to_money('BAR')).to eq Money.new(24, 'BAR')
        expect('€0,0024'.to_money('EU4')).to eq Money.new(24, 'EU4')

        expect('$0.0324'.to_money('BAR')).to eq Money.new(324, 'BAR')
        expect('€0,0324'.to_money('EU4')).to eq Money.new(324, 'EU4')

        expect('$0.5324'.to_money('BAR')).to eq Money.new(5324, 'BAR')
        expect('€0,5324'.to_money('EU4')).to eq Money.new(5324, 'EU4')

        # Following currencies consider 4 decimal places
        # rubocop:disable Style/NumericLiterals
        expect('$6.5324'.to_money('BAR')).to eq Money.new(6_5324, 'BAR')
        expect('€6,5324'.to_money('EU4')).to eq Money.new(6_5324, 'EU4')

        expect('$86.5324'.to_money('BAR')).to eq Money.new(86_5324, 'BAR')
        expect('€86,5324'.to_money('EU4')).to eq Money.new(86_5324, 'EU4')

        expect('$186.5324'.to_money('BAR')).to eq Money.new(186_5324, 'BAR')
        expect('€186,5324'.to_money('EU4')).to eq Money.new(186_5324, 'EU4')

        expect('$3,331.0034'.to_money('BAR')).to eq Money.new(3_331_0034, 'BAR')
        expect('€3.331,0034'.to_money('EU4')).to eq Money.new(3_331_0034, 'EU4')

        expect('$8,883,331.0034'.to_money('BAR')).to eq Money.new(8_883_331_0034, 'BAR')
        expect('€8.883.331,0034'.to_money('EU4')).to eq Money.new(8_883_331_0034, 'EU4')
        # rubocop:enable Style/NumericLiterals
      end

      it 'parses strings deducing a decimal mark when a single delimiter is used and major is 0' do
        expect('$0,4'.to_money('BAR')).to eq Money.new(4000, 'BAR')
        expect('€0.4'.to_money('EU4')).to eq Money.new(4000, 'EU4')

        expect('$0,04'.to_money('BAR')).to eq Money.new(400, 'BAR')
        expect('€0.04'.to_money('EU4')).to eq Money.new(400, 'EU4')

        expect('$0,004'.to_money('BAR')).to eq Money.new(40, 'BAR')
        expect('€0.004'.to_money('EU4')).to eq Money.new(40, 'EU4')

        expect('$0,0004'.to_money('BAR')).to eq Money.new(4, 'BAR')
        expect('€0.0004'.to_money('EU4')).to eq Money.new(4, 'EU4')

        expect('$0,0024'.to_money('BAR')).to eq Money.new(24, 'BAR')
        expect('€0.0024'.to_money('EU4')).to eq Money.new(24, 'EU4')

        expect('$0,0324'.to_money('BAR')).to eq Money.new(324, 'BAR')
        expect('€0.0324'.to_money('EU4')).to eq Money.new(324, 'EU4')

        expect('$0,5324'.to_money('BAR')).to eq Money.new(5324, 'BAR')
        expect('€0.5324'.to_money('EU4')).to eq Money.new(5324, 'EU4')
      end
    end

    describe "expecting whole subunits" do
      before(:all) do
        Monetize.expect_whole_subunits = true
        Monetize.assume_from_symbol = true
      end

      after(:all) do
        Monetize.expect_whole_subunits = false
        Monetize.assume_from_symbol = false
      end

      it "handles euros" do
        expect(Monetize.parse('€10,000')).to eq Money.new(10_000_00, 'EUR')
        expect(Monetize.parse('€10,00')).to eq Money.new(10_00, 'EUR')
        expect(Monetize.parse('€10.00')).to eq Money.new(10_00, 'EUR')
        expect(Monetize.parse('EUR 10,000.00')).to eq Money.new(10_000_00, 'EUR')
      end

      it "handles GBP" do
        expect(Monetize.parse('£10,000')).to eq Money.new(10_000_00, 'GBP')
        expect(Monetize.parse('£10.000')).to eq Money.new(10_000_00, 'GBP')
        expect(Monetize.parse('£10,00')).to eq Money.new(10_00, 'GBP')
        expect(Monetize.parse('£10.00')).to eq Money.new(10_00, 'GBP')
      end
    end
  end

  describe '.parse!' do
    it 'does not return a price if there is a price range' do
      expect { Monetize.parse!('$5.95-10.95') }.to raise_error Monetize::ParseError
      expect { Monetize.parse!('$5.95 - 10.95') }.to raise_error Monetize::ParseError
      expect { Monetize.parse!('$5.95 - $10.95') }.to raise_error Monetize::ParseError
    end

    it 'raises ArgumentError when unable to detect polarity' do
      expect { Monetize.parse!('-$5.95-') }.to raise_error Monetize::ParseError
    end

    it 'raises ArgumentError with invalid format' do
      expect { Monetize.parse!('11..0') }.to raise_error Monetize::ParseError
    end
  end

  describe '.parse_collection' do
    it 'parses into a Money::Collection' do
      expect(Monetize.parse_collection('$7')).to be_a Monetize::Collection
    end

    it 'parses comma separated values' do
      collection = Monetize.parse_collection('$5, $7')
      expect(collection.first).to eq Monetize.parse('$5')
      expect(collection.last).to eq Monetize.parse('$7')
    end

    it 'parses slash separated values' do
      collection = Monetize.parse_collection('£4.50/€6')
      expect(collection.first).to eq Monetize.parse('£4.50')
      expect(collection.last).to eq Monetize.parse('€6')
    end

    it 'parses hyphens as ranges' do
      collection = Monetize.parse_collection('$4 - $10')
      expect(collection.first).to eq Monetize.parse('$4')
      expect(collection.last).to eq Monetize.parse('$10')
    end

    it 'raises an error if argument is invalid' do
      expect { Monetize.parse_collection(nil) }.to raise_error Monetize::ArgumentError
    end
  end

  describe '.from_string' do
    it 'converts given amount to cents' do
      expect(Monetize.from_string('1')).to eq Money.new(1_00)
      expect(Monetize.from_string('1')).to eq Money.new(1_00, 'USD')
      expect(Monetize.from_string('1', 'EUR')).to eq Money.new(1_00, 'EUR')
    end

    it 'respects :subunit_to_unit currency property' do
      expect(Monetize.from_string('1', 'USD')).to eq Money.new(1_00, 'USD')
      expect(Monetize.from_string('1', 'TND')).to eq Money.new(1_000, 'TND')
      expect(Monetize.from_string('1', 'JPY')).to eq Money.new(1, 'JPY')
    end

    it 'accepts a currency options' do
      m = Monetize.from_string('1')
      expect(m.currency).to eq Money.default_currency

      m = Monetize.from_string('1', Money::Currency.wrap('EUR'))
      expect(m.currency).to eq Money::Currency.wrap('EUR')

      m = Monetize.from_string('1', 'EUR')
      expect(m.currency).to eq Money::Currency.wrap('EUR')
    end
  end

  describe '.from_fixnum' do
    it 'converts given amount to cents' do
      expect(Monetize.from_fixnum(1)).to eq Money.new(1_00)
      expect(Monetize.from_fixnum(1)).to eq Money.new(1_00, 'USD')
      expect(Monetize.from_fixnum(1, 'EUR')).to eq Money.new(1_00, 'EUR')
    end

    it 'should respect :subunit_to_unit currency property' do
      expect(Monetize.from_fixnum(1, 'USD')).to eq Money.new(1_00, 'USD')
      expect(Monetize.from_fixnum(1, 'TND')).to eq Money.new(1_000, 'TND')
      expect(Monetize.from_fixnum(1, 'JPY')).to eq Money.new(1, 'JPY')
    end

    it 'accepts a currency options' do
      m = Monetize.from_fixnum(1)
      expect(m.currency).to eq Money.default_currency

      m = Monetize.from_fixnum(1, Money::Currency.wrap('EUR'))
      expect(m.currency).to eq Money::Currency.wrap('EUR')

      m = Monetize.from_fixnum(1, 'EUR')
      expect(m.currency).to eq Money::Currency.wrap('EUR')
    end

    it 'is aliased as from_integer' do
      expect(Monetize.from_integer(1)).to eq(Monetize.from_fixnum(1))
    end
  end

  describe '.from_float' do
    it 'converts given amount to cents' do
      expect(Monetize.from_float(1.2)).to eq Money.new(1_20)
      expect(Monetize.from_float(1.2)).to eq Money.new(1_20, 'USD')
      expect(Monetize.from_float(1.2, 'EUR')).to eq Money.new(1_20, 'EUR')
    end

    it 'respects :subunit_to_unit currency property' do
      expect(Monetize.from_float(1.2, 'USD')).to eq Money.new(1_20, 'USD')
      expect(Monetize.from_float(1.2, 'TND')).to eq Money.new(1_200, 'TND')
      expect(Monetize.from_float(1.2, 'JPY')).to eq Money.new(1, 'JPY')
    end

    it 'accepts a currency options' do
      m = Monetize.from_float(1.2)
      expect(m.currency).to eq Money.default_currency

      m = Monetize.from_float(1.2, Money::Currency.wrap('EUR'))
      expect(m.currency).to eq Money::Currency.wrap('EUR')

      m = Monetize.from_float(1.2, 'EUR')
      expect(m.currency).to eq Money::Currency.wrap('EUR')
    end
  end

  describe '.from_bigdecimal' do
    it 'converts given amount to cents' do
      expect(Monetize.from_bigdecimal(BigDecimal('1'))).to eq Money.new(1_00)
      expect(Monetize.from_bigdecimal(BigDecimal('1'))).to eq Money.new(1_00, 'USD')
      expect(Monetize.from_bigdecimal(BigDecimal('1'), 'EUR')).to eq Money.new(1_00, 'EUR')
    end

    it 'respects :subunit_to_unit currency property' do
      expect(Monetize.from_bigdecimal(BigDecimal('1'), 'USD')).to eq Money.new(1_00, 'USD')
      expect(Monetize.from_bigdecimal(BigDecimal('1'), 'TND')).to eq Money.new(1_000, 'TND')
      expect(Monetize.from_bigdecimal(BigDecimal('1'), 'JPY')).to eq Money.new(1, 'JPY')
    end

    it 'respects rounding mode when rounding amount to the nearest cent' do
      amount = BigDecimal('1.005')

      expect(Monetize.from_bigdecimal(amount, 'USD')).to eq Money.from_amount(amount, 'USD')
    end

    it 'accepts a currency options' do
      m = Monetize.from_bigdecimal(BigDecimal('1'))
      expect(m.currency).to eq Money.default_currency

      m = Monetize.from_bigdecimal(BigDecimal('1'), Money::Currency.wrap('EUR'))
      expect(m.currency).to eq Money::Currency.wrap('EUR')

      m = Monetize.from_bigdecimal(BigDecimal('1'), 'EUR')
      expect(m.currency).to eq Money::Currency.wrap('EUR')
    end

    context 'default_infinite_precision = true' do
      before do
        Money.default_infinite_precision = true
      end

      after do
        Money.default_infinite_precision = false
      end

      it 'keeps precision' do
        expect(Monetize.from_bigdecimal(BigDecimal('1'))).to eq Money.new(100)
        expect(Monetize.from_bigdecimal(BigDecimal('1.23456'))).to eq Money.new(123.456)
        expect(Monetize.from_bigdecimal(BigDecimal('-1.23456'))).to eq Money.new(-123.456)
        expect(Monetize.from_bigdecimal(BigDecimal('1.23456'))).to eq Money.new(123.456, 'USD')
        expect(Monetize.from_bigdecimal(BigDecimal('1.23456'), 'EUR')).to eq Money.new(123.456, 'EUR')

        expect('1'.to_money).to eq Money.new(100)
        expect('1.23456'.to_money).to eq Money.new(123.456)
        expect('-1.23456'.to_money).to eq Money.new(-123.456)
        expect('$1.23456'.to_money).to eq Money.new(123.456, 'USD')
        expect('1.23456 EUR'.to_money).to eq Money.new(123.456, 'EUR')
      end
    end
  end

  describe '.from_numeric' do
    it 'converts given amount to cents' do
      expect(Monetize.from_numeric(1)).to eq Money.new(1_00)
      expect(Monetize.from_numeric(1.0)).to eq Money.new(1_00)
      expect(Monetize.from_numeric(BigDecimal('1'))).to eq Money.new(1_00)
    end

    it 'raises ArgumentError with unsupported argument' do
      expect { Monetize.from_numeric('100') }.to raise_error(Monetize::ArgumentError)
    end

    it 'respects :subunit_to_unit currency property' do
      expect(Monetize.from_numeric(1, 'USD')).to eq Money.new(1_00, 'USD')
      expect(Monetize.from_numeric(1, 'TND')).to eq Money.new(1_000, 'TND')
      expect(Monetize.from_numeric(1, 'JPY')).to eq Money.new(1, 'JPY')
    end

    it 'accepts a bank option' do
      expect(Monetize.from_numeric(1)).to eq Money.new(1_00)
      expect(Monetize.from_numeric(1)).to eq Money.new(1_00, 'USD')
      expect(Monetize.from_numeric(1, 'EUR')).to eq Money.new(1_00, 'EUR')
    end

    it 'accepts a currency options' do
      m = Monetize.from_numeric(1)
      expect(m.currency).to eq Money.default_currency

      m = Monetize.from_numeric(1, Money::Currency.wrap('EUR'))
      expect(m.currency).to eq Money::Currency.wrap('EUR')

      m = Monetize.from_numeric(1, 'EUR')
      expect(m.currency).to eq Money::Currency.wrap('EUR')
    end
  end

  context 'given the same inputs to .parse and .from_*' do
    it 'gives the same results' do
      expect(4.635.to_money).to eq '4.635'.to_money
    end
  end
end
