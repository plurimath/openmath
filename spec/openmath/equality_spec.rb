# frozen_string_literal: true

require "spec_helper"

# Structural equality and alpha-equivalence: structural equality keeps bound
# variable names significant; alpha-equivalence renames them capture-avoiding
# (de Bruijn binder positions), so lambda(x).x equals lambda(y).y while free
# variables keep their spelling.
RSpec.describe Openmath::Equality do
  def om(body, version: 2)
    Openmath.parse(
      %(<OMOBJ xmlns="http://www.openmath.org/OpenMath">#{body}</OMOBJ>),
      version: version,
    )
  end

  def bind(body, bvars, head: "lambda", cd: "fns1")
    vars = bvars.map { |name| %(<OMV name="#{name}"/>) }.join
    %(<OMBIND><OMS cd="#{cd}" name="#{head}"/><OMBVAR>#{vars}</OMBVAR>#{body}</OMBIND>)
  end

  def binder(bvars, body, **options)
    om(bind(body, bvars, **options))
  end

  def plus_one(variable)
    %(<OMA><OMS cd="arith1" name="plus"/><OMV name="#{variable}"/><OMI>1</OMI></OMA>)
  end

  describe ".structural_equal?" do
    it "is true for syntactic variants of one object" do
      left = om('<OMA><OMS cd="arith1" name="plus"/><OMI>1</OMI><OMI>2</OMI></OMA>')
      right = Openmath.parse(
        '<om:OMOBJ xmlns:om="http://www.openmath.org/OpenMath">' \
        "<om:OMA><om:OMS om:name=\"plus\" om:cd=\"arith1\"/>" \
        "<om:OMI> 1 </om:OMI><om:OMI>2</om:OMI></om:OMA></om:OMOBJ>",
      )
      expect(described_class.structural_equal?(left, right)).to be(true)
    end

    it "treats bound variable names as significant" do
      x = binder(["x"], plus_one("x"))
      y = binder(["y"], plus_one("y"))
      expect(described_class.structural_equal?(x, y)).to be(false)
    end

    it "compares v2 and v3 models structurally" do
      body = '<OMA><OMS cd="arith1" name="plus"/><OMI>1</OMI><OMI>2</OMI></OMA>'
      expect(described_class.structural_equal?(om(body, version: 2),
                                               om(body, version: 3))).to be(true)
    end
  end

  describe ".alpha_equal?" do
    it "renames a bound variable consistently" do
      expect(described_class.alpha_equal?(
        binder(["x"], plus_one("x")),
        binder(["y"], plus_one("y")),
      )).to be(true)
    end

    it "keeps free variables significant" do
      expect(described_class.alpha_equal?(
        binder(["x"], plus_one("x")),
        binder(["x"], plus_one("y")),
      )).to be(false)
      expect(described_class.alpha_equal?(om(plus_one("x")), om(plus_one("y"))))
        .to be(false)
    end

    it "handles nested binders with de Bruijn positions" do
      nested = binder(["x"], bind(plus_one("x"), ["y"]))
      renamed = binder(["a"], bind(plus_one("a"), ["b"]))
      swapped = binder(["x"], bind(plus_one("y"), ["y"]))
      expect(described_class.alpha_equal?(nested, renamed)).to be(true)
      expect(described_class.alpha_equal?(nested, swapped)).to be(false)
    end

    it "binds shadowed names to the nearest binder" do
      shadow = binder(["x"], bind(plus_one("x"), ["x"]))
      outer = binder(["a"], bind(plus_one("b"), ["b"]))
      inner_only = binder(["a"], bind(plus_one("a"), ["b"]))
      expect(described_class.alpha_equal?(shadow, outer)).to be(true)
      expect(described_class.alpha_equal?(shadow, inner_only)).to be(false)
    end

    it "compares multi-variable binders positionally" do
      first = binder(%w[x y], plus_one("x"))
      renamed = binder(%w[a b], plus_one("a"))
      reordered = binder(%w[a b], plus_one("b"))
      expect(described_class.alpha_equal?(first, renamed)).to be(true)
      expect(described_class.alpha_equal?(first, reordered)).to be(false)
    end

    it "requires the same binder head" do
      lambda_head = binder(["x"], plus_one("x"), head: "lambda")
      other_head = binder(["x"], plus_one("x"), head: "other")
      expect(described_class.alpha_equal?(lambda_head, other_head)).to be(false)
    end

    it "is exposed on the module" do
      expect(Openmath.alpha_equal?(
        binder(["x"], plus_one("x")),
        binder(["y"], plus_one("y")),
      )).to be(true)
      expect(Openmath.structural_equal?(
        binder(["x"], plus_one("x")),
        binder(["y"], plus_one("y")),
      )).to be(false)
    end
  end
end
