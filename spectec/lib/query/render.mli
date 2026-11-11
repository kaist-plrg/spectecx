(** - fact: A text answer names each file by the filename recorded in the
      locations of the references or definitions.
    - fact: A reference or definition whose location is not a span is left out.
    - fact: With color, locations are blue, line numbers, counts and summary
      lines are dim, and the name a definition introduces is yellow. *)

(** - fact: [render_references ~ansi ~declaration references] returns one
      [file:line kind name] line for each source line that holds one of
      [references], then a summary line that counts the references, the
      definitions holding them and their files.
    - fact: A function's declaration and clauses count as one definition, even
      when they lie in different files.
    - fact: Without [references], it returns one line that names [declaration]
      and the place where it is declared. *)
val render_references :
  ansi:Diag.Ansi.t ->
  declaration:Definitions.definition ->
  References.reference list ->
  string
