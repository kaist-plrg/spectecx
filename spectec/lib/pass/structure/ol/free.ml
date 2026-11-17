open Ast
open Lang.Sl.Free

(* Like their counterparts in [Lang.Sl.Free], [free_instr] and [free_block]
   include names introduced by binders. *)

let rec free_instr (instr : instr) : t =
  match instr.it with
  | RelI { call; iterinstrs; block } ->
      free_relcall call + free_iterinstrs iterinstrs + free_block block
  | RelAssertI { call; iterexps; block; _ } ->
      free_relcall call + free_iterexps iterexps + free_block block
  | IfI (exp_cond, iterexps, block) ->
      free_exp exp_cond + free_iterexps iterexps + free_block block
  | CaseI (exp, cases, _) ->
      free_exp exp
      + unions
          (List.map
             (fun (guard, block) -> free_guard guard + free_block block)
             cases)
  | LetI (exp_l, exp_r, iterinstrs, block) ->
      free_exp exp_l + free_exp exp_r + free_iterinstrs iterinstrs
      + free_block block
  | ResultI exps -> free_exps exps
  | ReturnI exp -> free_exp exp
  | DebugI (exp, instr) -> free_exp exp + free_instr instr

and free_block (block : instr list) : t = unions (List.map free_instr block)
