module Location = Common.Location

exception InterpError of Location.t * string

(* Error *)

let error (at : Location.t) (msg : string) = raise (InterpError (at, msg))
let warn (at : Location.t) (msg : string) = Diag.warn at "sl-interp" msg

type error = Location.t * string
