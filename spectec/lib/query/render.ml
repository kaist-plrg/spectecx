module Location = Common.Location
module Group = Common.Group
module Ansi = Diag.Ansi

type line_range = { file : string; first_line : int }

let line_range_of_location (location : Location.t) =
  match location with
  | Span { file; left; _ } -> Some { file; first_line = left.line }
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

let string_of_lines lines =
  String.concat "" (List.map (fun line -> line ^ "\n") lines)

let location_style = [ Ansi.Blue ]
let label_style = [ Ansi.Dim ]
let defined_name_style = [ Ansi.Yellow ]

let label_of_definition ~ansi (definition : Definitions.definition) =
  Definitions.string_of_kind definition.kind
  ^ " "
  ^ Ansi.style ansi defined_name_style definition.name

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
