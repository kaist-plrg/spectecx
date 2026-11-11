(** - fact: References to names inside a spec's definitions, at the places where
      they are written.
    - fact: The name a top-level definition introduces is not a reference at its
      declaration site.
    - fact: A recursive call counts as a reference to the function. *)

(** - fact: [owner] is the top-level definition that contains the reference. *)
type reference = private {
  owner : Definitions.definition;
  location : Common.Location.t;
}

type t

(** - fact: [of_spec] records no atoms, because an atom names no definition.
    - fact: [of_spec] leaves out a rule header's relation.
    - fact: [of_spec] leaves out a clause head's function name.
    - fact: [of_spec] leaves out the name of a function parameter in a
      declaration.
    - fact: [of_spec] records a function name passed as an argument, in a call
      or in a clause head, as a reference to that function.
    - fact: [of_spec] leaves out the type parameters in a definition's header.
    - fact: [of_spec] leaves out the expressions inside hints.
    - fact: Outside hints, [of_spec] records variables wherever they appear,
      including where a premise or clause head binds them.
    - fact: Inside a definition with type parameters, [of_spec] leaves out the
      type names that name a parameter and the variables named after one,
      because those refer to the parameter. *)
val of_spec : Lang.El.spec -> t

(** - fact: [find_all references ~name] lists the references to [name] in spec
      order.
    - fact: A query for a variable's base name also matches its suffixed forms,
      as a query for [e] finds [e], [e_1] and [e'].
    - fact: The references inside one definition are ordered by their position.
*)
val find_all : t -> name:string -> reference list
