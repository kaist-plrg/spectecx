type spec_directory = { path : string; recursive : bool }

type io_error =
  | UnreadableFile of { file : string; reason : string }
  | UnlistableDirectory of {
      loaded : string;
      directory : string;
      reason : string;
    }

type t = {
  spec_directory : spec_directory;
  files : string list;
  contents : Spectec.spec_source list;
  io_errors : io_error list;
}

let canonical_path path =
  let path =
    if Filename.is_relative path then Filename.concat (Sys.getcwd ()) path
    else path
  in
  try Unix.realpath path
  with Unix.Unix_error _ -> (
    try
      Filename.concat
        (Unix.realpath (Filename.dirname path))
        (Filename.basename path)
    with Unix.Unix_error _ -> path)

let is_directory path = Sys.file_exists path && Sys.is_directory path

let spec_directory_of path =
  let path = canonical_path path in
  let directory = if is_directory path then path else Filename.dirname path in
  match Spectec.find_spec_root_opt directory with
  | Some root -> { path = canonical_path root; recursive = true }
  | None -> { path = directory; recursive = false }

let collect_canonical_files ~recursive directory =
  List.map canonical_path (Spectec.collect_spec_files ~recursive directory)

let contains spec_directory ~file =
  let rec within directory =
    String.equal directory spec_directory.path
    || spec_directory.recursive
       &&
       let parent = Filename.dirname directory in
       (not (String.equal parent directory)) && within parent
  in
  within (Filename.dirname (canonical_path file))

(* The message of a [Sys_error] from opening or listing a path is the path,
   [": "] and a reason without a colon. The message of a [Sys_error] from
   reading an open file is the reason alone. *)
let split_sys_error message =
  match String.rindex_opt message ':' with
  | Some i ->
      ( Some (String.sub message 0 i),
        String.sub message (i + 2) (String.length message - i - 2) )
  | None -> (None, message)

let unlistable_directory ~loaded ~listed message =
  let directory, reason = split_sys_error message in
  UnlistableDirectory
    {
      loaded;
      directory = Option.fold directory ~none:listed ~some:canonical_path;
      reason;
    }

let find_text_opt contents ~file =
  List.find_map
    (fun (source : Spectec.spec_source) ->
      if String.equal source.filename file then Some source.contents else None)
    contents

let read_source ~buffers filename =
  match find_text_opt buffers ~file:filename with
  | Some contents -> Either.Right Spectec.{ filename; contents }
  | None -> (
      match In_channel.with_open_bin filename In_channel.input_all with
      | contents -> Either.Right Spectec.{ filename; contents }
      | exception Sys_error message ->
          Either.Left
            (UnreadableFile
               { file = filename; reason = snd (split_sys_error message) }))

let load ~buffers path =
  let path = canonical_path path in
  let spec_directory = spec_directory_of path in
  let buffers =
    List.map
      (fun (source : Spectec.spec_source) ->
        { source with filename = canonical_path source.filename })
      buffers
  in
  let disk_files, listing_errors =
    try
      ( collect_canonical_files ~recursive:spec_directory.recursive
          spec_directory.path,
        [] )
    with Sys_error message ->
      ( [],
        [
          unlistable_directory ~loaded:path ~listed:spec_directory.path message;
        ] )
  in
  let open_files =
    List.filter_map
      (fun (source : Spectec.spec_source) ->
        if
          Filename.check_suffix source.filename ".spectec"
          && contains spec_directory ~file:source.filename
        then Some source.filename
        else None)
      buffers
  in
  let selected_files = if is_directory path then [] else [ path ] in
  let files =
    List.sort_uniq Spectec.compare_spec_files
      (selected_files @ disk_files @ open_files)
  in
  let file_errors, contents = List.partition_map (read_source ~buffers) files in
  { spec_directory; files; contents; io_errors = listing_errors @ file_errors }

let diagnostic_of_io_error error ~relative_to ~location_path_of =
  match error with
  | UnreadableFile { file; reason } ->
      Spectec.Diagnostic.error ~source:"io"
        (Common.Location.File (location_path_of file))
        (Printf.sprintf "cannot read %s: %s" (Filename.basename file) reason)
  | UnlistableDirectory { loaded; directory; reason } ->
      Spectec.Diagnostic.error ~source:"io"
        (Common.Location.File (location_path_of loaded))
        (Printf.sprintf "cannot list %s: %s"
           (Core.Filename.of_absolute_exn directory ~relative_to)
           reason)

let io_diagnostics sources =
  let relative_to = Filename.dirname sources.spec_directory.path in
  List.map
    (fun error ->
      diagnostic_of_io_error error ~relative_to ~location_path_of:Fun.id)
    sources.io_errors

let relative_source ~relative_to (source : Spectec.spec_source) =
  {
    source with
    filename = Core.Filename.of_absolute_exn source.filename ~relative_to;
  }

let relative_diagnostic_of_io_error error ~relative_to =
  let location_path_of path = Core.Filename.of_absolute_exn path ~relative_to in
  diagnostic_of_io_error error ~relative_to ~location_path_of

let absolute_path path ~relative_to =
  if Filename.is_relative path then Filename.concat relative_to path else path

let missing_path_diagnostic path =
  Spectec.Diagnostic.error ~source:"io" Common.Location.Unknown
    (Printf.sprintf "`%s` does not exist" path)

let relative_files_at path ~relative_to =
  let relative_to = canonical_path relative_to in
  let given = path in
  let path = absolute_path path ~relative_to in
  if not (Sys.file_exists path) then Error (missing_path_diagnostic given)
  else if is_directory path then
    match
      collect_canonical_files ~recursive:(spec_directory_of path).recursive path
    with
    | files ->
        Ok
          (List.map
             (fun file -> Core.Filename.of_absolute_exn file ~relative_to)
             files)
    | exception Sys_error message ->
        let path = canonical_path path in
        Error
          (relative_diagnostic_of_io_error ~relative_to
             (unlistable_directory ~loaded:path ~listed:path message))
  else Ok [ Core.Filename.of_absolute_exn (canonical_path path) ~relative_to ]

let load_named_spec paths ~relative_to =
  let relative_to = canonical_path relative_to in
  let load_path given =
    let path = absolute_path given ~relative_to in
    if not (Sys.file_exists path) then ([], [ missing_path_diagnostic given ])
    else if is_directory path then
      let sources = load ~buffers:[] path in
      ( List.map (relative_source ~relative_to) sources.contents,
        List.map
          (relative_diagnostic_of_io_error ~relative_to)
          sources.io_errors )
    else
      match read_source ~buffers:[] (canonical_path path) with
      | Either.Right source -> ([ relative_source ~relative_to source ], [])
      | Either.Left error ->
          ([], [ relative_diagnostic_of_io_error error ~relative_to ])
  in
  let contents, diagnostics = List.split (List.map load_path paths) in
  ( Common.Group.first_of_each
      ~key:(fun (source : Spectec.spec_source) -> source.filename)
      (List.concat contents),
    List.concat diagnostics )

let is_searched_directory path ~entry =
  (not (String.equal entry "_build"))
  && (not (String.starts_with ~prefix:"." entry))
  &&
  match Unix.lstat path with
  | { st_kind = S_DIR; _ } -> true
  | _ -> false
  | exception Unix.Unix_error _ -> false

let spec_roots_below directory =
  let rec roots_at relative =
    match Sys.readdir (Filename.concat directory relative) with
    | exception Sys_error _ -> []
    | entries ->
        let entries =
          List.sort Spectec.compare_spec_files (Array.to_list entries)
        in
        let nested_roots =
          List.concat_map
            (fun entry ->
              let child = Filename.concat relative entry in
              if is_searched_directory (Filename.concat directory child) ~entry
              then roots_at child
              else [])
            entries
        in
        if relative <> "" && List.exists Spectec.is_spec_marker entries then
          relative :: nested_roots
        else nested_roots
  in
  roots_at ""

let equal a b =
  a.spec_directory = b.spec_directory
  && a.files = b.files && a.contents = b.contents && a.io_errors = b.io_errors
