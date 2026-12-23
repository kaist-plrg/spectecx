module Location = Common.Location

exception InterpError of Location.t * string
exception BacktrackError of Common.Attempt.failtrace list

(* Interpreter errors *)

let error (at : Location.t) (msg : string) = raise (InterpError (at, msg))

(* Check *)

(* On the success path [ifprintf] walks the format without building the
   message, so it is rendered only when a check fails. *)
let null_ppf = Format.make_formatter (fun _ _ _ -> ()) ignore

let checkf (b : bool) (at : Location.t) fmt =
  if b then Format.ifprintf null_ppf fmt else Format.kasprintf (error at) fmt
