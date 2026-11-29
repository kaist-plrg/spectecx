open Lang.Pl

(* Relation *)

type t = (exp, unit) Lang.Il.Mode.t * block * elseblock option
