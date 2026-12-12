open Lang.Il
open Lang.Al
module F = Format
open Attempt
open Common.Annotated
module Location = Common.Location
module Ctx = Interp_runtime.Context

type context = Interp.context

let invoke_relation (ctx : context) (rid : id') (values : value list) :
    value list =
  let id = rid $ Location.Unknown in
  Ctx.check_rel_inputs_exn ctx ~id ~values;
  Interp.invoke_rel ctx id values |> unwrap_or_error

type error = Plain of Location.t * string | Backtrack of failtrace list

let catch (f : unit -> 'a) : ('a, error) result =
  try Ok (f ()) with
  | Error.InterpError (at, msg) | Ctx.Error (at, msg) -> Error (Plain (at, msg))
  | Error.BacktrackError failtraces -> Error (Backtrack failtraces)

let context_of_spec ?(check_determinism = false) target (spec : spec) :
    (context, error) result =
  catch (fun () -> Interp.context_of_spec spec ~target ~check_determinism)

let eval_rel (context : context) ~rel ~values =
  catch (fun () -> invoke_relation context rel values)

let eval_func (context : context) ~func ~values =
  catch (fun () -> Interp.callback context (func $ Location.Unknown) [] values)

let error_to_diagnostic = function
  | Plain (at, msg) -> Diag.error ~source:"al-interp" at msg
  | Backtrack failtraces ->
      Diag.of_failtraces ~source:"al-interp" ~fallback:"evaluation failed"
        (prune_failtraces failtraces)
