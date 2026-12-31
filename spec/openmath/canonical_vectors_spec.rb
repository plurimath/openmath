# frozen_string_literal: true

require "spec_helper"
require "yaml"

# Replays corpora/canonical/vectors.yml: canonical XML and binary digests
# for the pinned vectors, equivalence/distinctness of syntactic variants,
# and the alpha-equivalence outcomes.
RSpec.describe "the canonicalization vectors" do
  vectors_file = File.expand_path("../../corpora/canonical/vectors.yml", __dir__)
  corpus = YAML.safe_load_file(vectors_file, aliases: false)

  it "carries the documented schema and corpus sizes" do
    expect(corpus.fetch("schema")).to eq("openmath-canonical-vectors/1")
    expect(corpus.fetch("vectors").size).to eq(9)
    expect(corpus.fetch("alpha").size).to eq(8)
  end

  corpus.fetch("vectors").each do |vector|
    describe vector.fetch("id") do
      let(:object) { Openmath.parse(vector.fetch("source")) }

      it "matches the pinned canonical XML and digests" do
        expect(object.to_canonical_xml).to eq(vector.fetch("canonical_xml"))
        expect(object.canonical_sha256).to eq(vector.fetch("canonical_sha256"))
        expect(object.canonical_binary_sha256).to eq(vector.fetch("canonical_binary_sha256"))
      end

      it "round-trips the canonical binary back to the canonical object" do
        decoded = Openmath::Binary.decode(object.to_canonical_binary)
        expect(decoded.canonical_binary_sha256).to eq(object.canonical_binary_sha256)
        expect(Openmath::Binary.encode(decoded)).to eq(object.to_canonical_binary)
        # The binary format carries no id strings: a reference object's
        # target id is synthesized, so re-encoding is the fixed point and
        # the XML canonical form matches only for id-free objects.
        next if vector["binary_ids"]

        expect(Openmath.canonical_equal?(decoded, object)).to be(true)
      end

      it "gives every equivalent source the same canonical form and bytes" do
        vector.fetch("equivalents").each do |source|
          variant = Openmath.parse(source)
          expect(variant.to_canonical_xml).to eq(object.to_canonical_xml)
          expect(variant.canonical_binary_sha256).to eq(object.canonical_binary_sha256)
          expect(Openmath.canonical_equal?(variant, object)).to be(true)
          expect(Openmath.canonical_binary_equal?(variant, object)).to be(true)
        end
      end

      it "separates every distinct source" do
        vector.fetch("distinct").each do |source|
          other = Openmath.parse(source)
          expect(Openmath.canonical_equal?(other, object)).to be(false)
          expect(Openmath.canonical_binary_equal?(other, object)).to be(false)
        end
      end

      it "keeps the v2 and v3 models canonically equal" do
        v3 = Openmath.parse(object.to_xml, version: 3)
        expect(v3.to_canonical_xml).to eq(object.to_canonical_xml)
        expect(v3.canonical_binary_sha256).to eq(object.canonical_binary_sha256)
      end
    end
  end

  corpus.fetch("alpha").each do |vector|
    it "replays alpha vector #{vector.fetch('id')}" do
      left = Openmath.parse(vector.fetch("left"))
      right = Openmath.parse(vector.fetch("right"))
      expect(Openmath.structural_equal?(left, right)).to be(vector.fetch("structural"))
      expect(Openmath.alpha_equal?(left, right)).to be(vector.fetch("alpha"))
    end
  end
end
