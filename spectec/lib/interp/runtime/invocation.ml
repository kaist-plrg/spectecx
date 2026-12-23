open Common.Annotated
module Il = Lang.Il
module Value = Il.Value
module Event = Instrumentation_api.Event
module Dispatcher = Instrumentation_dispatcher.Dispatcher

let error at message = raise (Context.Error (at, message))

let unwrap_builtin (result : 'a Builtins.result) : 'a =
  match result with
  | Ok value -> value
  | Error err ->
      let at, message = Builtins.Error.location_and_message err in
      error at message

let is_success = function Some (Ok _) -> true | Some (Error _) | None -> false

let with_clause_events ctx ~(id : Il.id) ~clause_idx ~f =
  Dispatcher.with_enter_exit
    ~enter:(fun () ->
      Event.Clause_enter
        { id = id.it; clause_idx; at = id.at; env = Context.local_values ctx })
    ~exit:(fun outcome ->
      Event.Clause_exit
        { id = id.it; clause_idx; at = id.at; success = is_success outcome })
    ~f

let with_rule_events ctx ~(id : Il.id) ~rule_id ~f =
  Dispatcher.with_enter_exit
    ~enter:(fun () ->
      Event.Rule_enter
        { id = id.it; rule_id; at = id.at; env = Context.local_values ctx })
    ~exit:(fun outcome ->
      Event.Rule_exit
        { id = id.it; rule_id; at = id.at; success = is_success outcome })
    ~f

let has_function_arguments values =
  List.exists
    (fun (value : Value.t) ->
      match value.it with Il.FuncV _ -> true | _ -> false)
    values

let bind_type_arguments callee ~(id : Il.id) ~tparams ~targs =
  if List.length targs <> List.length tparams then
    error id.at "arity mismatch in type arguments";
  let bindings =
    List.map2
      (fun tparam (targ : Il.targ) -> (tparam, ([], Il.PlainT targ $ targ.at)))
      tparams targs
  in
  Context.add_syntaxes_exn callee ~bindings

let rec invoke_func ctx ~(id : Il.id) ~targs ~values ~eval_body ~get_exn =
  let invoke () =
    let func =
      match Context.find_func_opt ctx ~id with
      | Some func -> func
      | None when Context.has_builtin ctx ~id ->
          error id.at
            (Printf.sprintf "builtin $%s is invoked without a spec declaration"
               id.it)
      | None -> Context.find_func_exn ctx ~id
    in
    match func with
    | Context.Builtin ({ tparams; _ }, typ_result) ->
        if not (Context.has_builtin ctx ~id) then
          error id.at
            (Printf.sprintf
               "builtin $%s is declared in the spec but not implemented" id.it);
        Ok
          (invoke_builtin ctx ~id ~targs ~values ~tparams ~typ_result ~eval_body
             ~get_exn)
    | Context.Defined ({ tparams; _ }, body) ->
        let callee =
          bind_type_arguments (Context.for_call ctx) ~id ~tparams ~targs
        in
        eval_body ~caller:ctx ~callee ~id ~values body
  in
  let invoke_and_report () =
    let result, cached =
      (* Cache keys omit type arguments and local function definitions. *)
      if
        targs <> []
        || Context.has_local_func ctx ~id
        || has_function_arguments values
      then (invoke (), false)
      else Context.memoize_func ctx ~id ~values ~f:invoke
    in
    (match result with
    | Ok value ->
        Emit_value.invoked ~callee:(Func id.it) ~inputs:values
          ~outputs:[ value ] ~cached
    | Error _ -> ());
    result
  in
  Dispatcher.with_enter_exit
    ~enter:(fun () ->
      Event.Func_enter { id = id.it; at = id.at; inputs = values })
    ~exit:(fun outcome ->
      let output =
        match outcome with Some (Ok value) -> Some value | _ -> None
      in
      Event.Func_exit { id = id.it; at = id.at; output })
    ~f:invoke_and_report

and invoke_builtin ctx ~(id : Il.id) ~targs ~values ~tparams ~typ_result
    ~eval_body ~get_exn =
  let value =
    Context.call_builtin ctx
      ~callback:(callback ctx ~eval_body ~get_exn)
      ~id ~targs ~values
    |> unwrap_builtin
  in
  match
    Builtins.check_result ~opaque_types:(Context.opaque_types ctx)
      ~find_syntax_opt:(fun id -> Context.find_syntax_opt ctx ~id)
      ~tparams ~typ_result ~targs value
  with
  | Ok () -> value
  | Error message -> error id.at ("builtin $" ^ id.it ^ " result: " ^ message)

and callback ctx ~eval_body ~get_exn : Builtins.Callback.t =
 fun id targs values ->
  let ctx = Context.for_call ctx in
  Context.check_func_inputs_exn ctx ~id ~targs ~values;
  invoke_func ctx ~id ~targs ~values ~eval_body ~get_exn |> get_exn

let invoke_rel ctx ~(id : Il.id) ~values ~eval_body =
  let rel = Context.find_rel_exn ctx ~id in
  let invoke () = eval_body ~callee:(Context.for_call ctx) ~id ~values rel in
  let invoke_and_report () =
    let result, cached = Context.memoize_rel ctx ~id ~values ~f:invoke in
    (match result with
    | Ok outputs ->
        Emit_value.invoked ~callee:(Rel id.it) ~inputs:values ~outputs ~cached
    | Error _ -> ());
    result
  in
  Dispatcher.with_enter_exit
    ~enter:(fun () ->
      Event.Rel_enter { id = id.it; at = id.at; inputs = values })
    ~exit:(fun outcome ->
      let outs =
        match outcome with
        | Some (Ok outputs) -> List.map Option.some outputs
        | Some (Error _) | None ->
            List.map (fun () -> None) (Il.Mode.outputs rel.mode)
      in
      let conclusion = Il.Mode.fill rel.mode ~ins:values ~outs in
      Event.Rel_exit
        { id = id.it; at = id.at; success = is_success outcome; conclusion })
    ~f:invoke_and_report
