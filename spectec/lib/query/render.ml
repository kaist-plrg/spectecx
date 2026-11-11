module Location = Common.Location
module Group = Common.Group
module Ansi = Diag.Ansi

type line_range = { file : string; first_line : int; last_line : int }

let line_range_of_location (location : Location.t) =
  match location with
  | Span { file; left; right } ->
      Some { file; first_line = left.line; last_line = right.line }
  | Unknown | File _ -> None

let pair_with_line_ranges items ~location_of =
  List.filter_map
    (fun item ->
      Option.map
        (fun line_range -> (item, line_range))
        (line_range_of_location (location_of item)))
    items

let string_of_count n ~noun =
  Printf.sprintf "%d %s%s" n noun (if n = 1 then "" else "s")

let string_of_line_range { first_line; last_line; _ } =
  if first_line = last_line then string_of_int first_line
  else Printf.sprintf "%d-%d" first_line last_line

let string_of_lines lines =
  String.concat "" (List.map (fun line -> line ^ "\n") lines)

let location_style = [ Ansi.Blue ]
let label_style = [ Ansi.Dim ]
let defined_name_style = [ Ansi.Yellow ]

let label_of_definition ~ansi (definition : Definitions.definition) =
  Definitions.string_of_kind definition.kind
  ^ " "
  ^ Ansi.style ansi defined_name_style definition.name

type run = {
  head : Definitions.definition;
  size : int;
  line_range : line_range;
}

let runs_of definitions =
  let is_next_clause run (definition : Definitions.definition) line_range =
    run.head.kind = Def && definition.kind = Def
    && String.equal run.head.name definition.name
    && String.equal run.line_range.file line_range.file
  in
  List.fold_left
    (fun runs ((definition : Definitions.definition), line_range) ->
      match runs with
      | run :: runs when is_next_clause run definition line_range ->
          {
            run with
            size = run.size + 1;
            line_range =
              { run.line_range with last_line = line_range.last_line };
          }
          :: runs
      | runs -> { head = definition; size = 1; line_range } :: runs)
    []
    (pair_with_line_ranges definitions
       ~location_of:(fun (definition : Definitions.definition) ->
         definition.location))
  |> List.rev

let clause_count definitions ~name =
  List.length
    (List.filter
       (fun (definition : Definitions.definition) ->
         definition.kind = Def && String.equal definition.name name)
       definitions)

let render_rows ~ansi runs ~row_of =
  List.map (fun run -> (run.line_range.file, run)) runs
  |> Group.in_order
  |> List.concat_map (fun (file, runs) ->
         Ansi.style ansi location_style file :: List.map row_of runs)
  |> string_of_lines

let render_outline_row ~ansi run =
  Printf.sprintf "  %s %s"
    (Ansi.style ansi label_style (string_of_line_range run.line_range))
    (label_of_definition ~ansi run.head)

let clause_count_suffix ~ansi ~clause_total run =
  if run.head.kind <> Def || clause_total = 1 then ""
  else if run.size = clause_total then
    Ansi.style ansi label_style (Printf.sprintf " (%d clauses)" clause_total)
  else
    Ansi.style ansi label_style
      (Printf.sprintf " (%d of %d clauses)" run.size clause_total)

let render_references ~ansi ~(declaration : Definitions.definition) references =
  let reference_lines =
    pair_with_line_ranges references
      ~location_of:(fun (reference : References.reference) ->
        reference.location)
  in
  match reference_lines with
  | [] ->
      let declared_at =
        match line_range_of_location declaration.location with
        | Some line_range ->
            Ansi.style ansi label_style ", declared at "
            ^ Ansi.style ansi location_style
                (Printf.sprintf "%s:%d" line_range.file line_range.first_line)
        | None -> ""
      in
      Ansi.style ansi label_style ("0 references to " ^ declaration.name)
      ^ declared_at ^ "\n"
  | _ :: _ ->
      let lines =
        List.map
          (fun ((reference : References.reference), line_range) ->
            (line_range.file, line_range.first_line, reference.owner))
          reference_lines
        |> Group.first_of_each ~key:Fun.id
      in
      let owner_key (owner : Definitions.definition) =
        ( (if Definitions.is_function owner.kind then "function"
           else Definitions.string_of_kind owner.kind),
          owner.name )
      in
      let count_distinct keys = List.length (List.sort_uniq compare keys) in
      let summary =
        Printf.sprintf "%s in %s across %s"
          (string_of_count (List.length reference_lines) ~noun:"reference")
          (string_of_count
             (count_distinct
                (List.map
                   (fun ((reference : References.reference), _) ->
                     owner_key reference.owner)
                   reference_lines))
             ~noun:"definition")
          (string_of_count
             (count_distinct
                (List.map
                   (fun (_, line_range) -> line_range.file)
                   reference_lines))
             ~noun:"file")
      in
      string_of_lines
        (List.map
           (fun (file, line, owner) ->
             Ansi.style ansi location_style (Printf.sprintf "%s:%d" file line)
             ^ " "
             ^ label_of_definition ~ansi owner)
           lines
        @ [ Ansi.style ansi label_style summary ])

let render_run_source ~ansi ~text_of_file run =
  let source_lines =
    Option.fold ~none:[]
      ~some:(String.split_on_char '\n')
      (text_of_file run.line_range.file)
    |> List.filteri (fun i _ ->
           run.line_range.first_line <= i + 1
           && i + 1 <= run.line_range.last_line)
  in
  string_of_lines
    (Ansi.style ansi location_style
       (Printf.sprintf "%s:%s" run.line_range.file
          (string_of_line_range run.line_range))
    :: source_lines)

let render_rule_list ~ansi runs ~relation =
  let rules =
    List.filter (fun run -> Definitions.is_rule_of run.head ~relation) runs
  in
  Ansi.style ansi label_style
    (Printf.sprintf "%s of %s"
       (string_of_count (List.length rules) ~noun:"rule")
       relation)
  ^ "\n"
  ^ render_rows ~ansi rules ~row_of:(render_outline_row ~ansi)

let render_definitions ~ansi ~text_of_file spec ~names =
  let runs = runs_of (Definitions.of_spec spec) in
  List.concat_map
    (fun name ->
      List.filter (fun run -> String.equal run.head.name name) runs
      |> List.concat_map (fun run ->
             let source = render_run_source ~ansi ~text_of_file run in
             if run.head.kind = Relation then
               [ source; render_rule_list ~ansi runs ~relation:name ]
             else [ source ]))
    names
  |> String.concat "\n"

let render_outline ~ansi spec ~files =
  let definitions = Definitions.of_spec spec in
  runs_of definitions
  |> List.filter (fun run -> List.mem run.line_range.file files)
  |> render_rows ~ansi ~row_of:(fun run ->
         render_outline_row ~ansi run
         ^ clause_count_suffix ~ansi
             ~clause_total:(clause_count definitions ~name:run.head.name)
             run)
