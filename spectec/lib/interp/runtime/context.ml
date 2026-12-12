open Common.Domain
open Common.Annotated
module Location = Common.Location
open Common.Attempt
module Il = Lang.Il
module Al = Lang.Al
module Var = Envs.Interp.Var
module Value = Il.Value
module Syntax = Envs.Il.Syntax
module SEnv = Envs.Il.SEnv
module VEnv = Envs.Interp.VEnv
module IdHashtbl = Envs.Make.IdHashtbl
module FIdMap = Envs.Make.FIdMap
module TIdMap = Envs.Make.TIdMap
module Event = Instrumentation_api.Event

exception Error of Location.t * string

let error_undef at kind id =
  raise (Error (at, Format.asprintf "%s `%s` is undefined" kind id))

let error_dup at kind id =
  raise (Error (at, Format.asprintf "%s `%s` was already defined" kind id))

let transpose_values value_matrix =
  match value_matrix with
  | [] -> Ok []
  | row :: rows ->
      let width = List.length row in
      let* () =
        guard
          (List.for_all (fun row -> List.length row = width) rows)
          Location.Unknown "cannot transpose a matrix of value batches"
      in
      let columns_rev =
        List.fold_left
          (fun columns_rev row ->
            List.map2 (fun column value -> value :: column) columns_rev row)
          (List.map (fun value -> [ value ]) row)
          rows
      in
      Ok (List.map List.rev columns_rev)

let get_exn = function
  | Ok value -> value
  | Result.Error failtraces ->
      let at = location_of_failtraces failtraces in
      let message =
        List.map (fun trace -> trace.message) failtraces |> String.concat "\n"
      in
      raise (Error (at, message))

type signature = { tparams : Il.tparam list; typs_input : Il.typ list }
type 'body func = Builtin of signature * Il.typ | Defined of signature * 'body
type 'body rel = { mode : (Il.typ, unit) Il.Mode.t; body : 'body }

let func_signature = function
  | Builtin (signature, _) | Defined (signature, _) -> signature

let signature_of_args ~tparams args =
  { tparams; typs_input = List.map Il.Expression.typ_of_arg args }

module Global = struct
  type ('func_body, 'rel_body) t = {
    syntaxes : Syntax.t IdHashtbl.t;
    functions : 'func_body func IdHashtbl.t;
    relations : 'rel_body rel IdHashtbl.t;
  }

  type ('func_body, 'rel_body) definition =
    | Syntax of TId.t * Syntax.t
    | Function of FId.t * 'func_body func
    | Relation of RId.t * 'rel_body rel

  let of_definitions_exn definitions =
    let global =
      {
        syntaxes = IdHashtbl.create 16;
        functions = IdHashtbl.create 16;
        relations = IdHashtbl.create 16;
      }
    in
    let add table id value kind =
      if IdHashtbl.mem table id then error_dup id.at kind id.it;
      IdHashtbl.add table id value
    in
    List.iter
      (function
        | Syntax (id, syntax) -> add global.syntaxes id syntax "type"
        | Function (id, func) -> add global.functions id func "function"
        | Relation (id, rel) -> add global.relations id rel "relation")
      definitions;
    global
end

type 'func_body local = {
  syntaxes : SEnv.t;
  functions : 'func_body func FIdMap.t;
  values : VEnv.t;
}

type ('func_body, 'rel_body) t = {
  global : ('func_body, 'rel_body) Global.t;
  local : 'func_body local;
  builtins : Builtins.t;
  opaque_types : Opaque_types.t;
  cache : Cache.t;
  check_determinism : bool;
}

let empty_local =
  { syntaxes = SEnv.empty; functions = FIdMap.empty; values = VEnv.empty }

let check_opaque_declarations opaque_types definitions =
  List.iter
    (function
      | Global.Syntax (id, (_, deftyp)) -> (
          match Opaque_types.check_declaration opaque_types ~id ~deftyp with
          | Ok () -> ()
          | Result.Error message -> raise (Error (id.at, message)))
      | Global.Function _ | Global.Relation _ -> ())
    definitions

let make_exn definitions ~target:(module T : Target.S) ~check_determinism =
  let builtins = Builtins.make T.builtins in
  let cache =
    Cache.make ~is_impure_func:T.is_impure_func ~is_impure_rel:T.is_impure_rel
      ~state_version:T.state_version
  in
  let opaque_types =
    match Opaque_types.make T.opaque_types with
    | Ok types -> types
    | Result.Error message -> raise (Error (Location.Unknown, message))
  in
  check_opaque_declarations opaque_types definitions;
  {
    global = Global.of_definitions_exn definitions;
    local = empty_local;
    builtins;
    cache;
    opaque_types;
    check_determinism;
  }

let local_values ctx = ctx.local.values
let find_value_opt ctx ~var = VEnv.find_opt var ctx.local.values

let find_value_exn ctx ~var =
  match find_value_opt ctx ~var with
  | Some value -> value
  | None ->
      let id, _ = var in
      error_undef id.at "value" (Var.to_string var)

let find_syntax_opt ctx ~id =
  match SEnv.find_opt id ctx.local.syntaxes with
  | Some syntax -> Some syntax
  | None -> IdHashtbl.find_opt ctx.global.syntaxes id

let find_syntax_exn ctx ~id =
  match find_syntax_opt ctx ~id with
  | Some syntax -> syntax
  | None -> error_undef id.at "type" id.it

let find_func_opt ctx ~id =
  match FIdMap.find_opt id ctx.local.functions with
  | Some func -> Some func
  | None -> IdHashtbl.find_opt ctx.global.functions id

let find_func_exn ctx ~id =
  match find_func_opt ctx ~id with
  | Some func -> func
  | None -> error_undef id.at "function" id.it

let find_rel_opt ctx ~id = IdHashtbl.find_opt ctx.global.relations id

let find_rel_exn ctx ~id =
  match find_rel_opt ctx ~id with
  | Some rel -> rel
  | None -> error_undef id.at "relation" id.it

let has_value ctx ~var = VEnv.mem var ctx.local.values

let bound_values ctx ~ids =
  IdSet.elements ids
  |> List.filter_map (fun id ->
         find_value_opt ctx ~var:(id, [])
         |> Option.map (fun value -> (id, value)))

let has_local_func ctx ~id = FIdMap.mem id ctx.local.functions

let replace_values ctx values =
  if values == ctx.local.values then ctx
  else { ctx with local = { ctx.local with values } }

let set_value ctx ~var ~value =
  replace_values ctx (VEnv.add var value ctx.local.values)

let set_values ctx ~bindings =
  let values =
    List.fold_left
      (fun values (var, value) -> VEnv.add var value values)
      ctx.local.values bindings
  in
  replace_values ctx values

let add_value_exn ctx ~var ~value =
  let id, _ = var in
  if has_value ctx ~var then error_dup id.at "value" (Var.to_string var);
  set_value ctx ~var ~value

let add_values_exn ctx ~bindings =
  let values =
    List.fold_left
      (fun values (var, value) ->
        let id, _ = var in
        if VEnv.mem var values then error_dup id.at "value" (Var.to_string var);
        VEnv.add var value values)
      ctx.local.values bindings
  in
  replace_values ctx values

let add_syntaxes_exn ctx ~bindings =
  let syntaxes =
    List.fold_left
      (fun syntaxes (id, syntax) ->
        if SEnv.mem id syntaxes || IdHashtbl.mem ctx.global.syntaxes id then
          error_dup id.at "type" id.it;
        SEnv.add id syntax syntaxes)
      ctx.local.syntaxes bindings
  in
  { ctx with local = { ctx.local with syntaxes } }

let add_func_exn ctx ~id ~func =
  if Option.is_some (find_func_opt ctx ~id) then
    error_dup id.at "function" id.it;
  let functions = FIdMap.add id func ctx.local.functions in
  { ctx with local = { ctx.local with functions } }

let for_call ctx = { ctx with local = empty_local }
let without_values ctx = replace_values ctx VEnv.empty

let resolve_targs ctx ~targs =
  match targs with
  | [] -> []
  | targs ->
      let theta =
        SEnv.fold
          (fun tid (tparams, deftyp) theta ->
            match (tparams, deftyp.it) with
            | [], Il.PlainT typ -> TIdMap.add tid typ theta
            | _ -> theta)
          ctx.local.syntaxes TIdMap.empty
      in
      Envs.Il.Typ.subst_targs theta targs

let for_optional_iteration ctx ~vars =
  let values =
    List.map
      (fun { Il.varid; iters; _ } ->
        find_value_exn ctx ~var:(varid, iters @ [ Il.Opt ]) |> Value.get_opt)
      vars
  in
  if List.for_all Option.is_some values then
    let bindings =
      List.map2
        (fun { Il.varid; iters; _ } value -> ((varid, iters), Option.get value))
        vars values
    in
    Ok (Some (set_values ctx ~bindings))
  else if List.for_all Option.is_none values then Ok None
  else fail Location.Unknown "mismatch in optionality of iterated variables"

let for_list_iteration ctx ~vars =
  let* values_batch =
    List.map
      (fun { Il.varid; iters; _ } ->
        find_value_exn ctx ~var:(varid, iters @ [ Il.List ]) |> Value.get_list)
      vars
    |> transpose_values
  in
  let ctxs =
    List.map
      (fun values ->
        let bindings =
          List.map2
            (fun { Il.varid; iters; _ } value -> ((varid, iters), value))
            vars values
        in
        set_values ctx ~bindings)
      values_batch
  in
  Ok ctxs

let expand_iteration_inputs ctx ~iter ~vars =
  match iter with
  | Il.Opt ->
      let* ctx_opt = for_optional_iteration ctx ~vars in
      Ok (Option.to_list ctx_opt)
  | Il.List -> for_list_iteration ctx ~vars

let collect_iteration_value values ~iter ~result_typ =
  match (iter, values) with
  | Il.Opt, [] -> Value.Make.opt result_typ None
  | Il.Opt, [ value ] -> Value.Make.opt result_typ (Some value)
  | Il.Opt, _ ->
      raise
        (Error
           (Location.Unknown, "an option iteration has more than one element"))
  | Il.List, _ -> Value.Make.list result_typ values

let collect_iteration_bindings ctxs ~iter ~vars =
  List.map
    (fun { Il.varid; typ; iters } ->
      let values =
        List.map (fun ctx -> find_value_exn ctx ~var:(varid, iters)) ctxs
      in
      let iters = iters @ [ iter ] in
      let typ = (Il.Typ.iterate typ iters).it in
      ((varid, iters), collect_iteration_value values ~iter ~result_typ:typ))
    vars

let emit_iteration ctx ~vars ~iter ~value =
  if Instrumentation_dispatcher.Dispatcher.has_value_handlers () then
    let ranged =
      List.map
        (fun { Il.varid; iters; _ } ->
          find_value_exn ctx ~var:(varid, iters @ [ iter ]))
        vars
    in
    let produced =
      match value.it with
      | Il.ListV values -> values
      | Il.OptV value_opt -> Option.to_list value_opt
      | _ -> []
    in
    ignore (Emit_value.combined value ~sources:(ranged @ produced))

let with_repetition_events ~at ~index ~count ~is_success ~f =
  Instrumentation_dispatcher.Dispatcher.with_enter_exit
    ~enter:(fun () -> Event.Repetition_enter { index; count; at })
    ~exit:(fun outcome ->
      let success = Option.fold ~none:false ~some:is_success outcome in
      Event.Repetition_exit { index; count; at; success })
    ~f

let with_instr_events ctx ~instr ~at ~ids ~success_and_ctx ~f =
  Instrumentation_dispatcher.Dispatcher.with_enter_exit
    ~enter:(fun () -> Event.Instr_enter { instr; at; env = local_values ctx })
    ~exit:(fun outcome ->
      let success, ctx_out =
        match outcome with
        | Some result -> success_and_ctx result
        | None -> (false, ctx)
      in
      Event.Instr_exit
        {
          instr;
          at;
          success;
          env = local_values ctx_out;
          bindings = bound_values ctx_out ~ids:(Lazy.force ids);
        })
    ~f

let iteration_outputs ctx ~at ~iterinstr:Al.{ iter; vars_input; vars_output } ~f
    =
  let* ctxs = expand_iteration_inputs ctx ~iter ~vars:vars_input in
  let count = List.length ctxs in
  let rec outputs_from index ctxs_output_rev = function
    | [] -> Ok (List.rev ctxs_output_rev)
    | ctx :: ctxs ->
        let* ctx_output =
          with_repetition_events ~at ~index ~count ~is_success:Result.is_ok
            ~f:(fun () -> f ctx)
        in
        outputs_from (index + 1) (ctx_output :: ctxs_output_rev) ctxs
  in
  let* ctxs_output = outputs_from 0 [] ctxs in
  let bindings =
    collect_iteration_bindings ctxs_output ~iter ~vars:vars_output
  in
  List.iter
    (fun (_, value) -> emit_iteration ctx ~vars:vars_input ~iter ~value)
    bindings;
  Ok bindings

let eval_iterations ctx ~at ~iterinstrs ~f =
  let iterate body iterinstr ctx =
    let* bindings = iteration_outputs ctx ~at ~iterinstr ~f:body in
    Ok (set_values ctx ~bindings)
  in
  List.fold_left iterate f iterinstrs ctx

let for_all_body_contexts ctx ~at ~iterexps ~f =
  let holds_in_repetition = function Ok holds -> holds | Error _ -> false in
  let iterate body (iter, vars) ctx =
    let* ctxs = expand_iteration_inputs ctx ~iter ~vars in
    let count = List.length ctxs in
    let rec holds_from index = function
      | [] -> Ok true
      | ctx :: ctxs -> (
          match
            with_repetition_events ~at ~index ~count
              ~is_success:holds_in_repetition ~f:(fun () -> body ctx)
          with
          | Ok true -> holds_from (index + 1) ctxs
          | stopped -> stopped)
    in
    holds_from 0 ctxs
  in
  List.fold_left iterate (fun ctx -> Ok (f ctx)) iterexps ctx

let has_determinism_checks ctx = ctx.check_determinism
let opaque_types ctx = ctx.opaque_types
let has_builtin ctx ~id = ctx.builtins.is_builtin id

let call_builtin ctx ~callback ~id ~targs ~values =
  ctx.builtins.invoke ~callback id targs values

let check_inputs_exn ctx ~kind ~id ~signature:{ tparams; typs_input } ~targs
    ~values =
  let result =
    Result.bind (Envs.Il.Typ.make_theta ~tparams ~targs) (fun theta ->
        let typs = Envs.Il.Typ.subst_typs theta typs_input in
        Value_typecheck.check_values ~opaque_types:ctx.opaque_types
          ~find_syntax_opt:(fun id -> find_syntax_opt ctx ~id)
          ~typs values)
  in
  match result with
  | Ok () -> ()
  | Result.Error message ->
      let kind =
        match kind with `Relation -> "relation" | `Function -> "function"
      in
      raise (Error (id.at, kind ^ " " ^ id.it ^ " input: " ^ message))

let check_func_inputs_exn ctx ~(id : Il.id) ~targs ~values =
  let func = find_func_exn ctx ~id in
  check_inputs_exn ctx ~kind:`Function ~id ~signature:(func_signature func)
    ~targs ~values

let check_rel_inputs_exn ctx ~id ~values =
  let rel = find_rel_exn ctx ~id in
  check_inputs_exn ctx ~kind:`Relation ~id
    ~signature:{ tparams = []; typs_input = Il.Mode.inputs rel.mode }
    ~targs:[] ~values

let memoize_func ctx ~id ~values ~f =
  Cache.with_func_cache ctx.cache (id.it, values) f

let memoize_rel ctx ~id ~values ~f =
  Cache.with_rel_cache ctx.cache (id.it, values) f
