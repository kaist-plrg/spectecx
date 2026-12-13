open Common.Annotated
module Location = Common.Location
module Il = Lang.Il
module Value = Il.Value
module Ctx = Interp_runtime.Context

let id name = name $ Location.Unknown
let var name = (id name, [])
let nat n = Value.nat (Bigint.of_int n)
let typ_nat = Il.Typ.nat $ Location.Unknown
let syntax = ([], Il.PlainT typ_nat $ Location.Unknown)
let itervar name iters : Il.var = { varid = id name; typ = typ_nat; iters }
let check name condition = if not condition then failwith name
let func body = Ctx.Defined ({ tparams = []; typs_input = [] }, body)
let rel body = Ctx.{ mode = []; body }

let check_value ?(name = "unexpected value binding") ctx key expected =
  let actual = Ctx.find_value_exn ctx ~var:key in
  check name (Value.compare actual expected = 0)

let expect_error expected f =
  match f () with
  | _ -> failwith ("expected context error: " ^ expected)
  | exception Interp_runtime.Context.Error (_, message) ->
      check ("unexpected context error: " ^ message) (message = expected)

let expect_failure expected = function
  | Result.Error [ { Common.Attempt.message; _ } ] ->
      check ("unexpected iteration failure: " ^ message) (message = expected)
  | _ -> failwith ("expected iteration failure: " ^ expected)

let make global =
  let builtins = Builtins.make [] in
  let cache =
    Interp_runtime.Cache.make
      ~is_impure_func:(fun _ -> false)
      ~is_impure_rel:(fun _ -> false)
      ~state_version:(ref 0)
  in
  let opaque_types = Opaque_types.make [] |> Result.get_ok in
  Ctx.make global ~builtins ~cache ~opaque_types ~check_determinism:false

let () =
  let definitions =
    Ctx.Global.
      [
        Syntax (id "T", syntax);
        Function (id "f", func 17);
        Relation (id "r", rel "body");
      ]
  in
  let global = Ctx.Global.of_definitions_exn definitions in
  let ctx = make global in
  check "global type" (Ctx.find_syntax_exn ctx ~id:(id "T") = syntax);
  check "global function" (Ctx.find_func_exn ctx ~id:(id "f") = func 17);
  check "global relation" (Ctx.find_rel_exn ctx ~id:(id "r") = rel "body");
  check "global function is not local"
    (not (Ctx.has_local_func ctx ~id:(id "f")));
  expect_error "function `f` was already defined" (fun () ->
      Ctx.Global.of_definitions_exn
        (definitions @ [ Function (id "f", func 18) ]));
  expect_error "function `f` was already defined" (fun () ->
      Ctx.add_func_exn ctx ~id:(id "f") ~func:(func 18));
  let ctx_bound = Ctx.add_value_exn ctx ~var:(var "x") ~value:(nat 1) in
  check "insertion preserves parent" (not (Ctx.has_value ctx ~var:(var "x")));
  let ctx_rebound = Ctx.set_value ctx_bound ~var:(var "x") ~value:(nat 2) in
  check_value ctx_bound (var "x") (nat 1);
  check_value ctx_rebound (var "x") (nat 2);
  expect_error "value `x` was already defined" (fun () ->
      Ctx.add_value_exn ctx_bound ~var:(var "x") ~value:(nat 2));
  expect_error "value `x` was already defined" (fun () ->
      Ctx.add_values_exn ctx ~bindings:[ (var "x", nat 1); (var "x", nat 2) ]);
  check "failed batch preserves parent" (not (Ctx.has_value ctx ~var:(var "x")));
  let ctx_rebound =
    Ctx.set_values ctx ~bindings:[ (var "x", nat 1); (var "x", nat 2) ]
  in
  check_value ctx_rebound (var "x") (nat 2);
  let ctx_local =
    Ctx.add_syntaxes_exn ctx_bound ~bindings:[ (id "U", syntax) ] |> fun ctx ->
    Ctx.add_func_exn ctx ~id:(id "g") ~func:(func 23)
  in
  let ctx_empty_values = Ctx.without_values ctx_local in
  check "value scope" (not (Ctx.has_value ctx_empty_values ~var:(var "x")));
  check "value scope retains types"
    (Ctx.find_syntax_exn ctx_empty_values ~id:(id "U") = syntax);
  check "value scope retains functions"
    (Ctx.find_func_exn ctx_empty_values ~id:(id "g") = func 23);
  let ctx_callee = Ctx.for_call ctx_local in
  check "call scope has no values"
    (not (Ctx.has_value ctx_callee ~var:(var "x")));
  check "call scope has no local types"
    (Ctx.find_syntax_opt ctx_callee ~id:(id "U") = None);
  check "call scope has no local functions"
    (Ctx.find_func_opt ctx_callee ~id:(id "g") = None);
  check "call scope retains globals"
    (Ctx.find_func_exn ctx_callee ~id:(id "f") = func 17);
  check_value ctx_local (var "x") (nat 1);
  let vars = [ itervar "x" []; itervar "y" [] ] in
  let optional = Value.opt typ_nat in
  let ctx_options =
    Ctx.set_values ctx_bound
      ~bindings:
        [
          ((id "x", [ Il.Opt ]), optional (Some (nat 3)));
          ((id "y", [ Il.Opt ]), optional (Some (nat 4)));
        ]
  in
  let ctx_iteration =
    match Ctx.expand_iteration_inputs ctx_options ~iter:Il.Opt ~vars with
    | Ok [ ctx ] -> ctx
    | _ -> failwith "present optional bindings"
  in
  check_value ctx_iteration (var "x") (nat 3);
  check_value ctx_iteration (var "y") (nat 4);
  check_value ctx_options (var "x") (nat 1);
  let ctx_mixed =
    Ctx.set_value ctx_options ~var:(id "y", [ Il.Opt ]) ~value:(optional None)
  in
  Ctx.expand_iteration_inputs ctx_mixed ~iter:Il.Opt ~vars
  |> expect_failure "mismatch in optionality of iterated variables";
  let ctx_absent =
    Ctx.set_value ctx_mixed ~var:(id "x", [ Il.Opt ]) ~value:(optional None)
  in
  check "absent optional bindings"
    (Ctx.expand_iteration_inputs ctx_absent ~iter:Il.Opt ~vars = Ok []);
  let ctx_nested =
    Ctx.set_value ctx
      ~var:(id "x", [ Il.Opt; Il.List ])
      ~value:
        (Value.list
           (Il.Typ.opt typ_nat $ Location.Unknown)
           [ optional (Some (nat 5)); optional None ])
  in
  let ctxs =
    Ctx.expand_iteration_inputs ctx_nested ~iter:Il.List
      ~vars:[ itervar "x" [ Il.Opt ] ]
    |> Result.get_ok
  in
  check "nested list length" (List.length ctxs = 2);
  let ctx_first =
    match
      Ctx.expand_iteration_inputs (List.hd ctxs) ~iter:Il.Opt
        ~vars:[ itervar "x" [] ]
    with
    | Ok [ ctx ] -> ctx
    | _ -> failwith "present nested optional binding"
  in
  check_value ctx_first (var "x") (nat 5);
  check "nested absence"
    (Ctx.expand_iteration_inputs (List.nth ctxs 1) ~iter:Il.Opt
       ~vars:[ itervar "x" [] ]
    = Ok []);
  check "nested binding preserves parent"
    (not (Ctx.has_value ctx_nested ~var:(id "x", [ Il.Opt ])));
  List.iter
    (fun (name, iter, input, old_output) ->
      let ctx =
        Ctx.set_values ctx_bound
          ~bindings:
            [
              ((id "x", [ iter ]), input);
              ((id "y", [ iter ]), old_output);
              (var "y", nat 99);
            ]
      in
      let iterinstr =
        Lang.Al.
          {
            iter;
            vars_input = [ itervar "x" [] ];
            vars_output = [ itervar "y" [] ];
          }
      in
      let ctx_result =
        Ctx.eval_iterations ctx ~at:Common.Location.Unknown
          ~iterinstrs:[ iterinstr ] ~f:(fun ctx ->
            let value = Ctx.find_value_exn ctx ~var:(var "x") in
            Ok (Ctx.set_value ctx ~var:(var "y") ~value))
        |> Result.get_ok
      in
      check_value
        ~name:(name ^ " output replaces its existing value")
        ctx_result
        (id "y", [ iter ])
        input;
      check_value
        ~name:(name ^ " output leaves the non-iterated variable alone")
        ctx_result (var "y") (nat 99))
    [
      ( "list",
        Il.List,
        Value.list typ_nat [ nat 1; nat 2 ],
        Value.list typ_nat [ nat 99 ] );
      ( "empty list",
        Il.List,
        Value.list typ_nat [],
        Value.list typ_nat [ nat 99 ] );
      ("option", Il.Opt, optional (Some (nat 1)), optional None);
      ("absent option", Il.Opt, optional None, optional (Some (nat 99)));
    ]
