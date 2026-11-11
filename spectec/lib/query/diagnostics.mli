(** - fact: The diagnostics that the query commands report for names and specs
      they cannot answer for.
    - fact: Each diagnostic has the source [query] and no location. *)

(** - fact: [no_name_given] reports a command line without a name, which the
      shell leaves when it replaces an unquoted name that starts with [$]. *)
val no_name_given : Diag.t

(** - fact: [path_given_as_name path ~is_directory] reports a name argument that
      names an existing file or directory, and suggests [--spec path]. *)
val path_given_as_name : string -> is_directory:bool -> Diag.t

(** - fact: [spec_not_found ~spec_roots] reports that no spec lies at or above
      the working directory, and lists [spec_roots], one per line, for [--spec].
    - fact: Without [spec_roots], the note says that the working directory holds
      no spec. *)
val spec_not_found : spec_roots:string list -> Diag.t

(** - fact: [unknown_name spec ~name ~spec_paths] reports a [name] that no
      definition of [spec] has.
    - fact: [spec_paths] are the paths that name [spec] on the command line.
    - fact: When syntax types or relations of [spec] declare [name] as an atom,
      the diagnostic says that [name] is an atom and names them.
    - fact: Otherwise, the diagnostic lists the names of
      {!Definitions.similar_names} in a note.
    - fact: Without similar names, the note points to the [outline] command,
      with the spec's path when [spec_paths] holds one path. *)
val unknown_name :
  Lang.El.spec -> name:string -> spec_paths:string list -> Diag.t
