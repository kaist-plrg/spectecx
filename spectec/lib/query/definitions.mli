(** Top-level definitions of a spec, named as the spec spells them. A syntax
    type, metavariable or relation is named by its identifier, as in [typeIR] or
    [Expr_ok]. A rule is named by its relation and rule name, as in
    [Expr_ok/this], or by its relation alone when it has no name. A function's
    declaration and clauses are named by the function's name with a dollar sign,
    as in [$bound]. *)

type kind =
  | Syntax
  | Var
  | Relation
  | Rule of { relation : string }
  | Dec
  | BuiltinDec
  | Def

type definition = private {
  kind : kind;
  name : string;
  location : Common.Location.t;
}

type t = definition list

(** [of_def def] lists the definitions [def] introduces. A [syntax] declaration
    that names several types introduces one definition for each. *)
val of_def : Lang.El.def -> t

val of_spec : Lang.El.spec -> t

(** - fact: [find_all definitions ~name] lists the definitions named [name], in
      the order of [definitions]. *)
val find_all : t -> name:string -> t

(** - fact: [missing_names definitions ~names] lists the names among [names]
      that no definition has, in the order of [names]. *)
val missing_names : t -> names:string list -> string list

val is_rule_of : definition -> relation:string -> bool

(** - fact: [is_function kind] holds for the kinds that a function's declaration
      and clauses have. *)
val is_function : kind -> bool

(** - fact: [base_name name] is [name] without a variable suffix such as [_1] or
      ['], as in [TC] for [TC_0]. *)
val base_name : string -> string

(** - fact: [similar_names definitions ~name] lists at most five names of
      [definitions] that [name] may have meant to spell.
    - fact: Names that differ from [name] only by a leading [$] come first.
    - fact: The metavariable or syntax type that a suffixed variable is named
      after comes next, as [TC] for [TC_0].
    - fact: Names within a few inserted, deleted or replaced characters come
      last, nearest first, with names that start with [name] before others.
    - fact: The number of such characters is none for a [name] of up to two
      characters, one for up to four, and two for longer names. *)
val similar_names : t -> name:string -> string list

(** - fact: [declarers_of_atom spec ~atom] lists the syntax types and relations
      of [spec] whose notation or fields declare [atom], in spec order.
    - fact: [atom] is spelled as in the spec, as in [INT]. *)
val declarers_of_atom : Lang.El.spec -> atom:string -> t

(** [string_of_kind kind] is the keyword or keywords that introduce a [kind]
    definition. *)
val string_of_kind : kind -> string
