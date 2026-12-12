open Types
open Annot
open Common.Annotated
open Common.Print

(* Leaf types *)

let string_of_num = Sl.Print.string_of_num
let string_of_text = Sl.Print.string_of_text
let string_of_varid = Sl.Print.string_of_varid
let string_of_typid = Sl.Print.string_of_typid
let string_of_relid = Sl.Print.string_of_relid
let string_of_defid = Sl.Print.string_of_defid
let string_of_atom = Sl.Print.string_of_atom
let string_of_mixop = Sl.Print.string_of_mixop
let string_of_iter = Sl.Print.string_of_iter
let string_of_iterinstrs = Sl.Print.string_of_iterinstrs
let string_of_var = Sl.Print.string_of_var
let string_of_typ = Sl.Print.string_of_typ
let string_of_typs = Sl.Print.string_of_typs
let string_of_nottyp = Sl.Print.string_of_nottyp
let string_of_deftyp = Sl.Print.string_of_deftyp
let string_of_pattern = Sl.Print.string_of_pattern
let string_of_value = Sl.Print.string_of_value
let string_of_unop = Sl.Print.string_of_unop
let string_of_binop = Sl.Print.string_of_binop
let string_of_cmpop = Sl.Print.string_of_cmpop
let string_of_tparam = Sl.Print.string_of_tparam
let string_of_tparams = Sl.Print.string_of_tparams
let string_of_targ = Sl.Print.string_of_targ
let string_of_targs = Sl.Print.string_of_targs
let string_of_phantom = Sl.Print.string_of_phantom

(* Expressions *)

let string_of_exp = Il.Print.string_of_exp
let string_of_nested_exp = Il.Print.string_of_nested_exp
let string_of_exps = Il.Print.string_of_exps
let string_of_notexp = Il.Print.string_of_notexp
let string_of_iterexp = Il.Print.string_of_iterexp
let string_of_iterexps = Il.Print.string_of_iterexps

(* Paths *)

let string_of_path = Il.Print.string_of_path

(* Arguments *)

let string_of_arg = Il.Print.string_of_arg
let string_of_args = Il.Print.string_of_args

(* Parameters *)

let string_of_param param =
  match param.it with
  | ExpP (_typ, exp) -> string_of_exp exp
  | DefP defid -> string_of_defid defid

let string_of_params params =
  match params with
  | [] -> ""
  | params -> "(" ^ String.concat ", " (List.map string_of_param params) ^ ")"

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
  (* Binding guards have no if because plain guards have no keyword. The as?
     spelling marks a cast whose type check can fail. *)
  | CheckLetSubG (typ, exp) ->
      "let " ^ string_of_exp exp ^ " = % as? " ^ string_of_typ typ ^ " in"
  (* AL derives the match pattern from the binding's outer shape. *)
  | CheckLetMatchG (_, exp) -> "let " ^ string_of_exp exp ^ " = % in"

(* Instructions *)

let string_of_relcall { relid; notexp } =
  Il.Print.string_of_relcall_parts ~relid notexp

let string_of_iterated = Sl.Print.string_of_iterated
let string_of_else = Sl.Print.string_of_else

let string_of_instr_header instr =
  match instr.node.it with
  | RelI { call; iterinstrs } ->
      "rel "
      ^ string_of_iterated (string_of_relcall call)
          ~string_of_iterations:string_of_iterinstrs ~iterations:iterinstrs
  | RelAssertI { call = { relid; notexp }; expect; iterexps; _ } ->
      "relassert "
      ^ string_of_iterated
          (Il.Print.string_of_relcall_parts ~expect ~relid notexp)
          ~string_of_iterations:string_of_iterexps ~iterations:iterexps
  | IfI (exp_cond, iterexps, _, _) ->
      "if " ^ Sl.Print.string_of_iterated_cond exp_cond ~iterexps
  | CaseI (exp, _, _) -> "case " ^ string_of_exp exp
  | TryI _ -> "try"
  | LetI (exp_l, exp_r, iterinstrs) ->
      "let "
      ^ string_of_iterated
          (string_of_exp exp_l ^ " = " ^ string_of_exp exp_r)
          ~string_of_iterations:string_of_iterinstrs ~iterations:iterinstrs
  | ResultI [] -> "holds"
  | ResultI exps -> "output " ^ string_of_exps ", " exps
  | ReturnI exp -> "return " ^ string_of_exp exp
  | DebugI exp -> "debug " ^ string_of_exp exp
  | DestructI (fields, exp_source) ->
      let string_of_field (name_opt, exp_target) =
        Option.value name_opt ~default:"_" ^ " = " ^ string_of_exp exp_target
      in
      "destruct " ^ string_of_exp exp_source ^ " into { "
      ^ String.concat ", " (List.map string_of_field fields)
      ^ " }"
  | CheckLetI { check = `Subtype typ; exp_l; exp_r; block = _ } ->
      "if let " ^ string_of_exp exp_l ^ " = " ^ string_of_exp exp_r ^ " as? "
      ^ string_of_typ typ
  | CheckLetI { check = `Match _; exp_l; exp_r; block = _ } ->
      "if let " ^ string_of_exp exp_l ^ " = " ^ string_of_exp exp_r
  (* The printer uses the match form of CheckLetI for OptionGetI because the
     interpreter runs both the same way. *)
  | OptionGetI (exp_target, exp_source, _) ->
      "if let ?(" ^ string_of_exp exp_target ^ ") = " ^ string_of_exp exp_source

let rec lines_of_instr ~level instr =
  let header = string_of_instr_header instr in
  let line = indent level ^ header in
  let lines_of_braced =
    Sl.Print.lines_of_braced ~level ~lines_of_block ~header
  in
  match instr.node.it with
  | RelAssertI { block; phantom; _ } | IfI (_, _, block, phantom) ->
      lines_of_braced ~opening:" {"
        ~closing:("}" ^ string_of_else phantom)
        block
  | CaseI (_, cases, phantom) ->
      Sl.Print.lines_of_case_analysis ~level ~string_of_guard ~lines_of_block
        ~header ~phantom cases
  | TryI arms ->
      let lines_of_arm arm = lines_of_block ~level:(level + 1) arm in
      (line ^ " {")
      :: List.concat
           (List.mapi
              (fun idx arm ->
                if idx = 0 then lines_of_arm arm
                else (indent level ^ "} or {") :: lines_of_arm arm)
              arms)
      @ [ indent level ^ "}" ]
  | CheckLetI { block; _ } | OptionGetI (_, _, block) ->
      lines_of_braced ~opening:" in {" ~closing:"}" block
  | RelI _ | LetI _ | ResultI _ | ReturnI _ | DebugI _ | DestructI _ -> [ line ]

and lines_of_block ~level block = List.concat_map (lines_of_instr ~level) block

let string_of_block ?(level = 0) block =
  String.concat "\n" (lines_of_block ~level block)

(* Relations *)

let string_of_relinput (mixop, inputs) exps_input =
  let exps_input = List.combine inputs exps_input in
  List.init (Il.Mixfix.arity mixop) (fun idx ->
      match List.assoc_opt idx exps_input with
      | Some exp_input -> string_of_nested_exp exp_input
      | None -> "%")
  |> Il.Mixfix.assemble ~pad_brackets:true ~string_of_atom mixop

(* Definitions *)

let string_of_def ?(locations = false) def =
  Il.Print.string_of_location_line ~locations ~indent:"" def.node.at
  ^
  match def.node.it with
  | TypD (id, tparams, deftyp) ->
      Il.Print.string_of_typ_def ~string_of_deftyp (id, tparams, deftyp)
  | RelD (id, sig_, exps_input, block, elseblock_opt) ->
      "relation " ^ string_of_relid id ^ ": "
      ^ string_of_relinput sig_ exps_input
      ^ Sl.Print.string_of_blocks ~lines_of_block block ~elseblock:elseblock_opt
  | BuiltinDecD (id, tparams, args, typ) ->
      "builtin dec " ^ string_of_defid id ^ string_of_tparams tparams
      ^ string_of_args args ^ " : " ^ string_of_typ typ
  | DecD (id, tparams, args, block, elseblock_opt) ->
      "dec " ^ string_of_defid id ^ string_of_tparams tparams
      ^ string_of_args args
      ^ Sl.Print.string_of_blocks ~lines_of_block block ~elseblock:elseblock_opt

let string_of_defs ?(locations = false) defs =
  String.concat "\n\n" (List.map (string_of_def ~locations) defs)

let string_of_spec ?(locations = false) spec = string_of_defs ~locations spec
