import LeanManifests.Basic
import Lean

/-! # Manifest for the Lean Environment API

  The slice of Lean's environment API that manifest tooling inspects.
  This file keeps only claims we either prove directly or honestly leave as
  trusted API assumptions.
-/

open Lean

namespace LeanEnvironment

/-- "ci's immediate used-constant set mentions `sorryAx`." -/
def UsesSorry (ci : ConstantInfo) : Prop :=
  ci.getUsedConstantsAsSet.contains ``sorryAx

/-- "ci's immediate used-constant set does not mention `sorryAx`.

This is a local predicate. Forwarding declarations can be locally sorry-free
while depending on another declaration that is sorry-backed, so manifest tools
must take a transitive dependency walk when classifying evidence. -/
def SorryFree (ci : ConstantInfo) : Prop :=
  ¬ ci.getUsedConstantsAsSet.contains ``sorryAx

/-- "the proof body of ci directly invokes sorryAx" -/
def DirectlySorry (ci : ConstantInfo) : Prop :=
  match ci.value? (allowOpaque := true) with
  | some v => v.getUsedConstantsAsSet.contains ``sorryAx
  | none => False

/-- `ci` has an immediate dependency that itself locally mentions `sorryAx`. -/
def HasSorryBackedDependency (env : Environment) (ci : ConstantInfo) : Prop :=
  ∃ dep, ci.getUsedConstantsAsSet.contains dep ∧
    match env.find? dep with
    | some depCi => UsesSorry depCi
    | none => False

-- ════════════════════════════════════════════════════════════
-- § ConstantInfo: structure of declarations
-- ════════════════════════════════════════════════════════════

theorem ci_has_name_proof :
    ∀ (ci : ConstantInfo), ci.name = ci.toConstantVal.name := by
  intro ci
  cases ci <;> rfl

ProvenTheorem ci_has_name :
    ∀ (ci : ConstantInfo), ci.name = ci.toConstantVal.name

theorem ci_has_type_proof :
    ∀ (ci : ConstantInfo), ci.type = ci.toConstantVal.type := by
  intro ci
  cases ci <;> rfl

ProvenTheorem ci_has_type :
    ∀ (ci : ConstantInfo), ci.type = ci.toConstantVal.type

theorem thmInfo_is_theorem_proof :
    ∀ (val : TheoremVal), (ConstantInfo.thmInfo val).type = val.type := by
  intro val
  rfl

ProvenTheorem thmInfo_is_theorem :
    ∀ (val : TheoremVal), (ConstantInfo.thmInfo val).type = val.type

theorem axiomInfo_has_no_value_proof :
    ∀ (val : AxiomVal), (ConstantInfo.axiomInfo val).value? = none := by
  intro val
  rfl

ProvenTheorem axiomInfo_has_no_value :
    ∀ (val : AxiomVal), (ConstantInfo.axiomInfo val).value? = none

-- ════════════════════════════════════════════════════════════
-- § Environment.find?: lookup consistency
-- ════════════════════════════════════════════════════════════

UnprovenConjecture find_name_consistent :
    ∀ (env : Environment) (n : Name) (ci : ConstantInfo),
    env.find? n = some ci → ci.name = n

UnprovenConjecture find_none_means_absent :
    ∀ (env : Environment) (n : Name),
    env.find? n = none → ¬ env.contains n

-- ════════════════════════════════════════════════════════════
-- § Sorry detection: getUsedConstantsAsSet
-- ════════════════════════════════════════════════════════════

-- A theorem whose proof is `by sorry` has sorryAx in its immediate used constants.
UnprovenConjecture sorry_proof_detected :
    ∀ (ci : ConstantInfo),
    DirectlySorry ci → UsesSorry ci

-- A theorem whose immediate used constants exclude sorryAx is locally sorry-free.
theorem real_proof_no_sorry_proof :
    ∀ (ci : ConstantInfo),
    ¬ DirectlySorry ci →
    (∀ (dep : Name), ci.getUsedConstantsAsSet.contains dep → dep ≠ ``sorryAx) →
    SorryFree ci := by
  intro ci _ hDeps hSorry
  exact hDeps ``sorryAx hSorry rfl

ProvenTheorem real_proof_no_sorry :
    ∀ (ci : ConstantInfo),
    ¬ DirectlySorry ci →
    (∀ (dep : Name), ci.getUsedConstantsAsSet.contains dep → dep ≠ ``sorryAx) →
    SorryFree ci

-- If A mentions B and B locally mentions sorryAx, A has a visible
-- sorry-backed dependency. This does NOT say A's own used-constant set
-- contains sorryAx; transitive classification is a separate graph walk.
theorem sorry_dependency_is_visible_one_hop_proof :
    ∀ (env : Environment) (a b : Name),
    match env.find? a, env.find? b with
    | some ciA, some ciB =>
      ciA.getUsedConstantsAsSet.contains b →
      UsesSorry ciB →
      HasSorryBackedDependency env ciA
    | _, _ => True := by
  intro env a b
  unfold HasSorryBackedDependency UsesSorry
  cases ha : env.find? a with
  | none =>
      simp
  | some ciA =>
      cases hb : env.find? b with
      | none =>
          simp
      | some ciB =>
          simp
          intro hDep hSorry
          exact ⟨b, hDep, by simpa [hb] using hSorry⟩

ProvenTheorem sorry_dependency_is_visible_one_hop :
    ∀ (env : Environment) (a b : Name),
    match env.find? a, env.find? b with
    | some ciA, some ciB =>
      ciA.getUsedConstantsAsSet.contains b →
      UsesSorry ciB →
      HasSorryBackedDependency env ciA
    | _, _ => True

-- ════════════════════════════════════════════════════════════
-- § CommandElabM: the monad
-- ════════════════════════════════════════════════════════════

-- throwError prevents subsequent env modifications.
-- This follows from Except.bind: error >>= f = error (by rfl).
-- CommandElabM is built on EIO which extends Except.
-- Therefore: if a macro calls throwError, bind short-circuits,
-- and no subsequent elabCommand modifies the environment.

-- This is PROVABLE (not an axiom about Leo's code):
theorem error_bind_is_error_proof {α β ε : Type} (e : ε) (f : α → Except ε β) :
    (Except.error e) >>= f = Except.error e := rfl

ProvenTheorem error_bind_is_error :
    ∀ {α β ε : Type} (e : ε) (f : α → Except ε β),
    (Except.error e) >>= f = Except.error e

-- ════════════════════════════════════════════════════════════
-- § THE FUNDAMENTAL INVARIANT
-- ════════════════════════════════════════════════════════════

-- sorryAx presence in getUsedConstantsAsSet is a local indicator.
-- If ci.getUsedConstantsAsSet contains ``sorryAx, then ci is immediately
-- sorry-backed. If it does not, ci may still forward to another theorem
-- that is sorry-backed. Evidence classifiers therefore walk the dependency
-- graph instead of trusting this one local set.

theorem direct_sorry_indicator_is_local_proof :
    ∀ (ci : ConstantInfo),
    UsesSorry ci ↔ ci.getUsedConstantsAsSet.contains ``sorryAx := by
  intro ci
  rfl

ProvenTheorem direct_sorry_indicator_is_local :
    ∀ (ci : ConstantInfo),
    UsesSorry ci ↔ ci.getUsedConstantsAsSet.contains ``sorryAx

end LeanEnvironment
