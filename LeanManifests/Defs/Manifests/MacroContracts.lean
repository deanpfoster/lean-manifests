import LeanManifests.Manifests.LeanEnvironment
import Lean

/-! # Vocabulary for macro contracts

  Structural postconditions for the manifest macros.

  These are deliberately *not* proofs that command elaboration has happened.
  They are predicates over an already-built `Environment`: "the named
  declaration now has this shape". A real macro-correctness theorem needs an
  operational model of `CommandElabM`; until then, the manifest should not claim
  universal macro-correctness over arbitrary environments.
-/

open Lean LeanEnvironment

-- ════════════════════════════════════════════════════════════
-- § Evidence macro specs
-- ════════════════════════════════════════════════════════════

/-- The named declaration is a theorem with type `t`. -/
def NamedTheorem (env : Environment) (n : Name) (t : Expr) : Prop :=
  match env.find? n with
  | some (.thmInfo val) => val.type = t
  | _ => False

/-- The named declaration is a definition with type `t`. -/
def NamedDefinition (env : Environment) (n : Name) (t : Expr) : Prop :=
  match env.find? n with
  | some (.defnInfo val) => val.type = t
  | _ => False

/-- The named declaration is an axiom with type `t`. -/
def NamedAxiom (env : Environment) (n : Name) (t : Expr) : Prop :=
  match env.find? n with
  | some (.axiomInfo val) => val.type = t
  | _ => False

/-- The named declaration exists and locally mentions `sorryAx`. -/
def NamedUsesSorry (env : Environment) (n : Name) : Prop :=
  match env.find? n with
  | some ci => UsesSorry ci
  | none => False

/-- The named declaration exists and does not locally mention `sorryAx`. -/
def NamedSorryFree (env : Environment) (n : Name) : Prop :=
  match env.find? n with
  | some ci => SorryFree ci
  | none => False

/-- `ProvenTheorem`: the exported name is a sorry-free theorem of type `t`. -/
def ProvenTheoremSpec (env : Environment) (n : Name) (t : Expr) : Prop :=
  NamedTheorem env n t ∧ NamedSorryFree env n

/-- `TestedConjecture`: the exported name is a sorry-backed theorem of type `t`.

Test pass counts live in `testResultsExt`, not in `ConstantInfo`, so this
structural predicate intentionally does not pretend to encode the test ledger. -/
def TestedConjectureSpec (env : Environment) (n : Name) (t : Expr) : Prop :=
  NamedTheorem env n t ∧ NamedUsesSorry env n

/-- `FailingConjecture`: same declaration shape as a tested conjecture, plus
external evidence that at least one registered test failed. -/
def FailingConjectureSpec (env : Environment) (n : Name) (t : Expr)
    (numPassed : Nat) (numTotal : Nat) : Prop :=
  NamedTheorem env n t ∧ NamedUsesSorry env n ∧ numTotal > 0 ∧ numPassed < numTotal

/-- `Test`: the macro emits a numbered witness definition. -/
def TestMacroSpec (env : Environment) (n : Name) (idx : Nat) : Prop :=
  let defName := n.appendAfter s!"_test_{idx}"
  match env.find? defName with
  | some (.defnInfo _) => True
  | _ => False

/-- `UnprovenConjecture`: a sorry-backed theorem of type `t`. -/
def UnprovenConjectureSpec (env : Environment) (n : Name) (t : Expr) : Prop :=
  NamedTheorem env n t ∧ NamedUsesSorry env n

/-- `DecomposedConjecture`: a sorry-backed theorem of type `t` whose derivation
name is present. Dependency testing is enforced by the macro implementation, not
by this environment-shape predicate. -/
def DecomposedConjectureSpec (env : Environment) (n : Name) (t : Expr) : Prop :=
  let derivName := n.appendAfter "_derivation"
  NamedTheorem env n t ∧ NamedUsesSorry env n ∧ (env.find? derivName).isSome

/-- `DerivedConjecture`: a sorry-backed theorem of type `t` whose derivation
name is present. -/
def DerivedConjectureSpec (env : Environment) (n : Name) (t : Expr) : Prop :=
  let derivName := n.appendAfter "_derivation"
  NamedTheorem env n t ∧ NamedUsesSorry env n ∧ (env.find? derivName).isSome

-- ════════════════════════════════════════════════════════════
-- § Other macro specs
-- ════════════════════════════════════════════════════════════

/-- `Signature`: if the name already existed, it had type `t`; otherwise the
post-environment contains an axiom of type `t`. -/
def SignatureSpec (envBefore envAfter : Environment) (n : Name) (t : Expr) : Prop :=
  match envBefore.find? n with
  | some ci => ci.type = t
  | none => NamedAxiom envAfter n t

/-- FastHeader: always creates an axiom -/
def FastHeaderSpec (envAfter : Environment) (n : Name) (t : Expr) : Prop :=
  NamedAxiom envAfter n t

/-- `VerifyAxiom`: a proof or derivation witness with type `t` exists. -/
def VerifyAxiomSpec (env : Environment) (n : Name) (t : Expr) : Prop :=
  let proofName := n.appendAfter "_proof"
  let derivName := n.appendAfter "_derivation"
  (NamedTheorem env proofName t ∨ NamedDefinition env proofName t) ∨
  (NamedTheorem env derivName t ∨ NamedDefinition env derivName t)

/-- `Wrap`: the wrapper declaration references the target name. -/
def WrapSpec (envAfter : Environment) (n : Name) (target : Name) : Prop :=
  match envAfter.find? n with
  | some ci => ci.getUsedConstantsAsSet.contains target  -- n references target
  | _ => False

-- ════════════════════════════════════════════════════════════
-- § Cross-cutting properties
-- ════════════════════════════════════════════════════════════

/-- Local evidence ordering for one exported name. -/
def EvidenceOrderingFor (env : Environment) (n : Name) : Prop :=
  ((env.find? (n.appendAfter "_proof")).isSome →
    NamedSorryFree env n) ∧
  ((env.find? (n.appendAfter "_test")).isSome →
    NamedUsesSorry env n)

/-- Legacy aggregate spelling retained as an explicit universal over the local
predicate, not as an implicit claim about arbitrary proof/test names. -/
def EvidenceOrderingInvariant (env : Environment) : Prop :=
  ∀ n, EvidenceOrderingFor env n

/-- Strict ordering, as an environment-shape implication. -/
def StrictOrderingSpec (env : Environment) (n : Name) (t : Expr) : Prop :=
  DecomposedConjectureSpec env n t → TestedConjectureSpec env n t

/-- Redundancy check for an existing name. -/
def RedundancySpec (env : Environment) (n : Name) (t : Expr) : Prop :=
  (env.find? n).isSome →
  match env.find? n with
  | some ci => ci.type = t  -- type must match
  | none => False

/-- Fast mode: ProvenTheorem creates axiom instead of looking up proof -/
def FastModeSpec (envAfter : Environment) (n : Name) (t : Expr) : Prop :=
  -- When levelized.fast = true, ProvenTheorem acts like FastHeader
  FastHeaderSpec envAfter n t

/-- Promotion shape: the exported theorem is already sorry-free. -/
def PromotionSpec (env : Environment) (n : Name) (t : Expr) : Prop :=
  ProvenTheoremSpec env n t

/-- The test witness uses a classical-false/vacuous-proof indicator. -/
def VacuousTestSpec (env : Environment) (n : Name) : Prop :=
  let testName := n.appendAfter "_test"
  match env.find? testName with
  | some ci =>
    let usesAbsurd := ci.getUsedConstantsAsSet.contains ``absurd
    let usesFalseElim := ci.getUsedConstantsAsSet.contains ``False.elim
    usesAbsurd ∨ usesFalseElim
  | none => False
