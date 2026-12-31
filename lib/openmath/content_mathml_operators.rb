# frozen_string_literal: true

require "yaml"

module Openmath
  # The Content MathML operator table (MathML 4, the content operator
  # classes): every non-strict operator element mapped to the OpenMath
  # content-dictionary symbols the standard's Strict Content MathML
  # Transformation Algorithm names. The pinned data lives in
  # data/mathml4-operators.yml (provenance in docs/MATHML4_OPERATORS.md);
  # the first symbol of each entry is the primary transform target.
  #
  # This is the element set the reader accepts beside the strict core; the
  # writer always emits the strict form. Entries whose transform depends on
  # the form (minus, root, interval, set, list, log) are resolved by the
  # reader from the element's children and attributes.
  module ContentMathMLOperators
    SCHEMA = "openmath-mathml4-operators/1"
    DATA_PATH = File.expand_path("../../data/mathml4-operators.yml", __dir__).freeze

    module_function

    def load_operators
      document = YAML.safe_load_file(DATA_PATH, aliases: false)
      unless document["schema"] == SCHEMA
        raise "openmath: #{DATA_PATH}: schema is not #{SCHEMA}"
      end

      operators = document.fetch("operators").to_h do |name, entry|
        symbols = entry.fetch("symbols").map do |qualified|
          cd, symbol_name = qualified.split("/", 2)
          [cd.freeze, symbol_name.freeze].freeze
        end
        [name.freeze, {
          "class" => entry.fetch("class").to_s.freeze,
          "symbols" => symbols.freeze,
        }.freeze].freeze
      end
      Context.share(operators)
    end

    # element name => { "class" => MathML 4 operator class,
    #                   "symbols" => [[cd, name], ...] in preference order }
    OPERATORS = load_operators

    # element name => primary [cd, name] (the symbol the non-strict
    # element transforms to when the form carries no arity/attribute
    # distinction).
    TABLE = Context.share(OPERATORS.transform_values { |entry| entry["symbols"].first })

    # element name => every [cd, name] the standard names for it.
    SYMBOLS = Context.share(OPERATORS.transform_values { |entry| entry["symbols"] })

    # element name => MathML 4 operator class.
    CLASSES = Context.share(OPERATORS.transform_values { |entry| entry["class"] })

    module_function

    # Whether +name+ is a Content MathML operator element in the table.
    def operator?(name)
      OPERATORS.key?(name)
    end

    # All [cd, name] candidate symbols the standard names for +name+.
    def symbols(name)
      SYMBOLS.fetch(name)
    end

    # The primary symbol for +name+. The forms the standard resolves by
    # arity pick their target from the argument count: arith1/minus is
    # binary and arith1/unary_minus unary (the table lists the unary form
    # first).
    def primary(name, arity: nil)
      return %w[arith1 unary_minus] if name == "minus" && arity == 1
      return %w[arith1 minus] if name == "minus"

      TABLE.fetch(name)
    end
  end
end
