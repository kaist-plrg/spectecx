open Il.Print
open Types
open Common.Annotated

(* Iterations *)

let string_of_iterinstr { iter; vars_input; vars_output } =
  string_of_iteration iter ~vars_input ~vars_output

let string_of_iterinstrs iterinstrs =
  iterinstrs |> List.map string_of_iterinstr |> String.concat ""

(* Rules *)

let rec string_of_rule ?(locations = false) rule =
  let { ruleid; concl; instrs } = rule.it in
  string_of_location_line ~locations ~indent:"   " rule.at
  ^ string_of_rule_header (string_of_ruleid ruleid)
  ^ ": " ^ string_of_notexp concl ^ string_of_instrs instrs

and string_of_rules ~locations rules =
  String.concat ""
    (List.map (fun rule -> "\n\n   " ^ string_of_rule ~locations rule) rules)

(* Clause *)

and string_of_clause ?(locations = false) idx clause =
  let { args; body; instrs } = clause.it in
  string_of_location_line ~locations ~indent:"   " clause.at
  ^ string_of_clause_header idx
  ^ string_of_args args ^ " = " ^ string_of_exp body ^ string_of_instrs instrs

and string_of_clauses ~locations clauses =
  String.concat ""
    (* The algo pass drops clauses only on error, so each printed list position
       equals its EL clause number on a successful run. *)
    (List.mapi
       (fun idx clause -> "\n\n   " ^ string_of_clause ~locations idx clause)
       clauses)

(* Instructions *)

and string_of_instr instr =
  match instr.it with
  | RelI call -> "rel " ^ string_of_relcall call
  | RelAssertI { call; expect } -> string_of_relassert call ~expect
  | IfI { cond; _ } -> "if " ^ string_of_exp cond
  | OtherwiseI -> "otherwise"
  | LetI (exp_l, exp_r) ->
      "let " ^ string_of_exp exp_l ^ " = " ^ string_of_exp exp_r
  | IterI (({ it = IterI _; _ } as instr), iterinstr) ->
      string_of_instr instr ^ string_of_iterinstr iterinstr
  | IterI (instr, iterinstr) ->
      "(" ^ string_of_instr instr ^ ")" ^ string_of_iterinstr iterinstr
  | DebugI exp -> "debug " ^ string_of_exp exp

and string_of_instrs instrs =
  String.concat ""
    (List.map (fun instr -> "\n      " ^ string_of_instr instr) instrs)

(* Definitions *)

let rec string_of_def ?(locations = false) def =
  string_of_location_line ~locations ~indent:"" def.at
  ^
  match def.it with
  | TypD { synid; tparams; deftyp } ->
      string_of_typ_def ~string_of_deftyp (synid, tparams, deftyp)
  | RelD { relid; reltyp; rules } ->
      "relation " ^ string_of_relid relid ^ ": " ^ string_of_reltyp reltyp
      ^ string_of_rules ~locations rules
  | BuiltinDecD { defid; tparams; params; typ; _ } ->
      "builtin dec " ^ string_of_defid defid ^ string_of_tparams tparams
      ^ string_of_params params ^ " : " ^ string_of_typ typ
  | DecD { defid; tparams; params; typ; clauses } ->
      "dec " ^ string_of_defid defid ^ string_of_tparams tparams
      ^ string_of_params params ^ " : " ^ string_of_typ typ
      ^ string_of_clauses ~locations clauses

and string_of_defs ?(locations = false) defs =
  String.concat "\n\n" (List.map (string_of_def ~locations) defs)

(* Spec *)

let string_of_spec ?(locations = false) spec = string_of_defs ~locations spec
