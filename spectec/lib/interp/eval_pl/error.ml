module Location = Common.Location

exception InterpError of Location.t * string

(* Error *)

let error (at : Location.t) (msg : string) = raise (InterpError (at, msg))
let warn (at : Location.t) (msg : string) = Diag.warn at "pl-interp" msg

(* Builtin errors *)

let unwrap_builtin (result : 'a Builtins.result) : 'a =
  match result with
  | Ok res -> res
  | Error err ->
      let at, msg = Builtins.Error.location_and_message err in
      error at msg

(* Check *)

let check (b : bool) (at : Location.t) (msg : string) : unit =
  if not b then error at msg

let guard (b : bool) (at : Location.t) (msg : string) : unit =
  if not b then warn at msg

type error = Location.t * string
