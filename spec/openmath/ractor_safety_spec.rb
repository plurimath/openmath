# frozen_string_literal: true

require_relative "../spec_helper"

RSpec.describe "Ractor safety" do
  def ractor_value(ractor)
    ractor.respond_to?(:value) ? ractor.value : ractor.take
  end

  before do
    skip "Ractor is required" unless defined?(Ractor) && Ractor.respond_to?(:new)
  end

  it "parses and validates OpenMath in a worker Ractor" do
    xml = '<OMOBJ xmlns="http://www.openmath.org/OpenMath" version="2.0">' \
          '<OMA><OMS cd="arith1" name="plus"/><OMI>1</OMI><OMI>2</OMI></OMA></OMOBJ>'
    expected = Openmath.parse(xml, version: 2)
    # Warm constants that the worker does not autoload on Ruby < 3.4.
    Openmath.valid?(xml, version: 2)
    expected_xml = expected.to_xml

    actual = ractor_value(Ractor.new(xml) do |input|
      object = Openmath.parse(input, version: 2)
      [object.class.name, Openmath.valid?(input, version: 2), object.to_xml]
    end)

    expect(actual[0]).to eq(expected.class.name)
    expect(actual[1]).to be(true)
    expect(actual[2]).to eq(expected_xml)
  end

  it "validates a CD document in a worker Ractor that builds its own schema" do
    fixtures = File.expand_path("../fixtures/cds", __dir__)
    valid = File.read(File.join(fixtures, "arith1.ocd")).freeze
    invalid = "<CD><CDName>x</CDName></CD>".freeze
    # Load the class on the main Ractor (a worker must not autoload); the
    # CD schema itself stays unwrapped so the worker builds its own copy.
    Openmath::CD::Collection.name

    actual = ractor_value(Ractor.new(valid, invalid) do |good, bad|
      errors = Openmath::CD::Collection.validate(good)
      rejected = begin
        Openmath::CD::Collection.validate!(bad)
        false
      rescue Openmath::Validation::ValidationError
        true
      end
      [errors, rejected]
    end)

    expect(actual).to eq([[], true])
  end

  it "scopes Context.with and restores the previous context" do
    other = Openmath::Context.new
    scoped = Openmath::Context.with(other) { Openmath::Context.current }

    expect([scoped, Openmath::Context.current])
      .to eq([other, Openmath::Context.default])
  end

  it "keeps thread-local state to the Context's own scope" do
    Openmath::Validation.schema(2)

    expect(Thread.current.keys.grep(/openmath/)).to be_empty
  end

  it "evaluates an application in a worker Ractor" do
    xml = '<OMOBJ xmlns="http://www.openmath.org/OpenMath" version="2.0">' \
          '<OMA><OMS cd="arith1" name="plus"/><OMI>1</OMI><OMI>2</OMI></OMA></OMOBJ>'
    expected = Openmath.evaluate(Openmath.parse(xml, version: 2))

    actual = ractor_value(Ractor.new(xml) do |input|
      Openmath.evaluate(Openmath.parse(input, version: 2))
    end)

    expect(actual).to eq(expected)
  end

  it "checks STS signatures in a worker Ractor" do
    xml = '<OMOBJ xmlns="http://www.openmath.org/OpenMath" version="2.0">' \
          '<OMA><OMS cd="arith1" name="plus"/><OMI>1</OMI><OMI>2</OMI></OMA></OMOBJ>'
    sts = File.expand_path("../fixtures/sts/arith1.sts", __dir__)
    expected = Openmath.evaluate(Openmath.parse(xml, version: 2),
                                 signatures: Openmath::CD::Signatures.load(sts))

    actual = ractor_value(Ractor.new(xml, sts) do |input, path|
      Openmath.evaluate(Openmath.parse(input, version: 2),
                        signatures: Openmath::CD::Signatures.load(path))
    end)

    expect(actual).to eq(expected)
  end

  it "shares the evaluation registries as read-only content" do
    expect(Ractor.shareable?(Openmath::Evaluation::Operations::REGISTRY)).to be(true)
    expect(Ractor.shareable?(Openmath::Evaluation::SignatureChecker::SETNAME_PREDICATES))
      .to be(true)
  end
end
