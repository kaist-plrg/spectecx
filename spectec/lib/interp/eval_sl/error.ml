module Location = Common.Location

exception InterpError of Location.t * string

(* Error *)

let error (at : Location.t) (msg : string) = raise (InterpError (at, msg))
let warn (at : Location.t) (msg : string) = Diag.warn at "sl-interp" msg

(* Builtin errors *)

let unwrap_builtin (result : 'a Builtins.result) : 'a =
  match result with
  | Ok res -> res
  | Error err ->
      let at, msg = Builtins.Error.location_and_message err in
      error at msg

(* Check *)

(* On the success path [ifprintf] walks the format without building the
   message, so it is rendered only when a check fails. *)
let null_ppf = Format.make_formatter (fun _ _ _ -> ()) ignore

let checkf (b : bool) (at : Location.t) fmt =
  if b then Format.ifprintf null_ppf fmt else Format.kasprintf (error at) fmt

type error = Location.t * string
