open Spectec

let version = "0.1"
let ( let* ) = Result.bind

(* Commands *)

let elab_command =
  Core.Command.basic ~summary:"parse and elaborate a spec"
  @@
  let open Core.Command.Let_syntax in
  let open Core.Command.Param in
  let%map filenames = anon (sequence ("spec files" %: string))
  and color = Cli.Cli_args.Output.color_flag in
  fun () ->
    Cli.Error_handling.guard ~color ~on_ok:(fun spec_il ->
        Format.printf "%s\n" (Lang.Il.Print.string_of_spec spec_il))
    @@ fun () ->
    let* spec = parse_spec_files filenames in
    let* spec_il = elaborate spec in
    Ok spec_il

let algo_command =
  Core.Command.basic ~summary:"parse, elaborate and algorithmize a spec"
  @@
  let open Core.Command.Let_syntax in
  let open Core.Command.Param in
  let%map filenames = anon (sequence ("spec files" %: string))
  and color = Cli.Cli_args.Output.color_flag in
  fun () ->
    Cli.Error_handling.guard ~color ~on_ok:(fun spec_al ->
        Format.printf "%s\n" (Lang.Al.Print.string_of_spec spec_al))
    @@ fun () ->
    let* spec = parse_spec_files filenames in
    let* spec_al = elaborate_and_algorithmize spec in
    Ok spec_al

let unparse_roundtrip filenames =
  let* spec_el = parse_spec_files filenames in
  let printed = Lang.El.Unparse.string_of_spec spec_el in
  let* spec_el' =
    parse_spec_source { filename = "<roundtrip>"; contents = printed }
  in
  if Lang.El.Eq.eq_spec spec_el spec_el' then Ok ()
  else
    Error
      (Error.RoundtripError
         ( Common.Location.Unknown,
           "pretty-printed output did not reparse to the same AST" ))

let unparse_command =
  Core.Command.basic
    ~summary:"parse a spec and print it in canonical EL form (drops comments)"
  @@
  let open Core.Command.Let_syntax in
  let open Core.Command.Param in
  let%map filenames = anon (sequence ("spec files" %: string))
  and roundtrip =
    flag "-r" no_arg
      ~doc:
        " verify the pretty-printed output reparses to the same AST (prints \
         nothing on success)"
  and color = Cli.Cli_args.Output.color_flag in
  fun () ->
    if roundtrip then
      Cli.Error_handling.guard_unit ~color (fun () ->
          unparse_roundtrip filenames)
    else
      Cli.Error_handling.guard ~color ~on_ok:(fun spec_el ->
          Format.printf "%s" (Lang.El.Unparse.string_of_spec spec_el))
      @@ fun () -> parse_spec_files filenames

let grammar_command =
  Core.Command.basic
    ~summary:"extract the object-language grammar reachable from a start symbol"
  @@
  let open Core.Command.Let_syntax in
  let open Core.Command.Param in
  let%map filenames = anon (sequence ("spec files" %: string))
  and start =
    flag "--start" (required string)
      ~doc:"SYMBOL syntax to extract the reachable grammar from"
  and color = Cli.Cli_args.Output.color_flag in
  fun () ->
    Cli.Error_handling.guard ~color ~on_ok:(fun spec_al ->
        Format.printf "%s\n"
          (Grammar.string_of_t (Grammar.extract ~start spec_al)))
    @@ fun () ->
    let* spec = parse_spec_files filenames in
    let* spec_al = elaborate_and_algorithmize spec in
    Ok spec_al

let structure_command =
  Core.Command.basic ~summary:"structure a spec"
  @@
  let open Core.Command.Let_syntax in
  let open Core.Command.Param in
  let%map filenames = anon (sequence ("spec files" %: string))
  and color = Cli.Cli_args.Output.color_flag in
  fun () ->
    Cli.Error_handling.guard ~color ~on_ok:(fun spec_sl ->
        Format.printf "%s\n" (Lang.Sl.Print.string_of_spec spec_sl))
    @@ fun () ->
    let* spec = parse_spec_files filenames in
    let* spec_al = elaborate_and_algorithmize spec in
    let spec_sl = structure spec_al in
    Ok spec_sl

let annotate_command =
  Core.Command.basic ~summary:"annotate a structured spec into PL form"
  @@
  let open Core.Command.Let_syntax in
  let open Core.Command.Param in
  let%map filenames = anon (sequence ("spec files" %: string))
  and color = Cli.Cli_args.Output.color_flag in
  fun () ->
    Cli.Error_handling.guard ~color ~on_ok:(fun spec_pl ->
        Format.printf "%s\n" (Pl.Print.string_of_spec spec_pl))
    @@ fun () ->
    let* spec = parse_spec_files filenames in
    let* spec_al = elaborate_and_algorithmize spec in
    let spec_sl = structure spec_al in
    let henv = henv_of_el_spec spec in
    let henv = henv_with_al_spec henv spec_al in
    let spec_pl = annotate ~henv spec_sl |> shorten in
    Ok spec_pl

(* Walks [root] recursively and returns every file path under it whose
   basename ends in one of [exts]. Paths are returned relative to [root]. *)
let collect_files ~exts root =
  let rec walk acc rel_dir =
    let entries = Sys.readdir (Filename.concat root rel_dir) in
    Array.sort String.compare entries;
    Array.fold_left
      (fun acc entry ->
        let rel_path = Filename.concat rel_dir entry in
        if Sys.is_directory (Filename.concat root rel_path) then
          walk acc rel_path
        else if List.exists (Filename.check_suffix entry) exts then
          rel_path :: acc
        else acc)
      acc entries
  in
  walk [] "" |> List.rev

let splice_command =
  Core.Command.basic
    ~summary:"splice rendered spec text into AsciiDoc skeletons"
  @@
  let open Core.Command.Let_syntax in
  let open Core.Command.Param in
  let%map filenames = anon (sequence ("spec files" %: string))
  and input_dir =
    flag "-i" (required string)
      ~doc:"DIR directory of .adoc skeleton files (walked recursively)"
  and output_dir =
    flag "-o" (required string)
      ~doc:"DIR directory to write spliced output (mirrors input layout)"
  and missing_path =
    flag "--missing" (optional string)
      ~doc:"FILE write the unused-keys report to this path"
  and color = Cli.Cli_args.Output.color_flag in
  fun () ->
    Cli.Error_handling.guard ~color ~on_ok:(fun report ->
        match missing_path with
        | Some path ->
            let oc = open_out path in
            Fun.protect
              (fun () ->
                Out_channel.output_string oc (Splice.Report.to_string report))
              ~finally:(fun () -> Out_channel.close oc)
        | None -> ())
    @@ fun () ->
    let* spec = parse_spec_files filenames in
    let* spec_al = elaborate_and_algorithmize spec in
    let spec_sl = structure spec_al in
    let henv = henv_of_el_spec spec in
    let henv = henv_with_al_spec henv spec_al in
    let spec_pl = annotate ~henv spec_sl |> shorten in
    let inputs = collect_files ~exts:[ ".adoc" ] input_dir in
    let pairs =
      List.map
        (fun rel_path ->
          ( Filename.concat input_dir rel_path,
            Filename.concat output_dir rel_path ))
        inputs
    in
    let report =
      Splice.Driver.run ~spec_el:spec ~spec_pl
        ~source_entries:Splice.Registry.source
        ~prose_entries:Splice.Registry.prose ~filenames:pairs
    in
    Ok report

let spec_flag =
  Core.Command.Param.(
    flag "--spec" (listed string)
      ~doc:"PATH a spec directory, or a spec file (may be repeated)")

let spec_readme =
  "fact: --spec PATH names the spec.\n\
   fact: A directory names the spec around it.\n\
   fact: A file names only itself.\n\
   fact: The flag may be repeated.\n\
   fact: The spec around a directory is the nearest directory at or above it \
   that holds a *.spec marker, with every .spectec file below that directory.\n\
   fact: Without a marker, the spec around a directory is the .spectec files \
   directly inside it.\n\
   fact: The query commands resolve symbolic links in paths first.\n\
   fact: The query commands parse the spec and do not elaborate it, so they \
   also answer for a spec with elaboration errors."

let name_readme =
  spec_readme
  ^ "\n\
     fact: Without --spec, the command searches the nearest directory at or \
     above the working directory that holds a *.spec marker.\n\
     fact: When no such directory exists, the command fails with a list of the \
     directories below the working directory that hold a marker.\n\
     fact: NAME is a syntax type, metavariable, relation, rule or function, \
     spelled as in the spec.\n\
     fact: A function is named with its dollar sign, as in $lookup.\n\
     fact: A rule is named by its relation and rule name, as in Check_expr/num.\n\
     fact: A name that starts with $ needs single quotes in the shell.\n\
     fact: Constructors and the variables of one rule or clause are found by \
     their location in the editor, not by name."

let refs_readme =
  name_readme
  ^ "\n\
     fact: Each line names a source line that holds references, as file:line, \
     followed by the kind and name of the definition that holds them.\n\
     fact: A summary line ends the answer and counts the references, the \
     definitions holding them and their files.\n\
     fact: A declared name without references gets one line that says where it \
     is declared, and the command succeeds.\n\
     fact: A query for a metavariable or a syntax type also finds the \
     variables named after it with a suffix, such as c_1 and c'."

let show_readme =
  name_readme
  ^ "\n\
     fact: A relation is shown with the number of its rules and one line for \
     each rule.\n\
     fact: A run is one definition, or the clauses of one function that follow \
     each other directly in one file.\n\
     fact: Each block starts with the file and line range of a run, followed \
     by its source text, and a blank line separates blocks."

let outline_readme =
  spec_readme
  ^ "\n\
     fact: PATH is a .spectec file or a directory, and outline lists the \
     definitions in its files.\n\
     fact: Without --spec, outline searches the spec around PATH.\n\
     fact: A run is one definition, or the clauses of one function that follow \
     each other directly in one file.\n\
     fact: Each file line is followed by one indented line for each run, with \
     its line range, keyword and name, and with a clause count for a function \
     with several clauses."

let exit_with_query_diagnostics ~color diagnostics =
  Cli.Error_handling.exit_with_diagnostics ~color
    (Diagnostic.Bag.of_list diagnostics)

let exit_with_no_name_given ~color =
  exit_with_query_diagnostics ~color [ Query.Diagnostics.no_name_given ]

let path_given_as_name_opt name =
  if Sys.file_exists name then
    Some
      (Query.Diagnostics.path_given_as_name name
         ~is_directory:(Sys.is_directory name))
  else None

(* fact: When a spec is found, a name is checked against the file system only
   after the spec lacks it, because a file system that ignores case matches the
   relation Step to the directory step. *)
let diagnostic_of_unknown_name ~spec_paths spec_el name =
  match path_given_as_name_opt name with
  | Some diagnostic -> diagnostic
  | None -> Query.Diagnostics.unknown_name spec_el ~name ~spec_paths

let spec_paths_or_exit ~color ~names spec_paths =
  match spec_paths with
  | _ :: _ -> spec_paths
  | [] -> (
      match find_spec_root_opt (Sys.getcwd ()) with
      | Some root ->
          [ Core.Filename.of_absolute_exn root ~relative_to:(Sys.getcwd ()) ]
      | None ->
          exit_with_query_diagnostics ~color
            (match List.filter_map path_given_as_name_opt names with
            | [] ->
                [
                  Query.Diagnostics.spec_not_found
                    ~spec_roots:(Sources.spec_roots_below ".");
                ]
            | path_diagnostics -> path_diagnostics))

let guard_parsed_spec ~color spec_paths ~on_ok =
  match Sources.load_named_spec spec_paths ~relative_to:(Sys.getcwd ()) with
  | _, (_ :: _ as io_diagnostics) ->
      exit_with_query_diagnostics ~color io_diagnostics
  | contents, [] ->
      Cli.Error_handling.guard ~color ~on_ok:(on_ok ~contents) @@ fun () ->
      parse_spec_sources contents

let stdout_ansi color = Cli.Error_handling.resolve_ansi ~out:Unix.stdout color

let query_refs_command =
  Core.Command.basic
    ~summary:"list the references to a name by the definitions that hold them"
    ~readme:(fun () -> refs_readme)
  @@
  let open Core.Command.Let_syntax in
  let open Core.Command.Param in
  let%map name = anon (maybe ("name" %: string))
  and spec_paths = spec_flag
  and color = Cli.Cli_args.Output.answer_color_flag in
  fun () ->
    let name =
      match name with
      | Some name when name <> "" -> name
      | Some _ | None -> exit_with_no_name_given ~color
    in
    let spec_paths = spec_paths_or_exit ~color ~names:[ name ] spec_paths in
    guard_parsed_spec ~color spec_paths ~on_ok:(fun ~contents:_ spec_el ->
        let definitions = Query.Definitions.of_spec spec_el in
        match Query.Definitions.find_all definitions ~name with
        | declaration :: _ ->
            Query.References.find_all (Query.References.of_spec spec_el) ~name
            |> Query.Render.render_references ~ansi:(stdout_ansi color)
                 ~declaration
            |> print_string
        | [] ->
            exit_with_query_diagnostics ~color
              [ diagnostic_of_unknown_name ~spec_paths spec_el name ])

let query_show_command =
  Core.Command.basic
    ~summary:"print the source of each definition with one of the given names"
    ~readme:(fun () -> show_readme)
  @@
  let open Core.Command.Let_syntax in
  let open Core.Command.Param in
  let%map names = anon (sequence ("name" %: string))
  and spec_paths = spec_flag
  and color = Cli.Cli_args.Output.answer_color_flag in
  fun () ->
    if names = [] || List.mem "" names then exit_with_no_name_given ~color;
    let spec_paths = spec_paths_or_exit ~color ~names spec_paths in
    guard_parsed_spec ~color spec_paths ~on_ok:(fun ~contents spec_el ->
        print_string
          (Query.Render.render_definitions ~ansi:(stdout_ansi color)
             ~text_of_file:(fun file -> Sources.find_text_opt contents ~file)
             spec_el ~names);
        match
          Query.Definitions.missing_names
            (Query.Definitions.of_spec spec_el)
            ~names
        with
        | [] -> ()
        | missing ->
            Out_channel.flush stdout;
            exit_with_query_diagnostics ~color
              (List.map
                 (diagnostic_of_unknown_name ~spec_paths spec_el)
                 missing))

let query_outline_command =
  Core.Command.basic ~summary:"list the definitions in a spec file or directory"
    ~readme:(fun () -> outline_readme)
  @@
  let open Core.Command.Let_syntax in
  let open Core.Command.Param in
  let%map path = anon ("path" %: string)
  and spec_paths = spec_flag
  and color = Cli.Cli_args.Output.answer_color_flag in
  fun () ->
    let files =
      match Sources.relative_files_at path ~relative_to:(Sys.getcwd ()) with
      | Ok files -> files
      | Error diagnostic -> exit_with_query_diagnostics ~color [ diagnostic ]
    in
    let spec_paths =
      match spec_paths with
      | _ :: _ -> spec_paths
      | [] -> [ (Sources.spec_directory_of path).path ]
    in
    guard_parsed_spec ~color spec_paths ~on_ok:(fun ~contents:_ spec_el ->
        Query.Render.render_outline ~ansi:(stdout_ansi color) spec_el ~files
        |> print_string)

let query_command =
  Core.Command.group ~summary:"look up names and definitions in a spec"
    ~readme:(fun () -> spec_readme)
    [
      ("refs", query_refs_command);
      ("show", query_show_command);
      ("outline", query_outline_command);
    ]

let command =
  Core.Command.group ~summary:"SpecTec command line tools"
    ([
       ("unparse", unparse_command);
       ("elab", elab_command);
       ("algo", algo_command);
       ("grammar", grammar_command);
       ("struct", structure_command);
       ("annotate", annotate_command);
       ("query", query_command);
       ("splice", splice_command);
     ]
    @ Cli.Plugin_loader.commands ())

let () = Command_unix.run ~version command
