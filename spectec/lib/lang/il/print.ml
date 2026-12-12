open Xl
open Types.Expression
open Types
open Common.Print
open Common.Annotated
module Location = Common.Location

(* Numbers *)

let string_of_num = function
  | `Int i when i >= Bigint.zero -> Bigint.to_string i
  | num -> Num.string_of_num num

(* Texts *)

let string_of_text text = text

(* Identifiers *)

let string_of_varid varid = varid.it
let string_of_typid typid = typid.it
let string_of_relid relid = relid.it
let string_of_ruleid ruleid = ruleid.it
let string_of_defid defid = "$" ^ defid.it

(* Atoms *)

let string_of_atom atom =
  match Atom.kind atom.it with
  (* Bracket atoms need no backquote because string_of_notexp pads them with spaces. *)
  | BracketL | BracketR -> Atom.to_string atom.it
  | Plain | Infix _ -> Atom.unparse atom.it

let string_of_atoms atoms =
  match atoms with
  | [] -> ""
  | _ -> atoms |> List.map string_of_atom |> String.concat ""

(* Mixfix operators *)

let string_of_mixop mixop = Mixfix.to_string mixop

let is_delimited notation =
  List.length notation <= 1 || Mixfix.is_bracketed notation

(* Iterators *)

let string_of_iter iter = match iter with Opt -> "?" | List -> "*"

(* Variables *)

let string_of_var { varid; iters; _ } =
  string_of_varid varid ^ String.concat "" (List.map string_of_iter iters)

(* Types *)

let rec string_of_typ typ =
  match typ.it with
  | BoolT -> "bool"
  | NumT numtyp -> Num.string_of_typ numtyp
  | TextT -> "text"
  | VarT { synid; targs } -> string_of_typid synid ^ string_of_targs targs
  | TupleT typs -> "(" ^ string_of_typs ", " typs ^ ")"
  | IterT { typ; iter } -> string_of_typ typ ^ string_of_iter iter
  | FuncT -> "func"

and string_of_typs sep typs = String.concat sep (List.map string_of_typ typs)

and string_of_nottyp nottyp =
  Mixfix.render ~pad_brackets:true ~string_of_atom ~string_of_arg:string_of_typ
    nottyp.it

(* EL reserves % for holes, so it cannot be mistaken for an atom. *)
and string_of_reltyp reltyp =
  Mode.render ~pad_brackets:true ~string_of_atom ~string_of_in:string_of_typ
    ~string_of_out:(fun typ -> "(% : " ^ string_of_typ typ ^ ")")
    reltyp.it

and string_of_deftyp ?(string_of_typcase = string_of_typcase) deftyp =
  match deftyp.it with
  | OpaqueT -> "opaque"
  | PlainT typ -> string_of_typ typ
  | StructT typfields -> "{" ^ string_of_typfields ", " typfields ^ "}"
  | VariantT typcases ->
      "\n   | " ^ String.concat "\n   | " (List.map string_of_typcase typcases)

and string_of_typfield typfield =
  let atom, typ = typfield in
  string_of_atom atom ^ " " ^ string_of_typ typ

and string_of_typfields sep typfields =
  String.concat sep (List.map string_of_typfield typfields)

and string_of_typorigin typorigin =
  let { synid; targs } = typorigin.it in
  "(from " ^ string_of_typid synid ^ string_of_targs targs ^ ")"

and string_of_typcase typcase =
  let { notation; origin; hints } = typcase in
  string_of_nottyp notation ^ " " ^ string_of_typorigin origin
  ^ string_of_hints hints

and string_of_typcases sep typcases =
  String.concat sep (List.map string_of_typcase typcases)

(* Values *)

and string_of_value ?(short = false) ?(parens = false) ?(level = 0) value =
  match value.it with
  | BoolV b -> string_of_bool b
  | NumV n -> string_of_num n
  | TextV s -> String.escaped s
  | StructV [] -> "{}"
  | StructV valuefields when short ->
      Format.asprintf "{ .../%d }" (List.length valuefields)
  | StructV valuefields ->
      Format.sprintf "{\n%s\n%s}"
        (String.concat ";\n"
           (List.map
              (fun (atom, value) ->
                let indent = indent (level + 1) in
                Format.asprintf "%s%s %s" indent (string_of_atom atom)
                  (string_of_value ~short ~parens ~level:(level + 1) value))
              valuefields))
        (indent level)
  | CaseV vc when short -> string_of_mixop (Mixfix.to_mixop vc)
  | CaseV vc -> string_of_notval ~parens ~level vc
  | TupleV values ->
      Format.asprintf "(%s)"
        (String.concat ", "
           (List.map (string_of_value ~short ~parens ~level:(level + 1)) values))
  | OptV (Some value) ->
      Format.asprintf "Some(%s)"
        (string_of_value ~short ~parens ~level:(level + 1) value)
  | OptV None -> "None"
  | ListV [] -> "[]"
  | ListV values when short -> Format.asprintf "[ .../%d ]" (List.length values)
  | ListV values ->
      Format.asprintf "[\n%s\n%s]"
        (String.concat ",\n"
           (List.map
              (fun value ->
                let indent = indent (level + 1) in
                indent ^ string_of_value ~short ~parens ~level:(level + 1) value)
              values))
        (indent level)
  | FuncV id -> string_of_defid id
  | OpaqueV value -> "<opaque " ^ Opaque.name value ^ ">"

and string_of_notval ?(parens = false) ?(level = 0) notval =
  let string_of_arg value =
    let s = string_of_value ~parens ~level:(level + 1) value in
    if parens && needs_parens value then "(" ^ s ^ ")" else s
  in
  Mixfix.render ~pad_brackets:true ~string_of_atom ~string_of_arg notval

and needs_parens value =
  match value.it with
  (* A case value without arguments has no nested values to group. *)
  | CaseV notval -> Mixfix.arity notval > 0 && not (is_delimited notval)
  | _ -> false

(* Operators *)

and string_of_unop = function
  | #Bool.unop as op -> Bool.string_of_unop op
  | #Num.unop as op -> Num.string_of_unop op

and string_of_binop = function
  | #Bool.binop as op -> Bool.string_of_binop op
  | #Num.binop as op -> Num.string_of_binop op

and string_of_cmpop = function
  | #Bool.cmpop as op -> Bool.string_of_cmpop op
  | #Num.cmpop as op -> Num.string_of_cmpop op

(* Patterns *)

and string_of_pattern pattern =
  match pattern with
  | CaseP mixop ->
      Mixfix.render ~pad_brackets:true ~string_of_atom
        ~string_of_arg:(fun () -> "_")
        mixop
  | ListP `Cons -> "_ :: _"
  | ListP (`Fixed len) ->
      "[" ^ String.concat ", " (List.init len (fun _ -> "_")) ^ "]"
  | ListP `Nil -> "[]"
  | OptP `Some -> "?(_)"
  | OptP `None -> "?()"

(* Parameters *)

and string_of_param param =
  match param.it with
  | ExpP typ -> string_of_typ typ
  | DefP { defid; tparams; params; typ } ->
      string_of_defid defid ^ string_of_tparams tparams
      ^ string_of_params params ^ " : " ^ string_of_typ typ

and string_of_params params =
  match params with
  | [] -> ""
  | params -> "(" ^ String.concat ", " (List.map string_of_param params) ^ ")"

(* Type parameters *)

and string_of_tparam tparam = tparam.it

and string_of_tparams tparams =
  match tparams with
  | [] -> ""
  | tparams ->
      "<" ^ String.concat ", " (List.map string_of_tparam tparams) ^ ">"

(* Type arguments *)

and string_of_targ targ = string_of_typ targ

and string_of_targs targs =
  match targs with
  | [] -> ""
  | targs -> "<" ^ String.concat ", " (List.map string_of_targ targs) ^ ">"

(* Hints *)

and string_of_hint hint =
  " hint(" ^ hint.hintid.it ^ " "
  ^ El.Unparse.string_of_exp_flat hint.hintexp
  ^ ")"

and string_of_hints hints = String.concat "" (List.map string_of_hint hints)

(* Expressions *)

let rec is_var exp =
  match exp.it with VarE _ -> true | IterE (exp, _) -> is_var exp | _ -> false

(* The definitions of string_of_rule, string_of_clause and string_of_prem fix
   expression annotations to unit and must stay separate from string_of_exp
   so Pl.Print can pass expressions annotated with Annot.hints. *)
let rec string_of_exp exp =
  match exp.it with
  | BoolE b -> string_of_bool b
  | NumE n -> string_of_num n
  | TextE text -> "\"" ^ String.escaped text ^ "\""
  | VarE varid -> string_of_varid varid
  | UnE (unop, _, exp) -> string_of_unop unop ^ string_of_nested_exp exp
  | BinE (binop, _, exp_l, exp_r) ->
      "(" ^ string_of_nested_exp exp_l ^ " " ^ string_of_binop binop ^ " "
      ^ string_of_nested_exp exp_r ^ ")"
  | CmpE (cmpop, _, exp_l, exp_r) ->
      "(" ^ string_of_nested_exp exp_l ^ " " ^ string_of_cmpop cmpop ^ " "
      ^ string_of_nested_exp exp_r ^ ")"
  | UpCastE (typ, exp) -> string_of_nested_exp exp ^ " as " ^ string_of_typ typ
  (* as! follows Swift's cast spelling because a down cast assumes the value
     has the target type. *)
  | DownCastE (typ, exp) ->
      string_of_nested_exp exp ^ " as! " ^ string_of_typ typ
  | SubE (exp, typ) -> string_of_nested_exp exp ^ " <: " ^ string_of_typ typ
  | MatchE (exp, pattern) ->
      string_of_nested_exp exp ^ " matches " ^ string_of_pattern pattern
  | TupleE es -> "(" ^ string_of_exps ", " es ^ ")"
  | CaseE notexp -> string_of_notexp notexp
  | StrE expfields ->
      "{"
      ^ String.concat ", "
          (List.map
             (fun (atom, exp) -> string_of_atom atom ^ " " ^ string_of_exp exp)
             expfields)
      ^ "}"
  | OptE exp_opt -> "?(" ^ string_of_exps "" (Option.to_list exp_opt) ^ ")"
  | ListE exps -> "[" ^ string_of_exps ", " exps ^ "]"
  | ConsE (exp_h, exp_t) ->
      string_of_nested_exp exp_h ^ " :: " ^ string_of_nested_exp exp_t
  | CatE (exp_l, exp_r) ->
      string_of_nested_exp exp_l ^ " ++ " ^ string_of_nested_exp exp_r
  | MemE (exp_e, exp_s) ->
      string_of_nested_exp exp_e ^ " <- " ^ string_of_nested_exp exp_s
  | LenE exp -> "|" ^ string_of_exp exp ^ "|"
  | DotE (exp_b, atom) -> string_of_nested_exp exp_b ^ "." ^ string_of_atom atom
  | IdxE (exp_b, exp_i) ->
      string_of_nested_exp exp_b ^ "[" ^ string_of_exp exp_i ^ "]"
  | SliceE (exp_b, exp_l, exp_h) ->
      string_of_nested_exp exp_b ^ "[" ^ string_of_exp exp_l ^ " : "
      ^ string_of_exp exp_h ^ "]"
  | UpdE (exp_b, path, exp_f) ->
      string_of_nested_exp exp_b ^ "[" ^ string_of_path path ^ " = "
      ^ string_of_exp exp_f ^ "]"
  | CallE (defid, targs, args) ->
      string_of_defid defid ^ string_of_targs targs ^ string_of_args args
  (* An iteration over a variable can only name that variable's list. *)
  | IterE (exp, (iter, _)) when is_var exp ->
      string_of_exp exp ^ string_of_iter iter
  | IterE (exp, iterexp) ->
      string_of_iterated_body exp ^ string_of_iterexp iterexp

and string_of_nested_exp exp =
  match exp.it with
  | UnE _ | UpCastE _ | DownCastE _ | SubE _ | MatchE _ | ConsE _ | CatE _
  | MemE _ ->
      "(" ^ string_of_exp exp ^ ")"
  | CaseE notexp when not (is_delimited notexp) -> "(" ^ string_of_exp exp ^ ")"
  | _ -> string_of_exp exp

and string_of_iterated_body exp =
  match exp.it with
  | VarE _ | CallE _ | TupleE _ | BinE _ | CmpE _ | IterE _ -> string_of_exp exp
  | _ -> "(" ^ string_of_exp exp ^ ")"

and string_of_exps sep exps = String.concat sep (List.map string_of_exp exps)

and string_of_notexp notexp =
  Mixfix.render ~pad_brackets:true ~string_of_atom
    ~string_of_arg:string_of_nested_exp notexp

(* Iterated expressions record no list direction, even in binding patterns. *)
and string_of_iterexp (iter, vars) =
  string_of_iteration iter ~vars_input:vars ~vars_output:[]

and string_of_iteration iter ~vars_input ~vars_output =
  let string_of_lists arrow vars =
    match vars with
    | [] -> []
    | vars ->
        let string_of_list_var var =
          string_of_var { var with iters = var.iters @ [ iter ] }
        in
        [ arrow ^ " " ^ String.concat ", " (List.map string_of_list_var vars) ]
  in
  match string_of_lists "<-" vars_input @ string_of_lists "->" vars_output with
  (* Elaboration leaves iteration lists empty. Dimension analysis fills them
     when IL becomes AL. *)
  | [] -> string_of_iter iter
  | groups -> string_of_iter iter ^ "{" ^ String.concat " | " groups ^ "}"

and string_of_iterexps iterexps =
  iterexps |> List.map string_of_iterexp |> String.concat ""

(* Paths *)

and string_of_path path =
  match path.it with
  | RootP -> ""
  | IdxP (path, exp) -> string_of_path path ^ "[" ^ string_of_exp exp ^ "]"
  | SliceP (path, exp_l, exp_h) ->
      string_of_path path ^ "[" ^ string_of_exp exp_l ^ " : "
      ^ string_of_exp exp_h ^ "]"
  | DotP ({ it = RootP; _ }, atom) -> string_of_atom atom
  | DotP (path, atom) -> string_of_path path ^ "." ^ string_of_atom atom

(* Arguments *)

and string_of_arg arg =
  match arg.it with
  | ExpA exp -> string_of_exp exp
  | DefA defid -> string_of_defid defid

and string_of_args args =
  match args with
  | [] -> ""
  | args -> "(" ^ String.concat ", " (List.map string_of_arg args) ^ ")"

(* Relation calls *)

let string_of_relcall_parts ?(expect = true) ~relid notexp =
  string_of_relid relid
  ^ (if expect then ": " else ":/ ")
  ^ string_of_notexp notexp

(* Locations *)

let string_of_location_line ~locations ~indent (at : Location.t) =
  if not locations then ""
  else
    match at with
    | Unknown -> ""
    | File _ | Span _ -> ";; " ^ Location.to_string at ^ ":\n" ^ indent

(* Rules *)

let string_of_rule_header rulename =
  if rulename = "" then "rule" else "rule " ^ rulename

let string_of_clause_header idx = "def " ^ string_of_int idx

let rec string_of_rule ?(locations = false) rule =
  let { ruleid; concl; prems } = rule.it in
  string_of_location_line ~locations ~indent:"   " rule.at
  ^ string_of_rule_header (string_of_ruleid ruleid)
  ^ ": " ^ string_of_notexp concl ^ string_of_prems prems

and string_of_rules ~locations rules =
  String.concat ""
    (List.map (fun rule -> "\n\n   " ^ string_of_rule ~locations rule) rules)

(* Clause *)

and string_of_clause ?(locations = false) idx clause =
  let { args; body; prems } = clause.it in
  string_of_location_line ~locations ~indent:"   " clause.at
  ^ string_of_clause_header idx
  ^ string_of_args args ^ " = " ^ string_of_exp body ^ string_of_prems prems

and string_of_clauses ~locations clauses =
  String.concat ""
    (* Elaboration appends clauses in EL source order, so their list positions
       give the printed clause numbers. *)
    (List.mapi
       (fun idx clause -> "\n\n   " ^ string_of_clause ~locations idx clause)
       clauses)

(* Premises *)

and string_of_relcall { relid; notexp } = string_of_relcall_parts ~relid notexp

and string_of_relassert { relid; notexp } ~expect =
  "relassert " ^ string_of_relcall_parts ~expect ~relid notexp

and string_of_prem prem =
  match prem.it with
  | RelPr call -> "rel " ^ string_of_relcall call
  | RelAssertPr { call; expect } -> string_of_relassert call ~expect
  | IfPr cond -> "if " ^ string_of_exp cond
  | ElsePr -> "otherwise"
  | IterPr (({ it = IterPr _; _ } as prem), iter) ->
      string_of_prem prem ^ string_of_iter iter
  | IterPr (prem, iter) -> "(" ^ string_of_prem prem ^ ")" ^ string_of_iter iter
  | DebugPr exp -> "debug " ^ string_of_exp exp

and string_of_prems prems =
  String.concat ""
    (List.map (fun prem -> "\n      -- " ^ string_of_prem prem) prems)

(* Definitions *)

let string_of_typ_def ~string_of_deftyp (typid, tparams, deftyp) =
  let header = "syntax " ^ string_of_typid typid ^ string_of_tparams tparams in
  match deftyp.it with
  | OpaqueT -> "opaque " ^ header
  | VariantT _ -> header ^ " =" ^ string_of_deftyp deftyp
  | PlainT _ | StructT _ -> header ^ " = " ^ string_of_deftyp deftyp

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

(* Values as an indented tree *)

type tree_part = Type | Mixop | Atom | Leaf | Location | No_location

let string_of_value_tree ?(style = fun _ s -> s) value =
  let buf = Buffer.create 1024 in
  let unquote s =
    let len = String.length s in
    if len >= 2 && s.[0] = '`' && s.[len - 1] = '`' then String.sub s 1 (len - 2)
    else s
  in
  let string_of_at (at : Location.t) =
    match at with
    | Location.Span { left; right; _ } ->
        style Location (Location.string_of_range left right)
    | Location.Unknown | Location.File _ -> style No_location "(no location)"
  in
  let add_line prefix label at =
    Buffer.add_string buf (prefix ^ label ^ "  " ^ string_of_at at ^ "\n")
  in
  let values_of values = List.map (fun value -> Mixfix.Arg value) values in
  let rec add_node prefix child_prefix value =
    let label, children =
      match value.it with
      | CaseV valuecase ->
          let mixop_str =
            unquote (string_of_mixop (Mixfix.to_mixop valuecase))
          in
          let typ_name =
            match value.note.typ with VarT { synid; _ } -> synid.it | _ -> ""
          in
          let label =
            if mixop_str = "" then style Type typ_name
            else style Type typ_name ^ " " ^ style Mixop mixop_str
          in
          (label, valuecase)
      | TupleV values -> (style Type "tuple", values_of values)
      | ListV values -> (style Type "list", values_of values)
      | OptV (Some value) -> (style Type "some", [ Mixfix.Arg value ])
      | StructV valuefields ->
          (style Type "struct", values_of (List.map snd valuefields))
      | _ -> (style Leaf (string_of_value value), [])
    in
    add_line prefix label value.at;
    let arity = List.length children in
    List.iteri
      (fun idx child ->
        let is_last = idx = arity - 1 in
        let connector = if is_last then "└─" else "├─" in
        let continuation = if is_last then "  " else "│ " in
        match child with
        | Mixfix.Arg value ->
            add_node (child_prefix ^ connector)
              (child_prefix ^ continuation)
              value
        | Mixfix.Atom atom ->
            add_line (child_prefix ^ connector)
              (style Type "atom" ^ " "
              ^ style Atom (unquote (Xl.Atom.to_string atom.it)))
              atom.at)
      children
  in
  add_node "" "" value;
  Buffer.contents buf
