(** Chooses symbols, fonts and parentheses for EL expressions, types and
    premises, and arranges those parts into signatures, rules and clauses. *)

open El

val formula_of_exp : exp -> Formula.t
val formula_of_typ : typ -> Formula.t
val formula_of_prem : prem -> Formula.t

type rule = id * id * exp * prem list
type clause = id * tparam list * arg list * exp * prem list

val formula_of_relation_signature : id -> notation:nottyp -> Formula.t

val formula_of_function_signature :
  id ->
  tparams:tparam list ->
  params:param list ->
  result_typ:plaintyp ->
  Formula.t

val formula_of_builtin_signature :
  id ->
  tparams:tparam list ->
  params:param list ->
  result_typ:plaintyp ->
  Formula.t

(** Stacks inference rules as fractions. The premises go above the line and the
    conclusion below. Multiple premises are numbered from 1. *)
val formula_of_rules : rule list -> Formula.t

(** Gives each clause a row with its call, equal sign and result, followed by
    any premises. *)
val formula_of_clauses : clause list -> Formula.t
