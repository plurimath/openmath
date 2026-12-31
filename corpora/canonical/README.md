# Canonicalization vectors

Pinned vectors for the canonical OpenMath forms:

* `vectors` — canonical XML (`canonical_xml`), its sha256
  (`canonical_sha256`), and the canonical binary encoding's sha256
  (`canonical_binary_sha256`). `equivalents` are syntactic variants of
  `source` that must share all three; `distinct` sources must differ.
* `alpha` — structural-equality and alpha-equivalence outcomes for pairs
  of objects, covering lambda renaming, free variables, nested binders,
  shadowing and multi-variable binders.

The expected values were authored from the OpenMath standard's object
grammar and observed from the implementation when the profile landed
(openmath 0.2.x); the replay spec (`spec/openmath/canonical_vectors_spec.rb`)
gates every field. Changing a canonical form is a breaking change: update
the vectors in the same change and note it in the release notes.

The canonical binary encoding is deterministic but coarser than the
canonical XML: the binary format carries no `id` strings (OMR targets get
synthesized ids on decode) and encodes OMF by IEEE value, so `dec`/`hex`
spellings of the same float share bytes. Vectors with `binary_ids: true`
assert the binary fixed point rather than XML-canonical equality after
decode.
