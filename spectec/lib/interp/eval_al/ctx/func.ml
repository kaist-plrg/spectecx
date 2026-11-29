open Lang.Al

(* Function *)

type t =
  | Builtin of tparam list * typ list * typ
  | Defined of tparam list * typ list * clause list

let signature = function
  | Builtin (tparams, typs, _) | Defined (tparams, typs, _) -> (tparams, typs)
