(** - fact: A text answer names each file by the filename recorded in the
      locations of the references or definitions.
    - fact: A reference or definition whose location is not a span is left out.
    - fact: A run is one definition, or the clauses of one function that follow
      each other directly in one file.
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

(** - fact: [render_definitions ~ansi ~text_of_file spec ~names] returns the
      source text of each run of [spec] named by one of [names], under its file
      and line range, in the order of [names].
    - fact: A relation's declaration is followed by the number of its rules and
      one line for each rule, in the layout of {!render_outline}.
    - fact: [text_of_file file] is the text of [file], or [None] when it is
      unknown.
    - fact: A run whose file text is unknown gets its file and line range alone.
*)
val render_definitions :
  ansi:Diag.Ansi.t ->
  text_of_file:(string -> string option) ->
  Lang.El.spec ->
  names:string list ->
  string

(** - fact: [render_outline ~ansi spec ~files] lists the runs of [spec] in
      [files] by file, one per line with its line range, keyword and name.
    - fact: A run of a function with several clauses counts its clauses, as in
      [(3 clauses)], or as in [(2 of 3 clauses)] when the function has clauses
      outside the run. *)
val render_outline :
  ansi:Diag.Ansi.t -> Lang.El.spec -> files:string list -> string
