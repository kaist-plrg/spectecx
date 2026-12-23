module Location = Common.Location

exception InterpError of Location.t * string

(* Error *)

let error (at : Location.t) (msg : string) = raise (InterpError (at, msg))
let warn (at : Location.t) (msg : string) = Diag.warn at "pl-interp" msg

(* Check *)

let guard (b : bool) (at : Location.t) (msg : string) : unit =
  if not b then warn at msg

type error = Location.t * string
