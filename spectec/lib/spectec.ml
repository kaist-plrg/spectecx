(** Spectec - Entrypoint API facade.

    Provides the core pipeline (parse, elaborate, structure), a unified
    interpreter entry point, and the core type modules (Error, Task, Target). *)

module Error = Error
module Task = Task
module Target = Target
module Interp_mode = Interp_mode
module Diagnostic = Diag

type 'a result = ('a, Error.t) Stdlib.result

let ( let* ) = Result.bind

(* --- Diagnostics --- *)

let with_warnings f =
  Diag.Sink.reset_global ();
  let result = f () in
  let bag = Diag.Sink.drain (Diag.Sink.global ()) in
  (result, bag)

let with_diagnostics f =
  let result, bag = with_warnings f in
  let bag =
    match result with
    | Ok _ -> bag
    | Error e -> Diag.Bag.merge bag (Error.to_diagnostics e)
  in
  (result, bag)

(* --- Spec membership --- *)

let spec_root_of_file file = Spec_files.root_of_file file
let collect_spec_files dir = Spec_files.collect dir
let collect_spec_siblings dir = Spec_files.collect ~recursive:false dir
let compare_spec_files = Spec_files.compare_paths

(* --- Pipeline transformations --- *)

type spec_source = Pass.spec_source = { filename : string; contents : string }

let parse_spec_files filenames =
  Pass.parse_files filenames |> Result.map_error (fun e -> Error.PassError e)

let parse_spec_source source =
  Pass.parse_source source |> Result.map_error (fun e -> Error.PassError e)

let parse_spec_sources sources =
  Pass.parse_sources sources |> Result.map_error (fun e -> Error.PassError e)

type elaborable = Pass.elaborable

let elaborate spec_el =
  Pass.elaborate spec_el |> Result.map_error (fun e -> Error.PassError e)

let elaborate_and_algorithmize spec_el =
  Pass.elaborate_and_algorithmize spec_el
  |> Result.map_error (fun e -> Error.PassError e)

(* Structuring depends only on the spec, so caching on its identity is sound. *)
let structure =
  let cache = ref None in
  fun spec_al ->
    match !cache with
    | Some (spec_al', spec_sl) when spec_al' == spec_al -> spec_sl
    | _ ->
        let spec_sl = Pass.structure spec_al in
        cache := Some (spec_al, spec_sl);
        spec_sl

let henv_of_el_spec spec_el = Pass.henv_of_el_spec spec_el
let henv_load_il_spec henv ~spec = Pass.henv_load_il_spec henv ~spec
let annotate ~henv spec_sl = Pass.annotate ~henv spec_sl
let shorten spec_pl = Pass.shorten spec_pl

let validate_config config ~(mode : Interp_mode.request) =
  Instrumentation.Config.validate_mode config ~mode
  |> Result.map_error (fun msg ->
         Error.ConfigError (Common.Location.Unknown, msg))

(* --- Unified interpreter entry point --- *)

let static_spec ~(mode : Interp_mode.request) ~spec_al =
  match mode with
  | `AL -> Instrumentation.Static.AlSpec spec_al
  | `SL | `PL -> Instrumentation.Static.SlSpec (structure spec_al)

let interp_error e = Error.InterpError e

let eval_run ~check_determinism ~(mode : Interp_mode.t) ~spec_al target_state
    run =
  let run_layer context =
    let* context = Result.map_error interp_error context in
    run
      ~eval_rel:(fun rel values ->
        Interp.eval_rel context ~rel ~values |> Result.map_error interp_error)
      ~eval_func:(fun func values ->
        Interp.eval_func context ~func ~values |> Result.map_error interp_error)
  in
  match mode with
  | Al ->
      run_layer
        (Interp.context_of_al_spec ~check_determinism target_state spec_al)
  | Sl ->
      let spec_sl = structure spec_al in
      run_layer
        (Interp.context_of_sl_spec ~check_determinism target_state spec_sl)
  | Pl henv ->
      let spec_sl = structure spec_al in
      let spec_pl = Pass.annotate ~henv spec_sl |> Pass.shorten in
      run_layer
        (Interp.context_of_pl_spec ~check_determinism target_state spec_pl)

let eval_task (type i) (module T : Task.S with type input = i)
    ?(check_determinism = false) ~(mode : Interp_mode.t) ~spec_al (input : i) =
  Interp.with_target_state (module T.Target) @@ fun target_state ->
  let* values = T.parse_input input in
  eval_run ~check_determinism ~mode ~spec_al target_state (T.run input ~values)

let eval_task_with_instrumentation (type i)
    (module T : Task.S with type input = i)
    ?(config = Instrumentation.Config.default) ?(check_determinism = false)
    ~(mode : Interp_mode.t) ~spec_al (input : i) =
  Instrumentation.with_instrumentation config
    (static_spec ~mode:(Interp_mode.to_request mode) ~spec_al)
  @@ fun () -> eval_task (module T) ~check_determinism ~mode ~spec_al input
