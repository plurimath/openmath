#!/usr/bin/env ruby
# frozen_string_literal: true

# Reports the CD mapping health against the pinned official CDs
# (data/cds): total mapping coverage, per-CD symbol counts, and the drift
# entries the official collection does not define.
#
#   ruby scripts/check_cd_map.rb [--json]
require "bundler/setup"
$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "openmath"
require "json"

module CDMapReport
  module_function

  def operator_symbols
    Openmath::ContentMathMLOperators::OPERATORS.values
      .flat_map { |entry| entry["symbols"].map { |cd, name| "#{cd}/#{name}" } }
      .uniq
  end

  def binding_symbols
    Openmath::Evaluation::BindingTable.default.bindings.map(&:key)
  end

  def report
    catalog = Openmath::CD::Catalog
    operators = operator_symbols
    bindings = binding_symbols
    {
      "schema" => "openmath-cd-map-report/1",
      "bundled_cds" => catalog.manifest.fetch("cds").size,
      "cd_symbols" => catalog.symbol_counts,
      "mathml4_operators" => {
        "operators" => Openmath::ContentMathMLOperators::OPERATORS.size,
        "symbols" => operators.size,
        "mapped" => operators.size - catalog.drift(operators).size,
        "drift" => catalog.drift(operators),
      },
      "binding_table" => {
        "bindings" => bindings.size,
        "mapped" => bindings.size - catalog.drift(bindings).size,
        "drift" => catalog.drift(bindings),
      },
    }
  end
end

if $PROGRAM_NAME == __FILE__
  report = CDMapReport.report
  if ARGV.include?("--json")
    puts JSON.pretty_generate(report)
  else
    puts "Bundled official CDs: #{report['bundled_cds']}"
    puts "MathML 4 operator elements: #{report['mathml4_operators']['operators']} " \
         "(#{report['mathml4_operators']['symbols']} symbols, " \
         "#{report['mathml4_operators']['mapped']} defined in official CDs)"
    report["mathml4_operators"]["drift"].each do |entry|
      puts "  drift: #{entry['entry']} (#{entry['reason']})"
    end
    puts "Binding table: #{report['binding_table']['bindings']} bindings, " \
         "#{report['binding_table']['mapped']} defined in official CDs"
    report["binding_table"]["drift"].each do |entry|
      puts "  drift: #{entry['entry']} (#{entry['reason']})"
    end
  end
end
