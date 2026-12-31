# frozen_string_literal: true

require "spec_helper"

# The Content MathML v4 encoding (the plurimath#35 re-parenting):
# Content MathML rides the openmath gem's content models — csymbol ↔
# OpenMath symbol, apply ↔ OMA, lambda/bvar ↔ the binding containers —
# so Content MathML expressions parse, evaluate and round-trip through
# the same semantic layer as the XML and binary encodings.
RSpec.describe Openmath::ContentMathML do
  def parse(markup)
    described_class.parse(markup)
  end

  def generate(object_or_xml)
    described_class.generate(object_or_xml)
  end

  def body(markup)
    markup.delete_prefix('<math xmlns="http://www.w3.org/1998/Math/MathML">')
      .delete_suffix("</math>")
  end

  it "parses the strict core: csymbol, apply, ci, cn, cs" do
    object = parse(
      '<math xmlns="http://www.w3.org/1998/Math/MathML">' \
      '<apply><csymbol cd="arith1" name="plus"/><ci>x</ci><cn>1</cn></apply>' \
      "</math>",
    )

    application = object.oma_value.first
    expect(application.oms_value.first.cd).to eq("arith1")
    expect(application.oms_value.first.name).to eq("plus")
    expect(application.omv_value.first.name).to eq("x")
    expect(application.omi_value.first.value.first).to eq("1")
  end

  it "parses cd-less csymbols typed" do
    expect do
      parse('<math xmlns="http://www.w3.org/1998/Math/MathML"><csymbol name="f"/></math>')
    end.to raise_error(Openmath::ContentMathML::Error, /cd and name/)
  end

  it "transforms the non-strict operator elements through the operator table" do
    object = parse(
      '<math xmlns="http://www.w3.org/1998/Math/MathML">' \
      "<apply><plus/><cn>1</cn><cn>2</cn></apply></math>",
    )

    application = object.oma_value.first
    expect(application.oms_value.first.cd).to eq("arith1")
    expect(application.oms_value.first.name).to eq("plus")
    expect(application.omi_value.map { |i| i.value.first }).to eq(%w[1 2])
  end

  it "transforms the container form: operator element and arguments side by side" do
    object = parse(
      '<math xmlns="http://www.w3.org/1998/Math/MathML">' \
      "<plus/><ci>x</ci><cn>2</cn></math>",
    )

    application = object.oma_value.first
    expect(application.oms_value.first.name).to eq("plus")
    expect(application.omv_value.first.name).to eq("x")
    expect(application.omi_value.first.value.first).to eq("2")
  end

  it "maps lambda and bvar to the fns1/lambda binding" do
    object = parse(
      '<math xmlns="http://www.w3.org/1998/Math/MathML">' \
      "<lambda><bvar><ci>x</ci></bvar>" \
      "<apply><plus/><ci>x</ci><cn>1</cn></apply></lambda></math>",
    )

    binder = object.ombind_value.first
    expect(binder.oms_value.first.cd).to eq("fns1")
    expect(binder.oms_value.first.name).to eq("lambda")
    expect(binder.ombvar_value.first.omv_value.first.name).to eq("x")
    expect(binder.oma_value.first.oms_value.first.name).to eq("plus")
  end

  it "parses cn rationals and e-notation through the exact constructions" do
    rational = parse('<math xmlns="http://www.w3.org/1998/Math/MathML">' \
                     '<cn type="rational">1<sep/>4</cn></math>').oma_value.first
    expect(rational.oms_value.first.name).to eq("rational")
    expect(rational.omi_value.first.value.first).to eq("1")
    expect(rational.omi_value.last.value.first).to eq("4")

    base = parse('<math xmlns="http://www.w3.org/1998/Math/MathML">' \
                 '<cn base="16">1af</cn></math>').oma_value.first
    expect(base.oms_value.first.name).to eq("based_integer")
    expect(base.omstr_value.first.value.first).to eq("1af")

    e_notation = parse('<math xmlns="http://www.w3.org/1998/Math/MathML">' \
                       '<cn type="e-notation">1<sep/>3</cn></math>').oma_value.first
    expect(e_notation.oms_value.first.name).to eq("times")
    expect(e_notation.oma_value.last.oms_value.first.name).to eq("power")
  end

  it "refuses cn types with no exact OpenMath form" do
    expect do
      parse('<math xmlns="http://www.w3.org/1998/Math/MathML">' \
            '<cn type="double">1.5</cn></math>')
    end.to raise_error(Openmath::ContentMathML::Error, /no exact OpenMath form/)
  end

  it "refuses presentation elements and other markup outside the core" do
    expect do
      parse('<math xmlns="http://www.w3.org/1998/Math/MathML"><mi>x</mi></math>')
    end.to raise_error(Openmath::ContentMathML::Error, /outside the strict semantic core/)
  end

  it "generates the strict form" do
    xml = '<OMOBJ xmlns="http://www.openmath.org/OpenMath">' \
          '<OMA><OMS cd="arith1" name="plus"/><OMV name="x"/><OMI>1</OMI></OMA>' \
          "</OMOBJ>"
    markup = generate(xml)

    expect(markup).to include('<csymbol cd="arith1" name="plus"/>')
    expect(markup).to include("<ci>x</ci>")
    expect(markup).to include("<cn>1</cn>")
    expect(markup).not_to include("OMA")
  end

  it "generates lambda and bvar" do
    xml = '<OMOBJ xmlns="http://www.openmath.org/OpenMath">' \
          "<OMBIND><OMS cd=\"fns1\" name=\"lambda\"/>" \
          "<OMBVAR><OMV name=\"x\"/></OMBVAR>" \
          '<OMA><OMS cd="arith1" name="plus"/><OMV name="x"/><OMI>1</OMI></OMA>' \
          "</OMBIND></OMOBJ>"

    expect(generate(xml)).to include("<lambda>").and include("<bvar>")
  end

  it "refuses constructs with no Content MathML form" do
    expect do
      generate('<OMOBJ xmlns="http://www.openmath.org/OpenMath"><OMB>aGk=</OMB></OMOBJ>')
    end.to raise_error(Openmath::ContentMathML::Error, /OMB has no Content MathML form/)
  end

  it "round-trips stably through parse and generation" do
    markup = '<math xmlns="http://www.w3.org/1998/Math/MathML">' \
             '<apply><csymbol cd="arith1" name="plus"/><ci>x</ci><cn>1</cn></apply>' \
             "</math>"
    once = generate(parse(markup))
    twice = generate(parse(once))

    expect(twice).to eq(once)
  end

  it "evaluates parsed Content MathML under the CD binding table" do
    object = parse('<math xmlns="http://www.w3.org/1998/Math/MathML">' \
                   '<apply><plus/><cn>1</cn><cn>2</cn></apply></math>')

    expect(Openmath.evaluate(object)).to eq(3)
  end

  describe "the MathML 4 operator table" do
    def body_of(markup)
      object = parse('<math xmlns="http://www.w3.org/1998/Math/MathML">' \
                     "#{markup}</math>")
      Openmath::Canonical.xml(object)
    end

    it "maps divide, max, min and ident to their official CD symbols" do
      expect(body_of("<apply><divide/><cn>8</cn><cn>2</cn></apply>"))
        .to include('cd="arith1" name="divide"')
      expect(body_of("<apply><max/><cn>1</cn><cn>3</cn></apply>"))
        .to include('cd="minmax1" name="max"')
      expect(body_of("<apply><min/><cn>1</cn><cn>3</cn></apply>"))
        .to include('cd="minmax1" name="min"')
      expect(body_of("<apply><ident/><ci>x</ci></apply>"))
        .to include('cd="fns1" name="identity"')
    end

    it "maps the transcendental and rounding operators" do
      expect(body_of("<apply><sin/><ci>x</ci></apply>"))
        .to include('cd="transc1" name="sin"')
      expect(body_of("<apply><ln/><ci>x</ci></apply>"))
        .to include('cd="transc1" name="ln"')
      expect(body_of("<apply><floor/><ci>x</ci></apply>"))
        .to include('cd="rounding1" name="floor"')
      expect(body_of("<apply><factorial/><ci>x</ci></apply>"))
        .to include('cd="integer1" name="factorial"')
      expect { parse('<math xmlns="http://www.w3.org/1998/Math/MathML">' \
                     "<apply><nosuchop/><ci>x</ci></apply></math>") }
        .to raise_error(Openmath::ContentMathML::Error, /nosuchop/)
    end

    it "maps the constant operator elements" do
      expect(body_of("<pi/>")).to include('cd="nums1" name="pi"')
      expect(body_of("<exponentiale/>")).to include('cd="nums1" name="e"')
      expect(body_of("<infinity/>")).to include('cd="nums1" name="infinity"')
      expect(body_of("<true/>")).to include('cd="logic1" name="true"')
      expect(body_of("<integers/>")).to include('cd="setname1" name="Z"')
      expect(body_of("<emptyset/>")).to include('cd="set1" name="emptyset"')
    end

    it "maps the set and list constructors" do
      expect(body_of("<apply><union/><ci>A</ci><ci>B</ci></apply>"))
        .to include('cd="set1" name="union"')
      expect(body_of("<set><cn>1</cn><cn>2</cn></set>"))
        .to include('cd="set1" name="set"')
      expect(body_of('<set type="multiset"><cn>1</cn></set>'))
        .to include('cd="multiset1" name="multiset"')
      expect(body_of("<list><cn>1</cn><cn>2</cn></list>"))
        .to include('cd="list1" name="list"')
      expect(body_of("<matrix><matrixrow><cn>1</cn></matrixrow></matrix>"))
        .to include('cd="linalg2" name="matrix"')
    end

    it "refuses the list order attribute with no OpenMath form" do
      expect do
        parse('<math xmlns="http://www.w3.org/1998/Math/MathML">' \
              '<list order="numeric"><cn>2</cn><cn>1</cn></list></math>')
      end.to raise_error(Openmath::ContentMathML::Error, /order attribute/)
    end

    it "maps the interval closures to the interval1 symbols" do
      {
        "" => "interval_cc",
        ' closure="closed"' => "interval_cc",
        ' closure="open"' => "interval_oo",
        ' closure="open-closed"' => "interval_oc",
        ' closure="closed-open"' => "interval_co",
      }.each do |attribute, symbol|
        markup = "<interval#{attribute}><cn>1</cn><cn>2</cn></interval>"
        expect(body_of(markup)).to include(%(cd="interval1" name="#{symbol}"))
      end
    end

    it "resolves unary root to the square root and honors a degree" do
      expect(body_of("<apply><root/><ci>x</ci></apply>"))
        .to include('cd="arith1" name="root"').and include("<OMI>2</OMI>")
      degree = "<apply><root/><degree><cn>3</cn></degree><ci>x</ci></apply>"
      expect(body_of(degree)).to include('cd="arith1" name="root"')
        .and include("<OMI>3</OMI>")
    end

    it "resolves log with and without a logbase" do
      expect(body_of("<apply><log/><ci>x</ci></apply>"))
        .to include('cd="transc1" name="log"').and include("<OMI>10</OMI>")
      expect(body_of("<apply><log/><logbase><cn>2</cn></logbase><ci>x</ci></apply>"))
        .to include("<OMI>2</OMI>")
    end

    it "resolves unary and binary minus by arity" do
      expect(body_of("<apply><minus/><ci>x</ci></apply>"))
        .to include('cd="arith1" name="unary_minus"')
      expect(body_of("<apply><minus/><ci>x</ci><cn>1</cn></apply>"))
        .to include('cd="arith1" name="minus"')
    end

    it "evaluates canonical math symbols through the binding table aliases" do
      expect(Openmath.evaluate(parse(
        '<math xmlns="http://www.w3.org/1998/Math/MathML">' \
        "<apply><divide/><cn>8</cn><cn>2</cn></apply></math>",
      ))).to eq(4)
      expect(Openmath.evaluate(parse(
        '<math xmlns="http://www.w3.org/1998/Math/MathML">' \
        "<apply><max/><cn>1</cn><cn>3</cn></apply></math>",
      ))).to eq(3)
    end

    it "refuses qualifier forms the reader does not transform" do
      expect do
        parse('<math xmlns="http://www.w3.org/1998/Math/MathML">' \
              "<apply><forall/><bvar><ci>x</ci></bvar><ci>P</ci></apply></math>")
      end.to raise_error(Openmath::ContentMathML::Error, /qualifier/)
    end
  end
end
