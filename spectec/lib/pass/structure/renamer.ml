open Common.Domain
open Common.Annotated
module Il = Lang.Il
open Il.Expression
open Ol.Ast
open Envs.Make
module RTEnv = Envs.RTEnv

(* Helper for renaming identifiers in expressions and instructions. *)

module Rename = MakeIdMap (Id)

type t = Rename.t

let rename_var (rename : t) (var : Il.var) : Il.var =
  match Rename.find_opt var.Il.varid rename with
  | Some id_renamed -> { var with Il.varid = id_renamed }
  | None -> var

let rename_iterexp (rename : t) (iterexp : iterexp) : iterexp =
  let iter, vars = iterexp in
  (iter, List.map (rename_var rename) vars)

let rename_iterexps (rename : t) (iterexps : iterexp list) : iterexp list =
  List.map (rename_iterexp rename) iterexps

let rename_iterinstr ~(rename_uses : t) ~(rename_binders : t)
    (iterinstr : iterinstr) : iterinstr =
  {
    iterinstr with
    vars_input = List.map (rename_var rename_uses) iterinstr.vars_input;
    vars_output = List.map (rename_var rename_binders) iterinstr.vars_output;
  }

let rename_iterinstrs (rename : t) (iterinstrs : iterinstr list) :
    iterinstr list =
  List.map
    (rename_iterinstr ~rename_uses:rename ~rename_binders:rename)
    iterinstrs

(* The renamer gives a binder a fresh name if a renamed use would refer
   to that binder. *)
let freshen_binders (rename : t) ~(ids_bound : IdSet.t) ~(block : instr list) :
    t =
  let ids_renamed = rename |> Rename.values |> IdSet.of_list in
  let ids_avoid =
    ids_bound
    |> IdSet.union (Ol.Free.free_block block)
    |> IdSet.union (Rename.dom rename)
    |> IdSet.union ids_renamed
  in
  IdSet.fold
    (fun id (freshen, ids_avoid) ->
      let id_fresh = Il.Fresh.fresh_id ids_avoid id in
      (Rename.add id id_fresh freshen, IdSet.add id_fresh ids_avoid))
    (IdSet.inter ids_bound ids_renamed)
    (Rename.empty, ids_avoid)
  |> fst

type binding_renames = { rename_binders : t; rename_block : t }

(* For a let or call's block, the renamer skips entries in [rename] for
   names the binding introduces. *)
let renames_for_binding (rename : t) ~(ids_bound : IdSet.t)
    ~(block : instr list) : binding_renames =
  let rename_unbound =
    Rename.filter (fun id _ -> not (IdSet.mem id ids_bound)) rename
  in
  let rename_binders = freshen_binders rename_unbound ~ids_bound ~block in
  { rename_binders; rename_block = Rename.extend rename_unbound rename_binders }

let rec rename_exp (rename : t) (exp : exp) : exp =
  let at, note = (exp.at, exp.note) in
  match exp.it with
  | BoolE _ | NumE _ | TextE _ -> exp
  | VarE id when Rename.mem id rename ->
      let id_renamed = Rename.find id rename in
      VarE id_renamed $$ (at, note)
  | VarE _ -> exp
  | UnE (unop, optyp, exp) ->
      let exp = rename_exp rename exp in
      UnE (unop, optyp, exp) $$ (at, note)
  | BinE (binop, optyp, exp_l, exp_r) ->
      let exp_l = rename_exp rename exp_l in
      let exp_r = rename_exp rename exp_r in
      BinE (binop, optyp, exp_l, exp_r) $$ (at, note)
  | CmpE (cmpop, optyp, exp_l, exp_r) ->
      let exp_l = rename_exp rename exp_l in
      let exp_r = rename_exp rename exp_r in
      CmpE (cmpop, optyp, exp_l, exp_r) $$ (at, note)
  | UpCastE (typ, exp) ->
      let exp = rename_exp rename exp in
      UpCastE (typ, exp) $$ (at, note)
  | DownCastE (typ, exp) ->
      let exp = rename_exp rename exp in
      DownCastE (typ, exp) $$ (at, note)
  | SubE (exp, typ) ->
      let exp = rename_exp rename exp in
      SubE (exp, typ) $$ (at, note)
  | MatchE (exp, pattern) ->
      let exp = rename_exp rename exp in
      MatchE (exp, pattern) $$ (at, note)
  | TupleE exps ->
      let exps = List.map (rename_exp rename) exps in
      TupleE exps $$ (at, note)
  | CaseE notexp ->
      let notexp = Il.Mixfix.map (rename_exp rename) notexp in
      CaseE notexp $$ (at, note)
  | StrE expfields ->
      let atoms, exps = List.split expfields in
      let exps = List.map (rename_exp rename) exps in
      let expfields = List.combine atoms exps in
      StrE expfields $$ (at, note)
  | OptE exp_opt ->
      let exp_opt = Option.map (rename_exp rename) exp_opt in
      OptE exp_opt $$ (at, note)
  | ListE exps ->
      let exps = List.map (rename_exp rename) exps in
      ListE exps $$ (at, note)
  | ConsE (exp_h, exp_t) ->
      let exp_h = rename_exp rename exp_h in
      let exp_t = rename_exp rename exp_t in
      ConsE (exp_h, exp_t) $$ (at, note)
  | CatE (exp_l, exp_r) ->
      let exp_l = rename_exp rename exp_l in
      let exp_r = rename_exp rename exp_r in
      CatE (exp_l, exp_r) $$ (at, note)
  | MemE (exp_e, exp_s) ->
      let exp_e = rename_exp rename exp_e in
      let exp_s = rename_exp rename exp_s in
      MemE (exp_e, exp_s) $$ (at, note)
  | LenE exp ->
      let exp = rename_exp rename exp in
      LenE exp $$ (at, note)
  | DotE (exp, atom) ->
      let exp = rename_exp rename exp in
      DotE (exp, atom) $$ (at, note)
  | IdxE (exp_b, exp_i) ->
      let exp_b = rename_exp rename exp_b in
      let exp_i = rename_exp rename exp_i in
      IdxE (exp_b, exp_i) $$ (at, note)
  | SliceE (exp_b, exp_l, exp_h) ->
      let exp_b = rename_exp rename exp_b in
      let exp_l = rename_exp rename exp_l in
      let exp_h = rename_exp rename exp_h in
      SliceE (exp_b, exp_l, exp_h) $$ (at, note)
  | UpdE (exp_b, path, exp_f) ->
      let exp_b = rename_exp rename exp_b in
      let path = rename_path rename path in
      let exp_f = rename_exp rename exp_f in
      UpdE (exp_b, path, exp_f) $$ (at, note)
  | CallE (id, targs, args) ->
      let args = List.map (rename_arg rename) args in
      CallE (id, targs, args) $$ (at, note)
  | IterE (exp, iterexp) ->
      let exp = rename_exp rename exp in
      let iterexp = rename_iterexp rename iterexp in
      IterE (exp, iterexp) $$ (at, note)

and rename_path (rename : t) (path : path) : path =
  let at, note = (path.at, path.note) in
  match path.it with
  | RootP -> path
  | IdxP (path, exp) ->
      let path = rename_path rename path in
      let exp = rename_exp rename exp in
      IdxP (path, exp) $$ (at, note)
  | SliceP (path, exp_l, exp_h) ->
      let path = rename_path rename path in
      let exp_l = rename_exp rename exp_l in
      let exp_h = rename_exp rename exp_h in
      SliceP (path, exp_l, exp_h) $$ (at, note)
  | DotP (path, atom) ->
      let path = rename_path rename path in
      DotP (path, atom) $$ (at, note)

and rename_arg (rename : t) (arg : arg) : arg =
  let at = arg.at in
  match arg.it with
  | ExpA exp ->
      let exp = rename_exp rename exp in
      ExpA exp $ at
  | DefA _ -> arg

and rename_case ~(rtenv : RTEnv.t) (rename : t) (case : case) : case =
  let guard, instrs = case in
  let guard = rename_guard rename guard in
  let instrs = rename_instrs ~rtenv rename instrs in
  (guard, instrs)

and rename_guard (rename : t) (guard : guard) : guard =
  match guard with
  | BoolG _ -> guard
  | CmpG (cmpop, optyp, exp) ->
      let exp = rename_exp rename exp in
      CmpG (cmpop, optyp, exp)
  | SubG _ | MatchG _ -> guard
  | MemG exp ->
      let exp = rename_exp rename exp in
      MemG exp

and rename_instr ~(rtenv : RTEnv.t) (rename : t) (instr : instr) : instr =
  let at = instr.at in
  match instr.it with
  | RelI { call; iterinstrs; block } ->
      let reltyp = RTEnv.find call.relid rtenv in
      let exps_input, exps_output =
        Il.Mode.partition reltyp.it (Il.Mixfix.args call.notexp)
      in
      let exps_input = List.map (rename_exp rename) exps_input in
      let { rename_binders; rename_block } =
        renames_for_binding rename
          ~ids_bound:(Il.Free.free_exps exps_output)
          ~block
      in
      let exps_output = List.map (rename_exp rename_binders) exps_output in
      let notexp =
        Il.Mode.interleave reltyp.it ~ins:exps_input ~outs:exps_output
        |> Il.Mixfix.fill (Il.Mixfix.to_mixop call.notexp)
      in
      let iterinstrs =
        List.map
          (rename_iterinstr ~rename_uses:rename ~rename_binders)
          iterinstrs
      in
      let block = rename_instrs ~rtenv rename_block block in
      RelI { call = { relid = call.relid; notexp }; iterinstrs; block } $ at
  | RelAssertI { call; expect; iterexps; block } ->
      let notexp = Il.Mixfix.map (rename_exp rename) call.notexp in
      let iterexps = rename_iterexps rename iterexps in
      let block = rename_instrs ~rtenv rename block in
      RelAssertI
        { call = { relid = call.relid; notexp }; expect; iterexps; block }
      $ at
  | IfI (exp_cond, iterexps, instrs_then) ->
      let exp_cond = rename_exp rename exp_cond in
      let iterexps = rename_iterexps rename iterexps in
      let instrs_then = rename_instrs ~rtenv rename instrs_then in
      IfI (exp_cond, iterexps, instrs_then) $ at
  | CaseI (exp, cases, total) ->
      let exp = rename_exp rename exp in
      let cases = List.map (rename_case ~rtenv rename) cases in
      CaseI (exp, cases, total) $ at
  | LetI (exp_l, exp_r, iterinstrs, block) ->
      let exp_r = rename_exp rename exp_r in
      let { rename_binders; rename_block } =
        renames_for_binding rename ~ids_bound:(Il.Free.free_exp exp_l) ~block
      in
      let exp_l = rename_exp rename_binders exp_l in
      let iterinstrs =
        List.map
          (rename_iterinstr ~rename_uses:rename ~rename_binders)
          iterinstrs
      in
      let block = rename_instrs ~rtenv rename_block block in
      LetI (exp_l, exp_r, iterinstrs, block) $ at
  | ResultI exps ->
      let exps = List.map (rename_exp rename) exps in
      ResultI exps $ at
  | ReturnI exp ->
      let exp = rename_exp rename exp in
      ReturnI exp $ at
  | DebugI (exp, instr_body) ->
      let exp = rename_exp rename exp in
      let instr_body = rename_instr ~rtenv rename instr_body in
      DebugI (exp, instr_body) $ at

and rename_instrs ~(rtenv : RTEnv.t) (rename : t) (instrs : instr list) :
    instr list =
  List.map (rename_instr ~rtenv rename) instrs
