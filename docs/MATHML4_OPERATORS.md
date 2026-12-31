# MathML 4 Content MathML operator table

`data/mathml4-operators.yml` pins the W3C MathML 4 Content MathML
operator table (`contm-ops`, "The Content MathML Operators") as data:
every non-strict operator element mapped to the OpenMath content-dictionary
symbols the standard's *Strict Content MathML Transformation Algorithm*
names, in preference order. The source is the W3C MathML 4 specification
section <https://www.w3.org/TR/mathml4/#contm_ops> (the repository's
read-only `mathml` checkout, `src/contm-ops.html`, table
`id="contm_ops_table"`).

The table contains 128 operator elements and 145 distinct `cd/symbol`
references. Where the W3C table lists several candidates for one element,
the list keeps the table's order with explicit primary overrides:
`list` → `list1/list`, `minus` → `arith1/minus` for the binary form
(`arith1/unary_minus` for the unary form), `interval` → the four
`interval1` closure symbols, `selector` → `linalg1/vector_selector`,
`forall`/`exists` → `quant1`, `int`/`partialdiff`/`limit` → their primary
`calculus1`/`limit1` symbols, and the `s_dist1`/`s_data1` statistic pairs.

`Openmath::ContentMathMLOperators` loads the data (schema
`openmath-mathml4-operators/1`) and exposes `TABLE` (primary symbol),
`SYMBOLS` (all candidates), `CLASSES`, and `primary(name, arity:)`. The
Content MathML reader resolves the forms the standard resolves by form:
unary/binary `minus`, unary `root` (square root, or a `degree` qualifier),
`log` with a default base of 10, `interval` by its `closure` attribute,
`set` by `type="multiset"`, and `list` (refusing the `order` attribute,
which has no OpenMath form). Qualifier-bearing binding forms (`bvar` in
`forall`/`exists`, `int`, `sum`, `product`, `diff`, `partialdiff`,
`limit`) still refuse typed; they are the documented gap.

Every one of the 145 mapped symbols is checked against the pinned official
CDs (`data/cds`): `spec/openmath/cd_catalog_spec.rb` and
`scripts/check_cd_map.rb` report zero drift. The same script reports the
binding table's legacy spellings (`nums1/integer`, `arith1/divided_by`,
`arith1/max`, `arith1/min`, `linalg3/determinant`,
`linalg1/vector_product`); `Openmath::Evaluation::BindingTable::ALIASES`
resolves the canonical official spellings (`arith1/divide`, `minmax1/max`,
`minmax1/min`, `linalg1/determinant`, `linalg1/vectorproduct`) to the
existing operations without changing the shipped table or its checksum.
