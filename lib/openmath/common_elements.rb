# frozen_string_literal: true

require "lutaml/model"

module Openmath
  # The root of every OpenMath element class hierarchy. Version-scoped
  # subclasses (e.g. Openmath::V2::CommonElements) declare the child object
  # collections and their element maps for their version's grammar.
  class CommonElements < Lutaml::Model::Serializable
    # The canonical serialization profile (Openmath::Canonical): deterministic
    # bytes for the same mathematical object.
    def to_canonical_xml
      Openmath::Canonical.xml(self)
    end

    def canonical_sha256
      Openmath::Canonical.sha256(self)
    end

    # The canonical binary encoding (see Openmath::Canonical.binary):
    # deterministic bytes for the same mathematical object.
    def to_canonical_binary
      Openmath::Canonical.binary(self)
    end

    def canonical_binary_sha256
      Openmath::Canonical.binary_sha256(self)
    end
  end
end
