open Common.Annotated
open Common.Print
open Types

(* Numbers *)

let string_of_num num = Il.Print.string_of_num num

(* Texts *)

let string_of_text text = Il.Print.string_of_text text

(* Identifiers *)

let string_of_varid varid = Il.Print.string_of_varid varid
let string_of_typid typid = Il.Print.string_of_typid typid
let string_of_relid relid = Il.Print.string_of_relid relid
let string_of_ruleid ruleid = Il.Print.string_of_ruleid ruleid
let string_of_defid defid = Il.Print.string_of_defid defid

(* Atoms *)

let string_of_atom atom = Il.Print.string_of_atom atom
let string_of_atoms atoms = atoms |> List.map string_of_atom |> String.concat ""

(* Mixfix operators *)

let string_of_mixop mixop = Il.Print.string_of_mixop mixop

(* Iterators *)

let string_of_iter iter = Il.Print.string_of_iter iter

(* Variables *)

let string_of_var var = Il.Print.string_of_var var

(* Types *)

let string_of_typ typ = Il.Print.string_of_typ typ
let string_of_typs sep typs = Il.Print.string_of_typs sep typs
let string_of_nottyp nottyp = Il.Print.string_of_nottyp nottyp
let string_of_typfield typfield = Il.Print.string_of_typfield typfield

let string_of_typfields sep typfields =
  Il.Print.string_of_typfields sep typfields

let string_of_typcase (typcase : Il.typcase) = string_of_nottyp typcase.notation

let string_of_typcases sep typcases =
  String.concat sep (List.map string_of_typcase typcases)

let string_of_deftyp deftyp =
  Il.Print.string_of_deftyp ~string_of_typcase deftyp

(* Values *)

let string_of_vid vid = "@" ^ string_of_int vid

let string_of_value ?(short = false) ?(level = 0) value =
  Il.Print.string_of_value ~short ~level value

(* Operators *)

let string_of_unop unop = Il.Print.string_of_unop unop
let string_of_binop binop = Il.Print.string_of_binop binop
let string_of_cmpop cmpop = Il.Print.string_of_cmpop cmpop

(* Expressions *)

let string_of_exp exp = Il.Print.string_of_exp exp
let string_of_nested_exp exp = Il.Print.string_of_nested_exp exp
let string_of_exps sep exps = Il.Print.string_of_exps sep exps
let string_of_notexp notexp = Il.Print.string_of_notexp notexp
let string_of_iterexp iterexp = Il.Print.string_of_iterexp iterexp
let string_of_iterexps iterexps = Il.Print.string_of_iterexps iterexps
let string_of_iterinstr iterinstr = Al.Print.string_of_iterinstr iterinstr
let string_of_iterinstrs iterinstrs = Al.Print.string_of_iterinstrs iterinstrs

(* Patterns *)

let string_of_pattern pattern = Il.Print.string_of_pattern pattern

(* Paths *)

let string_of_path path = Il.Print.string_of_path path

(* Parameters *)

let string_of_param param = Il.Print.string_of_param param
let string_of_params params = Il.Print.string_of_params params

(* Type parameters *)

let string_of_tparam tparam = Il.Print.string_of_tparam tparam
let string_of_tparams tparams = Il.Print.string_of_tparams tparams

(* Arguments *)

let string_of_arg arg = Il.Print.string_of_arg arg
let string_of_args args = Il.Print.string_of_args args

(* Type arguments *)

let string_of_targ targ = Il.Print.string_of_targ targ
let string_of_targs targs = Il.Print.string_of_targs targs

(* Path conditions *)

let string_of_pid pid = "phantom#" ^ string_of_int pid

let string_of_phantom phantom =
  let pid, _ = phantom in
  string_of_pid pid

let rec string_of_pathcond pathcond =
  match pathcond with
  | ForallC (pathcond, iterexps) ->
      Format.asprintf "(forall %s)%s"
        (string_of_pathcond pathcond)
        (string_of_iterexps iterexps)
  | ExistsC (pathcond, iterexps) ->
      Format.asprintf "(exists %s)%s"
        (string_of_pathcond pathcond)
        (string_of_iterexps iterexps)
  | PlainC exp -> "(" ^ string_of_exp exp ^ ")"
  | RelAssertC { call = { relid; notexp }; expect } ->
      "(relassert "
      ^ Il.Print.string_of_relcall_parts ~expect ~relid notexp
      ^ ")"

let string_of_pathconds pathconds =
  List.map string_of_pathcond pathconds |> String.concat " /\\ "

(* Case analysis *)

let string_of_guard guard =
  match guard with
  | BoolG true -> "%"
  | BoolG false -> "~%"
  | CmpG (cmpop, _, exp) ->
      "% " ^ string_of_cmpop cmpop ^ " " ^ string_of_nested_exp exp
  | SubG typ -> "% <: " ^ string_of_typ typ
  | MatchG pattern -> "% matches " ^ string_of_pattern pattern
  | MemG exp -> "% <- " ^ string_of_nested_exp exp

(* Instructions *)

let string_of_relcall { relid; notexp } =
  Il.Print.string_of_relcall_parts ~relid notexp

(* An SL or PL instruction contains its iteration, so its keyword stays
   outside the iteration's parentheses. *)
let string_of_iterated line ~string_of_iterations ~iterations =
  match iterations with
  | [] -> line
  | _ -> "(" ^ line ^ ")" ^ string_of_iterations iterations

let string_of_iterated_cond exp_cond ~iterexps =
  match iterexps with
  | [] -> string_of_exp exp_cond
  | _ -> Il.Print.string_of_iterated_body exp_cond ^ string_of_iterexps iterexps

let string_of_instr_header instr =
  match instr.it with
  | RelI { call; iterinstrs; block = _ } ->
      "rel "
      ^ string_of_iterated (string_of_relcall call)
          ~string_of_iterations:string_of_iterinstrs ~iterations:iterinstrs
  | RelAssertI { call = { relid; notexp }; expect; iterexps; _ } ->
      "relassert "
      ^ string_of_iterated
          (Il.Print.string_of_relcall_parts ~expect ~relid notexp)
          ~string_of_iterations:string_of_iterexps ~iterations:iterexps
  | IfI (exp_cond, iterexps, _, _) ->
      "if " ^ string_of_iterated_cond exp_cond ~iterexps
  | CaseI (exp, _, _) -> "case " ^ string_of_exp exp
  | LetI (exp_l, exp_r, iterinstrs, _) ->
      "let "
      ^ string_of_iterated
          (string_of_exp exp_l ^ " = " ^ string_of_exp exp_r)
          ~string_of_iterations:string_of_iterinstrs ~iterations:iterinstrs
  | ResultI [] -> "holds"
  | ResultI exps -> "output " ^ string_of_exps ", " exps
  | ReturnI exp -> "return " ^ string_of_exp exp
  | DebugI (exp, _) -> "debug " ^ string_of_exp exp

let string_of_else phantom_opt =
  match phantom_opt with
  | Some phantom -> " else " ^ string_of_phantom phantom
  | None -> ""

let lines_of_braced ~level ~lines_of_block ~header ~opening ~closing block =
  ((indent level ^ header ^ opening) :: lines_of_block ~level:(level + 1) block)
  @ [ indent level ^ closing ]

let lines_of_case ~level ~string_of_guard ~lines_of_block (guard, block) =
  lines_of_braced ~level ~lines_of_block ~header:(string_of_guard guard)
    ~opening:" {" ~closing:"}" block

let lines_of_case_analysis ~level ~string_of_guard ~lines_of_block ~header
    ~phantom cases =
  (indent level ^ header ^ " {")
  :: List.concat_map
       (lines_of_case ~level:(level + 1) ~string_of_guard ~lines_of_block)
       cases
  @ [ indent level ^ "}" ^ string_of_else phantom ]

let string_of_blocks ~lines_of_block block ~elseblock:elseblock_opt =
  let string_of_block block =
    String.concat "\n" (lines_of_block ~level:1 block)
  in
  " {\n" ^ string_of_block block ^ "\n}"
  ^
  match elseblock_opt with
  | Some elseblock -> " otherwise {\n" ^ string_of_block elseblock ^ "\n}"
  | None -> ""

(* An SL block lists alternatives, so a let or rel body needs braces when
   another alternative follows. *)
let rec lines_of_instr ~level ~is_last instr =
  let header = string_of_instr_header instr in
  let line = indent level ^ header in
  let lines_of_braced = lines_of_braced ~level ~lines_of_block ~header in
  match instr.it with
  (* in follows the iteration's parentheses because the binding's block runs
     once, outside the iteration. *)
  | (RelI { block; _ } | LetI (_, _, _, block)) when is_last ->
      (line ^ " in") :: lines_of_block ~level block
  | RelI { block; _ } | LetI (_, _, _, block) ->
      lines_of_braced ~opening:" in {" ~closing:"}" block
  | RelAssertI { block; phantom; _ } | IfI (_, _, block, phantom) ->
      lines_of_braced ~opening:" {"
        ~closing:("}" ^ string_of_else phantom)
        block
  | CaseI (_, cases, phantom) ->
      lines_of_case_analysis ~level ~string_of_guard ~lines_of_block ~header
        ~phantom cases
  | DebugI (_, instr_next) -> line :: lines_of_instr ~level ~is_last instr_next
  | ResultI _ | ReturnI _ -> [ line ]

and lines_of_block ~level block =
  match block with
  | [] -> []
  | [ instr ] -> lines_of_instr ~level ~is_last:true instr
  | instr :: block ->
      lines_of_instr ~level ~is_last:false instr @ lines_of_block ~level block

let string_of_block ?(level = 0) block =
  String.concat "\n" (lines_of_block ~level block)

(* Definitions *)

let rec string_of_def ?(locations = false) def =
  Il.Print.string_of_location_line ~locations ~indent:"" def.at
  ^
  match def.it with
  | TypD (typid, tparams, deftyp) ->
      Il.Print.string_of_typ_def ~string_of_deftyp (typid, tparams, deftyp)
  (* SL holds input patterns but no relation type, so the printer marks each
     output with %. *)
  | RelD (relid, mode, block, elseblock_opt) ->
      "relation " ^ string_of_relid relid ^ ": "
      ^ Il.Mode.render ~pad_brackets:true ~string_of_atom
          ~string_of_in:string_of_nested_exp
          ~string_of_out:(fun () -> "%")
          mode
      ^ string_of_blocks ~lines_of_block block ~elseblock:elseblock_opt
  | BuiltinDecD (defid, tparams, args_input, typ) ->
      "builtin dec " ^ string_of_defid defid ^ string_of_tparams tparams
      ^ string_of_args args_input ^ " : " ^ string_of_typ typ
  | DecD (defid, tparams, args_input, block, elseblock_opt) ->
      "dec " ^ string_of_defid defid ^ string_of_tparams tparams
      ^ string_of_args args_input
      ^ string_of_blocks ~lines_of_block block ~elseblock:elseblock_opt

and string_of_defs ?(locations = false) defs =
  String.concat "\n\n" (List.map (string_of_def ~locations) defs)

(* Spec *)

let string_of_spec ?(locations = false) spec = string_of_defs ~locations spec
