(** Renders SpecTec's external language (EL) as LaTeX math. The output covers
    expressions, types, premises, signatures, relation rules and function
    clauses. Operator precedence and the spacing of relation symbols determine
    the parentheses the output needs, independently of the author's [( )] and
    [$( )].

    SpecTec reserves forms such as [%0] and [%latex("x")] for [hint(...)]. The
    functions [of_exp], [of_typ] and [of_prem] raise [Invalid_argument] if they
    encounter one of these forms. *)

(** A formula with its symbols, fonts and grouping chosen. *)
type t

val of_exp : El.exp -> t
val of_typ : El.typ -> t

(** Renders a rule premise in the relation's notation and omits the relation
    name. Negated rule premises have a leading negation sign. *)
val of_prem : El.prem -> t

(** Signatures follow declaration order. Rules and clauses are grouped by
    relation or function name, in order of first appearance. Each formula
    preserves the order of the rules or clauses within that group. *)

(** Each formula gives the relation name, a colon and the relation's notation.
*)
val relation_signatures : Pass.elaborable -> (string * t) list

(** Stacks a relation's inference rules and labels each with the relation and
    rule names. *)
val rules_by_relation : Pass.elaborable -> (string * t) list

(** Each formula gives the function name, type parameters and parameter types,
    followed by a colon and the result type. Built-in signatures end with
    [builtin]. *)
val function_signatures : Pass.elaborable -> (string * t) list

(** Aligns the equal signs of a function's clauses. *)
val clauses_by_function : Pass.elaborable -> (string * t) list

(** Writes LaTeX for use in math mode. LaTeX requires [amsfonts] and support for
    any non-ASCII characters in text literals. Setting rule labels at subscript
    size requires [amstext] in LaTeX. MathJax requires [textmacros]. *)
val to_string : t -> string
