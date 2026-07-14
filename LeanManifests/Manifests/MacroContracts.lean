import LeanManifests.Basic
import LeanManifests.Defs.Manifests.MacroContracts

/-! # Macro Contracts

`LeanManifests.Defs.Manifests.MacroContracts` defines structural
postconditions for manifest macro outputs: named theorem, named axiom,
sorry-backed theorem, wrapper references, etc.

This module intentionally contains no theorem/conjecture claims. The old file
claimed universal macro-correctness over arbitrary environments and backed that
claim with raw `sorry` derivations. That was not faithful: without an
operational semantics for `CommandElabM`, those statements were not theorems.

Future work should add a real elaboration semantics first, then state and prove
macro-correctness against that semantics.
-/
