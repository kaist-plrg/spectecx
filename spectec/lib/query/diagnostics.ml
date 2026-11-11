module Location = Common.Location

let quote name = "`" ^ name ^ "`"

let join_names names =
  match List.rev names with
  | [] -> ""
  | [ name ] -> name
  | last :: rest -> String.concat ", " (List.rev rest) ^ " and " ^ last

let no_name_given =
  Diag.error ~source:"query" Location.Unknown "no name given"
    ~detail:
      "the shell replaces an unquoted name that starts with `$` by nothing. \
       Put the name in single quotes, as in `'$lookup'`."

let path_given_as_name path ~is_directory =
  if is_directory then
    Diag.error ~source:"query" Location.Unknown
      (quote path ^ " is a directory, not a name")
      ~detail:
        (Printf.sprintf "to search the spec there, pass %s."
           (quote ("--spec " ^ path)))
  else
    Diag.error ~source:"query" Location.Unknown
      (quote path ^ " is a file, not a name")
      ~detail:
        (Printf.sprintf "to search that file, pass %s."
           (quote ("--spec " ^ path)))

let spec_not_found ~spec_roots =
  let detail =
    match spec_roots with
    | [] ->
        "this directory holds no spec. Pass `--spec` with the path of a spec."
    | _ :: _ ->
        String.concat "\n"
          ("pass `--spec` with one of these specs:" :: List.map quote spec_roots)
  in
  Diag.error ~source:"query" Location.Unknown "cannot tell which spec to search"
    ~detail

let no_definition name ~similar_names ~spec_paths =
  let detail =
    match (similar_names, spec_paths) with
    | [], [ spec_path ] ->
        "to list the definitions of the spec, run "
        ^ quote ("spectecx query outline " ^ spec_path)
        ^ "."
    | [], _ ->
        "to list the definitions of a spec file or directory, run "
        ^ quote "spectecx query outline PATH"
        ^ "."
    | _ :: _, _ ->
        "similar names: " ^ String.concat ", " (List.map quote similar_names)
  in
  Diag.error ~source:"query" Location.Unknown ~detail
    ("no definition named " ^ quote name)

let atom_given atom ~(declarers : Definitions.t) =
  let names_of kind =
    List.filter_map
      (fun (definition : Definitions.definition) ->
        if definition.kind = kind then Some (quote definition.name) else None)
      declarers
    |> Common.Group.first_of_each ~key:Fun.id
  in
  let phrase ~singular ~plural names =
    match names with
    | [] -> None
    | [ name ] -> Some (Printf.sprintf "the %s %s" singular name)
    | _ :: _ :: _ -> Some (Printf.sprintf "the %s %s" plural (join_names names))
  in
  let syntax_names = names_of Syntax and relation_names = names_of Relation in
  let declarer_phrase =
    List.filter_map Fun.id
      [
        phrase ~singular:"syntax type" ~plural:"syntax types" syntax_names;
        phrase ~singular:"relation" ~plural:"relations" relation_names;
      ]
    |> String.concat " and "
  in
  let single = List.length syntax_names + List.length relation_names = 1 in
  Diag.error ~source:"query" Location.Unknown
    (quote atom ^ " is an atom, not a definition")
    ~detail:
      (Printf.sprintf
         "%s %s %s. Show %s, or look up one occurrence by its location in the \
          editor."
         declarer_phrase
         (if single then "declares" else "declare")
         (quote atom)
         (if single then "it" else "one of them"))

let unknown_name spec ~name ~spec_paths =
  match Definitions.declarers_of_atom spec ~atom:name with
  | _ :: _ as declarers -> atom_given name ~declarers
  | [] ->
      no_definition name ~spec_paths
        ~similar_names:
          (Definitions.similar_names (Definitions.of_spec spec) ~name)
