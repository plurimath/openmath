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
end
