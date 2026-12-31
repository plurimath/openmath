# frozen_string_literal: true

require "spec_helper"

# The pinned official CD bundle and the mapping drift report. The bundled
# CDs (data/cds) are verbatim copies of the OpenMath Society collection with
# a checksum manifest; the MathML 4 operator map is checked against them and
# the binding table's legacy spellings are pinned as documented drift.
RSpec.describe Openmath::CD::Catalog do
  def om(body)
    %(<OMOBJ xmlns="http://www.openmath.org/OpenMath">#{body}</OMOBJ>)
  end

  def app(cd, name, *args)
    om("<OMA><OMS cd=\"#{cd}\" name=\"#{name}\"/>#{args.join}</OMA>")
  end

  def omi(n) = "<OMI>#{n}</OMI>"

  it "pins every bundled file with a matching sha256" do
    expect(described_class.manifest_mismatches).to eq([])
    expect(described_class.manifest.fetch("cds").size).to eq(29)
    expect(described_class.manifest.fetch("signatures").size).to eq(28)
  end

  it "loads every bundled CD as data and resolves its symbols" do
    collection = described_class.collection
    expect(collection.size).to eq(29)
    expect(described_class.symbols("arith1")).to include("plus", "divide", "root")
    expect(described_class.symbols("transc1")).to include("sin", "ln", "exp")
    expect(described_class.include?(cd: "nums1", name: "rational")).to be(true)
    expect(described_class.include?(cd: "nums1", name: "integer")).to be(false)
    expect(described_class.include?(cd: "minmax1", name: "max")).to be(true)
    expect(described_class.symbols("nosuchcd")).to be_nil
    expect(described_class.bundled?("mathmlkeys")).to be(true)
  end

  it "validates every bundled CD against the CD schema" do
    failures = described_class.manifest.fetch("cds").filter_map do |entry|
      xml = File.read(File.join(described_class::DATA_DIR, entry.fetch("file")))
      errors = Openmath::CD::Collection.validate(xml)
      [entry.fetch("file"), errors.map(&:to_s)] unless errors.empty?
    end

    # logic1.ocd (official, verbatim) carries <FMP type="defining">; the
    # vendored omcd2.rng declares FMP/@kind. That schema/data mismatch is
    # upstream and pinned here, so a new failure is a real one.
    expect(failures).to eq([
      ["logic1.ocd", [
        "182:22: error: attribute \"type\" not allowed",
        "307:22: error: attribute \"type\" not allowed",
        "465:22: error: attribute \"type\" not allowed",
      ]],
    ])
  end

  it "maps every MathML 4 operator symbol to an official CD definition" do
    operators = Openmath::ContentMathMLOperators
    expect(operators::OPERATORS.size).to eq(128)
    symbols = operators::OPERATORS.values
      .flat_map { |entry| entry["symbols"].map { |cd, name| "#{cd}/#{name}" } }
      .uniq
    expect(described_class.drift(symbols)).to eq([])
    expect(symbols).to include("minmax1/max", "arith1/divide", "fns1/identity",
                               "transc1/sin", "setname1/Z")
  end

  it "pins the binding table's legacy spellings as known drift" do
    bindings = Openmath::Evaluation::BindingTable.default.bindings.map(&:key)
    expect(described_class.drift(bindings)).to eq([
      { "entry" => "nums1/integer", "cd" => "nums1", "name" => "integer",
        "reason" => "undefined symbol" },
      { "entry" => "arith1/divided_by", "cd" => "arith1", "name" => "divided_by",
        "reason" => "undefined symbol" },
      { "entry" => "arith1/max", "cd" => "arith1", "name" => "max",
        "reason" => "undefined symbol" },
      { "entry" => "arith1/min", "cd" => "arith1", "name" => "min",
        "reason" => "undefined symbol" },
      { "entry" => "linalg3/determinant", "cd" => "linalg3", "name" => "determinant",
        "reason" => "undefined symbol" },
      { "entry" => "linalg1/vector_product", "cd" => "linalg1", "name" => "vector_product",
        "reason" => "undefined symbol" },
    ])
  end

  it "resolves the canonical official symbols through the binding table aliases" do
    table = Openmath::Evaluation::BindingTable.default
    expect(table.lookup("arith1", "divide").operation).to eq(:divided_by)
    expect(table.lookup("minmax1", "max").operation).to eq(:max)
    expect(table.lookup("minmax1", "min").operation).to eq(:min)
    expect(table.lookup("linalg1", "determinant").operation).to eq(:determinant)
    expect(table.lookup("linalg1", "vectorproduct").operation).to eq(:vector_product)
    expect(table.lookup("arith1", "divided_by").operation).to eq(:divided_by)
  end

  it "keeps the table checksum and portable artifact unchanged by the aliases" do
    expect(described_class.drift(["pmquant/ustd"])).to eq([])
    expect(described_class.drift(["pmquant/ustd"], include_local: true))
      .to include(a_hash_including("entry" => "pmquant/ustd", "reason" => "unknown CD"))
  end

  it "reports unknown CDs and undefined symbols" do
    expect(described_class.drift(["nosuchcd/f", "arith1/nosuch", "arith1/plus"]))
      .to eq([
        { "entry" => "nosuchcd/f", "cd" => "nosuchcd", "name" => "f",
          "reason" => "unknown CD" },
        { "entry" => "arith1/nosuch", "cd" => "arith1", "name" => "nosuch",
          "reason" => "undefined symbol" },
      ])
  end

  describe "the official STS signatures" do
    let(:signatures) { described_class.signatures }

    it "loads every pinned signature document" do
      expect(signatures.size).to eq(28)
      expect(signatures.lookup("arith1", "plus")).to be_a(Openmath::V2::Omobj)
      expect(signatures.lookup("transc1", "sin")).to be_a(Openmath::V2::Omobj)
      expect(signatures.lookup("minmax1", "max")).to be_a(Openmath::V2::Omobj)
    end

    it "checks applications against the official signatures" do
      expect(Openmath.evaluate(app("arith1", "plus", omi(1), omi(2)),
                               signatures: signatures)).to eq(3)
      expect(Openmath.evaluate(app("relation1", "lt", omi(1), omi(2)),
                               signatures: signatures)).to be(true)
    end

    it "refuses a domain violation naming the signature" do
      expect do
        Openmath.evaluate(app("arith1", "plus", omi(1), '<OMV name="t"/>'),
                          variables: { t: true }, signatures: signatures)
      end.to raise_error(Openmath::Evaluation::SignatureViolationError,
                         /signature violation for arith1#plus/)
    end
  end
end
