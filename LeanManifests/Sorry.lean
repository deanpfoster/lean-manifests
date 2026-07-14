import Lean

/-! # Shared sorry-dependency detection

Lean's `ConstantInfo.getUsedConstantsAsSet` reports the constants mentioned by a
declaration. For forwarding declarations, `sorryAx` may live behind one of those
dependencies rather than in the forwarding declaration itself. Manifest tooling
therefore needs a small transitive walk when it classifies evidence levels.
-/

namespace LeanManifests

open Lean

abbrev SorryReachMemo := Std.HashMap Name Bool

/-- True when `n` directly or transitively depends on `sorryAx`. -/
partial def reachesSorryAxM (env : Environment) (n : Name)
    (seen : NameSet := NameSet.empty) (fuel : Nat := 20000) :
    StateM SorryReachMemo Bool := do
  if n == ``sorryAx then
    return true
  else if fuel == 0 || seen.contains n then
    return false
  else
    let memo <- get
    match memo.get? n with
    | some answer => return answer
    | none =>
      let answer <-
        match env.find? n with
        | none => pure false
        | some info =>
          let used := info.getUsedConstantsAsSet
          if used.contains ``sorryAx then
            pure true
          else
            let seen := seen.insert n
            let rec loop : List Name -> StateM SorryReachMemo Bool
              | [] => pure false
              | u :: us => do
                if <- reachesSorryAxM env u seen (fuel - 1) then
                  pure true
                else
                  loop us
            loop used.toList
      modify (fun memo => memo.insert n answer)
      return answer

/-- True when `n` directly or transitively depends on `sorryAx`. -/
def reachesSorryAx (env : Environment) (n : Name) : Bool :=
  (reachesSorryAxM env n).run {} |>.1

/-- True when any dependency of `info` directly or transitively reaches `sorryAx`. -/
def constantInfoReachesSorryAx (env : Environment) (info : ConstantInfo) : Bool :=
  info.getUsedConstantsAsSet.toList.any (fun n => reachesSorryAx env n)

end LeanManifests
