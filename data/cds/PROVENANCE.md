# Pinned OpenMath content dictionaries

The `.ocd` files in this directory are verbatim copies of the OpenMath
Society's official content dictionary collection
(<https://github.com/OpenMath/CDs>, checked out at
`openmath-reference/cds` in the workspace, commit `cbf6075`):

- `cd/Official/*.ocd` — the official CDs referenced by the MathML 4
  Content MathML operator table, the binding table, the bundled STS
  signatures, and the CD model (`error`, `sts`, `mathmltypes`).
- `cd/experimental/mathmlkeys.ocd` — the annotation keys
  `alternate-representation` and `contentequiv`.
- `cd/experimental/linalg3.ocd` — the experimental linalg3 CD the binding
  table's `determinant` row names.

`sts/` holds the official Small Type System signature documents from
`cds/sts/` for the same CDs, again verbatim and pinned in `manifest.yml`.

The files are redistributed under the OpenMath CD licence (free verbatim
redistribution; see the CDComment in each file). `scripts/vendor_cds.rb`
re-copies them from a CDs checkout and verifies the manifest
(`scripts/vendor_cds.rb --check`).
