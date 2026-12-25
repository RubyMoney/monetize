module Monetize
  class Parser
    MULTIPLIER_SUFFIXES = { 'K' => 3, 'M' => 6, 'B' => 9, 'T' => 12 }
    MULTIPLIER_SUFFIXES.default = 0
    MULTIPLIER_REGEXP = /^(.*?\d)(#{Regexp.union(MULTIPLIER_SUFFIXES.keys).source})\b([^\d]*)$/i

    DEFAULT_DECIMAL_MARK = '.'.freeze
    DEFAULT_MINOR = "00".freeze

    CURRENCY_SYMBOLS = {
      '$'  => 'USD',
      '€'  => 'EUR',
      '£'  => 'GBP',
      '₤'  => 'GBP',
      'R$' => 'BRL',
      'RM' => 'MYR',
      'Rp' => 'IDR',
      'R'  => 'ZAR',
      '¥'  => 'JPY',
      'C$' => 'CAD',
      '₼'  => 'AZN',
      '元' => 'CNY',
      'Kč' => 'CZK',
      'Ft' => 'HUF',
      '₹'  => 'INR',
      '₽'  => 'RUB',
      '₺'  => 'TRY',
      '₴'  => 'UAH',
      'Fr' => 'CHF',
      'zł' => 'PLN',
      '₸'  => 'KZT',
      "₩"  => 'KRW',
      'S$' => 'SGD',
      'HK$'=> 'HKD',
      'NT$'=> 'TWD',
      '₱'  => 'PHP'
    }.freeze

    private_constant :DEFAULT_MINOR

    class << self
      def currency_symbols
        @@currency_symbols ||= CURRENCY_SYMBOLS.dup
      end

      def register_currency_symbol(symbol, iso_code)
        symbol = normalize_currency_symbol(symbol)
        iso_code = normalize_iso_code(iso_code)

        currency_symbols[symbol] = iso_code

        reset_currency_symbol_regex
      end

      def unregister_currency_symbol(symbol)
        currency_symbols.delete(symbol.to_s.strip)
        reset_currency_symbol_regex
      end

      def reset_currency_symbols!
        @@currency_symbols = nil
        reset_currency_symbol_regex
      end

      def currency_symbol_regex
        @@currency_symbol_regex ||= begin
          sorted = currency_symbols.keys.sort_by { |key| -key.size }
          alternatives = sorted.map do |symbol|
            next Regexp.escape(symbol) unless MULTIPLIER_SUFFIXES.key?(symbol.upcase)

            "(?<!\\d)#{Regexp.escape(symbol)}"
          end

          /(?<![A-Za-z])(#{alternatives.join("|")})(?![A-Za-z])/
        end
      end

      def reset_currency_symbol_regex
        @@currency_symbol_regex = nil
      end

      private

      def normalize_currency_symbol(symbol)
        fail Monetize::ArgumentError, "Currency symbol must be a String" unless symbol.is_a?(String)

        unless symbol.encoding == Encoding::UTF_8 && symbol.valid_encoding?
          fail Monetize::ArgumentError, "Currency symbol must be valid UTF-8"
        end

        symbol = symbol.strip
        fail Monetize::ArgumentError, "Currency symbol cannot be blank" if symbol.empty?

        symbol
      end

      def normalize_iso_code(iso_code)
        fail Monetize::ArgumentError, "ISO code must be a String or Symbol" unless iso_code.is_a?(String) || iso_code.is_a?(Symbol)

        iso_code = iso_code.to_s.strip.upcase
        fail Monetize::ArgumentError, "ISO code cannot be blank" if iso_code.empty?
        fail Money::Currency::UnknownCurrency, "Unknown ISO code: #{iso_code}" unless Money::Currency.find(iso_code)

        iso_code
      end
    end

    def initialize(input, fallback_currency = Money.default_currency, options = {})
      @input = input.to_s.strip
      @fallback_currency = fallback_currency
      @options = options
    end

    def parse
      input = remove_currency_symbol
      multiplier_exp, input = extract_multiplier(input)

      num = input.gsub(/[^\d.,'-]+/, "")
      negative, num = extract_sign(num)

      amount = to_big_decimal(normalize_number(num))
      amount = apply_multiplier(multiplier_exp, amount)
      amount = apply_sign(negative, amount)

      [amount, currency]
    end

    private

    def normalize_number(num)
      clean_num = num.sub(/[\.|,]$/, "")

      extract_major_minor(clean_num).join(DEFAULT_DECIMAL_MARK)
    end

    def to_big_decimal(value)
      BigDecimal(value)
    rescue ::ArgumentError => err
      fail ParseError, err.message
    end

    attr_reader :input, :fallback_currency, :options

    def currency
      @currency ||= Money::Currency.wrap(parse_currency)
    end

    def parse_currency
      computed_currency = compute_currency_from_iso_code
      computed_currency ||= compute_currency_from_symbol if assume_from_symbol?
      computed_currency ||= fallback_currency || Money.default_currency

      raise Money::Currency::UnknownCurrency unless computed_currency

      computed_currency
    end

    def compute_currency_from_iso_code
      Money::Currency.find(input[/[A-Z]{4}/]) ||
        Money::Currency.find(input[/[A-Z]{3}/])
    end

    def compute_currency_from_symbol
      self.class.currency_symbols[matched_symbol] if matched_symbol
    end

    def matched_symbol
      unless defined?(@matched_symbol)
        @matched_symbol = begin
          input[self.class.currency_symbol_regex, 1]
        rescue Encoding::CompatibilityError
          nil
        end
      end

      @matched_symbol
    end

    def assume_from_symbol?
      options.fetch(:assume_from_symbol) { Monetize.assume_from_symbol }
    end

    def expect_whole_subunits?
      options.fetch(:expect_whole_subunits) { Monetize.expect_whole_subunits }
    end

    def apply_multiplier(multiplier_exp, amount)
      amount * 10**multiplier_exp
    end

    def apply_sign(negative, amount)
      negative ? amount * -1 : amount
    end

    # Removes the currency symbols from the input before the amount is parsed.
    #
    # Two symbols can be present: the one matched in the input (which may belong
    # to another currency, e.g. "$" in "Rs.10 $") and the one of the target
    # currency. Both are removed, longest first, so that "Rs." is not left behind
    # with its dot read as a decimal mark (e.g. "-Rs.10" or "Rs.10 $").
    #
    # Blank symbols (e.g. XBA) and symbols that are a single multiplier letter
    # (e.g. ZMW's "K") are not removed, so that "10K" still gets its multiplier.
    #
    # A symbol whose encoding is not compatible with the input (e.g. "€" in a
    # binary string) is skipped.
    def remove_currency_symbol
      symbols = [matched_symbol, currency.symbol].uniq

      symbols.reject! do |symbol|
        symbol.nil? || symbol.strip.empty? || multiplier_symbol?(symbol)
      end

      return input if symbols.empty?
      return input.gsub(symbols.first, "") if symbols.one?

      longest, shortest = symbols.sort_by { |symbol| -symbol.size }

      input.gsub(longest, "").gsub(shortest, "")
    rescue Encoding::CompatibilityError
      input
    end

    def multiplier_symbol?(symbol)
      MULTIPLIER_SUFFIXES.key?(symbol.upcase)
    end

    def remove_separator(num, separator)
      num.gsub(separator, "")
    end

    def extract_major_minor(num)
      used_delimiters = num.scan(/[^\d]/).uniq

      case used_delimiters.length
      when 0
        [num, DEFAULT_MINOR]
      when 1
        extract_major_minor_with_single_delimiter(num, used_delimiters.first)
      when 2
        thousands_separator, decimal_mark = used_delimiters
        num = remove_separator(num, thousands_separator)

        split_major_minor(num, decimal_mark)
      else
        fail ParseError, 'Invalid amount'
      end
    end

    def minor_has_correct_decimal_places_for_currency?(minor)
      minor.length == currency.decimal_places
    end

    def extract_major_minor_with_single_delimiter(num, delimiter)
      if expect_whole_subunits?
        possible_major, possible_minor = split_major_minor(num, delimiter)

        if minor_has_correct_decimal_places_for_currency?(possible_minor)
          return [possible_major, possible_minor]
        end
      elsif delimiter == currency.decimal_mark
        return split_major_minor(num, delimiter)
      elsif Monetize.enforce_currency_delimiters && delimiter == currency.thousands_separator
        return [remove_separator(num, delimiter), DEFAULT_MINOR]
      end

      extract_major_minor_with_tentative_delimiter(num, delimiter)
    end

    def extract_major_minor_with_tentative_delimiter(num, delimiter)
      if num.scan(delimiter).length > 1
        # Multiple matches; treat as thousands separator
        return [remove_separator(num, delimiter), DEFAULT_MINOR]
      end

      possible_major, possible_minor = split_major_minor(num, delimiter)

      # Doesn't look like thousands separator
      is_decimal_mark = possible_minor.length != 3 ||
                        possible_major.length > 3 ||
                        possible_major.to_i == 0 ||
                        (!expect_whole_subunits? && delimiter == ".")

      return [possible_major, possible_minor] if is_decimal_mark

      ["#{possible_major}#{possible_minor}", DEFAULT_MINOR]
    end

    def extract_multiplier(value)
      if (matches = MULTIPLIER_REGEXP.match(value))
        multiplier_suffix = matches[2].upcase

        return [MULTIPLIER_SUFFIXES[multiplier_suffix], "#{$1}#{$3}"]
      end

      [0, value]
    end

    def extract_sign(input)
      result = (input =~ /^-+(.*)$/ || input =~ /^(.*)-+$/) ? [true, $1] : [false, input]
      fail ParseError, 'Invalid amount (hyphen)' if result[1].include?('-')
      result
    end

    def split_major_minor(num, delimiter)
      splits = num.split(delimiter)
      fail ParseError, 'Invalid amount (multiple delimiters)' if splits.length > 2

      splits[1] ||= DEFAULT_MINOR

      splits
    end
  end
end
