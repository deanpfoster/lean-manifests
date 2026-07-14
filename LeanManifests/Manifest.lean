import LeanManifests.Manifests.MacroContracts

/-! # Manifest for the Lean Manifests System

  Two manifests, one going up, one going down:

  **LeanEnvironment.lean** — manifest TO Leo
    Trusted claims about Lean's Environment API, plus proved local bookkeeping
    facts and sketches for transition properties that still need semantics.
    Vocabulary: UsesSorry, SorryFree, DirectlySorry
    All claims have real Prop types — zero placeholder True.

  **MacroContracts.lean** — structural postcondition vocabulary
    Defines what the environment should look like after each macro succeeds.
    It deliberately makes no theorem/conjecture claims about macro correctness
    until we have an operational semantics for CommandElabM.

  **Tests** — verify contracts on concrete names at elaboration time
    EnvironmentTests.lean: #check_is_theorem, #check_has_sorry, etc.
    ManifestTests.lean: macro behavior tests

  ## Evidence Hierarchy

  ○ UnprovenConjecture    — sorry IS the theorem (TODO: close eventually)
  ◆ ManifestAxiom         — sorry IS the theorem (permanent env assumption, OK)
  ✗ FailingConjecture     — tests exist, some fail (known broken)
  ◐ TestedConjecture      — sorry is the ∀ (all tests pass)
  ◑ DecomposedConjecture  — sorry is in the lemmas (all tested)
  ◕ DerivedConjecture     — sorry is in other modules
  ● ProvenTheorem         — no sorry anywhere

  ## Test macro

  `Test foo := show <expr> = <val> from rfl` — tries elaboration at compile time.
  If rfl succeeds, records pass. If it fails, records fail (compilation continues).
  Multiple Tests per name accumulate into pass/total counts.
  TestedConjecture requires all pass; FailingConjecture requires at least one fail.
  DerivedConjecture/DecomposedConjecture do blame analysis when tests fail.

  ## Dependency chain

  Leo's Lean (200K+ lines)
    ↑ LeanEnvironment claims and local proved bookkeeping
  Our macros (350 lines)
    ↑ structural postcondition definitions (MacroContracts.lean)
  Library manifests (l3m, lean-stats, markdown-cm, etc.)
    ↑ ProvenTheorem / TestedConjecture / FailingConjecture / etc.
  Consumers
-/
