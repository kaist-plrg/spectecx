open Common.Domain
open Common.Annotated
open Lang
open Lang.Il.Expression
open Lang.Il
open Lang.Al
open Envs.Make

(* Unification environment *)

(* One source name can have a different unified name at each input position,
   including positions within a single input. *)
module UEnv = struct
  type t = IdSet.t IdMap.t

  let empty : t = IdMap.empty

  let unified (id : Id.t) (uenv : t) : bool =
    IdMap.exists (fun _ ids_unified -> IdSet.mem id ids_unified) uenv

  let unified_ids (id_original : Id.t) (uenv : t) : IdSet.t =
    IdMap.find_opt id_original uenv |> Option.value ~default:IdSet.empty

  let add (id_original : Id.t) (id_unified : Id.t) (uenv : t) : t =
    IdMap.add id_original
      (IdSet.add id_unified (unified_ids id_original uenv))
      uenv

  let union (uenv_a : t) (uenv_b : t) : t =
    IdMap.union
      (fun _ ids_unified_a ids_unified_b ->
        Some (IdSet.union ids_unified_a ids_unified_b))
      uenv_a uenv_b
end

(* Populating expression templates *)

let rec populate_exp_template (uenv : UEnv.t) (exp_template : exp) (exp : exp) :
    instr list =
  let populate_exp_template_unequal () =
    match (exp_template.it, exp.it) with
    | VarE id_template, _ when UEnv.unified id_template uenv ->
        let instr = LetI (exp, exp_template) $$ (exp.at, Input_sidecondition) in
        [ instr ]
    | TupleE exps_template, TupleE exps ->
        populate_exps_templates uenv exps_template exps
    | CaseE notexp_template, CaseE notexp
      when Il.Mixfix.eq_mixop notexp_template notexp ->
        populate_exps_templates uenv
          (Il.Mixfix.args notexp_template)
          (Il.Mixfix.args notexp)
    | StrE expfields_template, StrE expfields ->
        let exps_template = List.map snd expfields_template in
        let exps = List.map snd expfields in
        populate_exps_templates uenv exps_template exps
    | ( IterE (exp_template, (iter_template, vars_template)),
        IterE (exp, (iter, vars)) )
      when Il.Eq.eq_iter iter_template iter ->
        let iterinstr =
          let vars_output =
            List.filter
              (fun var -> not (List.exists (Il.Eq.eq_var var) vars_template))
              vars
          in
          { iter = iter_template; vars_input = vars_template; vars_output }
        in
        let instr = LetI (exp, exp_template) $$ (exp.at, Input_sidecondition) in
        let instr = IterI (instr, iterinstr) $$ (exp.at, Input_sidecondition) in
        [ instr ]
    | _ ->
        Format.asprintf "cannot populate anti-unified expressions %s and %s"
          (Il.Print.string_of_exp exp_template)
          (Il.Print.string_of_exp exp)
        |> failwith
  in
  if Il.Eq.eq_exp exp_template exp then [] else populate_exp_template_unequal ()

and populate_exps_templates (uenv : UEnv.t) (exps_template : exp list)
    (exps : exp list) : instr list =
  List.fold_left2
    (fun instrs exp_template exp ->
      instrs @ populate_exp_template uenv exp_template exp)
    [] exps_template exps

(* Anti-unification of expressions *)

let rec antiunify_exp (frees : IdSet.t) (uenv : UEnv.t) (exp_template : exp)
    (exp : exp) : IdSet.t * UEnv.t * exp =
  let antiunify_exp_unequal () =
    let at, note = (exp_template.at, exp_template.note) in
    match (exp_template.it, exp.it) with
    | VarE id_template, _ when UEnv.unified id_template uenv ->
        (frees, uenv, exp_template)
    | VarE id_template, _ ->
        let id_fresh = Il.Fresh.fresh_id frees id_template in
        let frees = IdSet.add id_fresh frees in
        let uenv = UEnv.add id_template id_fresh uenv in
        let exp_template = VarE id_fresh $$ (at, note) in
        (frees, uenv, exp_template)
    | _, VarE id ->
        let id_fresh = Il.Fresh.fresh_id frees id in
        let frees = IdSet.add id_fresh frees in
        let uenv = UEnv.add id id_fresh uenv in
        let exp_template = VarE id_fresh $$ (at, note) in
        (frees, uenv, exp_template)
    | TupleE exps_template, TupleE exps ->
        let frees, uenv, exps_template =
          antiunify_exps frees uenv exps_template exps
        in
        let exp_template = TupleE exps_template $$ (at, note) in
        (frees, uenv, exp_template)
    | CaseE notexp_template, CaseE notexp
      when Il.Mixfix.eq_mixop notexp_template notexp ->
        let exps_template = Il.Mixfix.args notexp_template in
        let exps = Il.Mixfix.args notexp in
        let frees, uenv, exps_template =
          antiunify_exps frees uenv exps_template exps
        in
        let mixop = Il.Mixfix.to_mixop notexp_template in
        let exp_template =
          CaseE (Il.Mixfix.fill mixop exps_template) $$ (at, note)
        in
        (frees, uenv, exp_template)
    | StrE expfields_template, StrE expfields ->
        let atoms_template, exps_template = List.split expfields_template in
        let atoms, exps = List.split expfields in
        if not (Il.Eq.eq_atoms atoms_template atoms) then
          Format.asprintf "cannot anti-unify expressions %s and %s"
            (Il.Print.string_of_exp exp_template)
            (Il.Print.string_of_exp exp)
          |> failwith;
        let frees, uenv, exps_template =
          antiunify_exps frees uenv exps_template exps
        in
        let expfields_template = List.combine atoms_template exps_template in
        let exp_template = StrE expfields_template $$ (at, note) in
        (frees, uenv, exp_template)
    | ( IterE (exp_template, (iter_template, vars_template)),
        IterE (exp, (iter, vars)) )
      when Il.Eq.eq_iter iter_template iter ->
        let frees, uenv, exp_template =
          antiunify_exp frees uenv exp_template exp
        in
        let vars_body = Il.Free_vars.free_exp exp_template in
        let vars_template =
          vars_template @ vars
          |> List.concat_map (fun (var : var) ->
                 UEnv.unified_ids var.varid uenv
                 |> IdSet.add var.varid |> IdSet.elements
                 |> List.map (fun varid -> { var with varid }))
          (* Keep variables that occur free in the template body with the
             same name and iteration dimensions. *)
          |> List.filter (fun var -> Il.Var.Set.mem var vars_body)
          |> List.fold_left
               (fun vars_template var ->
                 if List.exists (Il.Eq.eq_var var) vars_template then
                   vars_template
                 else vars_template @ [ var ])
               []
        in
        let exp_template =
          IterE (exp_template, (iter_template, vars_template)) $$ (at, note)
        in
        (frees, uenv, exp_template)
    | _ ->
        Format.asprintf "cannot anti-unify expressions %s and %s"
          (Il.Print.string_of_exp exp_template)
          (Il.Print.string_of_exp exp)
        |> failwith
  in
  if Il.Eq.eq_exp exp_template exp then (frees, uenv, exp_template)
  else antiunify_exp_unequal ()

and antiunify_exps (frees : IdSet.t) (uenv : UEnv.t) (exps_template : exp list)
    (exps : exp list) : IdSet.t * UEnv.t * exp list =
  List.fold_left2
    (fun (frees, uenv, exps_template) exp_template exp ->
      let frees, uenv, exp_template =
        antiunify_exp frees uenv exp_template exp
      in
      (frees, uenv, exps_template @ [ exp_template ]))
    (frees, uenv, []) exps_template exps

let antiunify_exp_group (frees : IdSet.t) (exps : exp list) :
    IdSet.t * UEnv.t * exp =
  let exp_template, exps = (List.hd exps, List.tl exps) in
  List.fold_left
    (fun (frees, uenv, exp_template) exp ->
      antiunify_exp frees uenv exp_template exp)
    (frees, UEnv.empty, exp_template)
    exps

let antiunify_exps_group (frees : IdSet.t) (exps_group : exp list list) :
    UEnv.t * exp list =
  match exps_group with
  | [] -> (UEnv.empty, [])
  | _ ->
      let exps_batch =
        let width = exps_group |> List.hd |> List.length in
        let height = List.length exps_group in
        List.init width (fun j ->
            List.init height (fun i -> List.nth (List.nth exps_group i) j))
      in
      let _, uenv_acc, exps_template =
        List.fold_left
          (fun (frees, uenv_acc, exps_template) exp_batch ->
            let frees, uenv, exp_template =
              antiunify_exp_group frees exp_batch
            in
            let uenv_acc = UEnv.union uenv_acc uenv in
            (frees, uenv_acc, exps_template @ [ exp_template ]))
          (frees, UEnv.empty, []) exps_batch
      in
      (uenv_acc, exps_template)

(* Populating argument templates *)

let rec populate_arg_template (uenv : UEnv.t) (arg_template : arg) (arg : arg) :
    instr list =
  match (arg_template.it, arg.it) with
  | ExpA exp_template, ExpA exp -> populate_exp_template uenv exp_template exp
  | DefA id_template, DefA id when Il.Eq.eq_id id_template id -> []
  | _ ->
      Format.asprintf "cannot populate anti-unified arguments %s and %s"
        (Il.Print.string_of_arg arg_template)
        (Il.Print.string_of_arg arg)
      |> failwith

and populate_args_templates (uenv : UEnv.t) (args_template : arg list)
    (args : arg list) : instr list =
  List.fold_left2
    (fun instrs arg_template arg ->
      instrs @ populate_arg_template uenv arg_template arg)
    [] args_template args

(* Anti-unification of arguments *)

let antiunify_arg (frees : IdSet.t) (uenv : UEnv.t) (arg_template : arg)
    (arg : arg) : IdSet.t * UEnv.t * arg =
  match (arg_template.it, arg.it) with
  | ExpA exp_template, ExpA exp ->
      let frees, uenv, exp_template =
        antiunify_exp frees uenv exp_template exp
      in
      let arg_template = ExpA exp_template $ arg_template.at in
      (frees, uenv, arg_template)
  | DefA id_template, DefA id when Il.Eq.eq_id id_template id ->
      (frees, uenv, arg_template)
  | _ -> assert false

let antiunify_arg_group (frees : IdSet.t) (args : arg list) :
    IdSet.t * UEnv.t * arg =
  let arg_template, args = (List.hd args, List.tl args) in
  List.fold_left
    (fun (frees, uenv, arg_template) arg ->
      antiunify_arg frees uenv arg_template arg)
    (frees, UEnv.empty, arg_template)
    args

let antiunify_args_group (frees : IdSet.t) (args_group : arg list list) :
    UEnv.t * arg list =
  match args_group with
  | [] -> (UEnv.empty, [])
  | _ ->
      let args_batch =
        let width = args_group |> List.hd |> List.length in
        let height = List.length args_group in
        List.init width (fun j ->
            List.init height (fun i -> List.nth (List.nth args_group i) j))
      in
      let _, uenv_acc, args_template =
        List.fold_left
          (fun (frees, uenv_acc, args_template) arg_batch ->
            let frees, uenv, arg_template =
              antiunify_arg_group frees arg_batch
            in
            let uenv_acc = UEnv.union uenv_acc uenv in
            (frees, uenv_acc, args_template @ [ arg_template ]))
          (frees, UEnv.empty, []) args_batch
      in
      (uenv_acc, args_template)

(* Anti-unification of rules *)

let antiunify_rules (reltyp : Il.reltyp') (rules : rule list) :
    exp list * (instr list * exp list) list =
  let exps_input_group, exps_output_group, instrs_group, frees =
    List.fold_left
      (fun (exps_input_group, exps_output_group, instrs_group, frees) rule ->
        let { concl; instrs; _ } = rule.it in
        let exps_input, exps_output =
          Il.Mode.partition reltyp (Il.Mixfix.args concl)
        in
        let exps_input_group = exps_input_group @ [ exps_input ] in
        let exps_output_group = exps_output_group @ [ exps_output ] in
        let instrs_group = instrs_group @ [ instrs ] in
        let frees = rule |> Al.Free.free_rule |> IdSet.union frees in
        (exps_input_group, exps_output_group, instrs_group, frees))
      ([], [], [], IdSet.empty) rules
  in
  let uenv, exps_input_template = antiunify_exps_group frees exps_input_group in
  let instrs_group =
    List.map2
      (fun exps_input instrs ->
        let instrs_template =
          populate_exps_templates uenv exps_input_template exps_input
        in
        instrs_template @ instrs)
      exps_input_group instrs_group
  in
  let paths = List.combine instrs_group exps_output_group in
  (exps_input_template, paths)

(* Anti-unification of clauses *)

let antiunify_clauses (clauses : clause list) :
    arg list * (instr list * exp) list =
  let args_input_group, exp_output_group, instrs_group, frees =
    List.fold_left
      (fun (args_input_group, exp_output_group, instrs_group, frees) clause ->
        let { args = args_input; body = exp_output; instrs } = clause.it in
        let args_input_group = args_input_group @ [ args_input ] in
        let exp_output_group = exp_output_group @ [ exp_output ] in
        let instrs_group = instrs_group @ [ instrs ] in
        let frees = clause |> Al.Free.free_clause |> IdSet.union frees in
        (args_input_group, exp_output_group, instrs_group, frees))
      ([], [], [], IdSet.empty) clauses
  in
  let uenv, args_input_template = antiunify_args_group frees args_input_group in
  let instrs_group =
    List.map2
      (fun args_input instrs ->
        let instrs_template =
          populate_args_templates uenv args_input_template args_input
        in
        instrs_template @ instrs)
      args_input_group instrs_group
  in
  let paths = List.combine instrs_group exp_output_group in
  (args_input_template, paths)
