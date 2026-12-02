module Il = Lang.Il
module Location = Common.Location
module VEnv = Envs_interp.VEnv

exception Bad_command of string

let print_line fmt = Format.printf (fmt ^^ "\n%!")
let echo_commands = not (Unix.isatty Unix.stdin)

(* Parsing breakpoints *)

(* What a [break] argument names, before it is checked against the spec. *)
type where = Def of Engine.target | Line of string option * int

let where_of_string name =
  let name = String.trim name in
  let def () =
    Option.map (fun target -> Def target) (Breakpoints.target_of_string name)
  in
  match int_of_string_opt name with
  | Some line when line > 0 -> Some (Line (None, line))
  | Some _ -> None
  | None -> (
      match String.rindex_opt name ':' with
      | None -> def ()
      | Some idx -> (
          let file = String.sub name 0 idx in
          let line = String.sub name (idx + 1) (String.length name - idx - 1) in
          match int_of_string_opt line with
          | Some line when file <> "" && line > 0 ->
              Some (Line (Some file, line))
          | _ -> None))

(* The file a bare line number refers to: that of the current call. *)
let current_file () =
  match Engine.frames () with
  | frame :: _ -> (
      match Location.file frame.location with
      | Some file -> file
      | None -> raise (Bad_command "The current call has no source file."))
  | [] -> raise (Bad_command "No call in progress. Use FILE:LINE.")

let resolve_where name : Engine.target =
  match where_of_string name with
  | None ->
      raise
        (Bad_command
           ("Cannot read `" ^ name ^ "` as Rel, Rel/rule, FILE:LINE or LINE."))
  | Some (Def target) -> target
  | Some (Line (file, line)) ->
      let file =
        match file with Some file -> file | None -> current_file ()
      in
      Prem (Engine.premise_at ~file ~line)

(* Printing calls *)

let string_of_call_site at =
  match at with
  | Location.Unknown -> ""
  | at -> " (called at " ^ Location.to_string at ^ ")"

let current_call_site () =
  match Engine.frames () with
  | frame :: _ -> string_of_call_site frame.call_site
  | [] -> ""

let print_backtrace () =
  List.iteri
    (fun depth (frame : Engine.frame) ->
      print_line "#%d  %s%s" depth frame.name
        (string_of_call_site frame.call_site))
    (Engine.frames ())

(* Prints [value] after [label], aligning its continuation lines. *)
let print_value label value =
  let continuation = "\n" ^ String.make (String.length label) ' ' in
  Il.Print.string_of_value ~parens:true value
  |> String.split_on_char '\n' |> String.concat continuation
  |> print_line "%s%s" label

let print_values values =
  List.iteri
    (fun index value -> print_value (Format.sprintf "  %d: " index) value)
    values

let print_args () =
  match Engine.frames () with
  | [] -> print_line "No call in progress."
  | frame :: _ when frame.inputs = [] ->
      print_line "%s takes no inputs." frame.name
  | frame :: _ -> print_values frame.inputs

let print_binding (var, value) =
  print_value ("  " ^ Envs_interp.Var.to_string var ^ " = ") value

let print_locals () =
  match Engine.frames () with
  | [] -> print_line "No call in progress."
  | frame :: _ when VEnv.is_empty frame.env -> print_line "No local bindings."
  | frame :: _ ->
      VEnv.iter (fun var value -> print_binding (var, value)) frame.env

(* Prints the bindings of [name], one per iteration depth. *)
let print_local name =
  match Engine.frames () with
  | [] -> print_line "No call in progress."
  | frame :: _ -> (
      match Engine.find_local frame name with
      | [] -> raise (Bad_command ("No local `" ^ name ^ "`."))
      | bindings -> List.iter print_binding bindings)

(* Source *)

let source_cache = Diag.Source_cache.create ()
let lines_of_file file = Diag.Source_cache.get_lines source_cache file

(* How many lines to show around a span, and at most how many lines of a long
   span to show. *)
let context_lines = 2
let max_span_lines = 20

(* Marks [at]'s lines with [>], and [current]'s with [=>]. *)
let print_source ?current at =
  match at with
  | Location.Unknown -> print_line "No source location."
  | Location.File file -> print_line "No line information in %s." file
  | Location.Span { file; left; right } -> (
      match lines_of_file file with
      | None -> print_line "Cannot read %s." file
      | Some lines ->
          let truncated = right.line - left.line + 1 > max_span_lines in
          let first = max 1 (left.line - context_lines) in
          let last =
            if truncated then left.line + max_span_lines - 1
            else right.line + context_lines
          in
          let last = min (Array.length lines) last in
          print_line "%s" (Location.to_string at);
          Array.sub lines (first - 1) (last - first + 1)
          |> Array.iteri (fun offset text ->
                 let line = first + offset in
                 let marker =
                   if Option.fold ~none:false ~some:(Sites.covers line) current
                   then "=>"
                   else if Sites.covers line at then " >"
                   else "  "
                 in
                 print_line "%s%5d  %s" marker line text);
          if truncated then print_line "   ...")

let print_current_source () =
  match Engine.frames () with
  | [] -> print_line "No call in progress."
  | frame :: _ -> print_source ?current:frame.premise frame.location

(* The REPL uses character counts for underlines, but location columns are
   byte offsets. *)
let chars_before text column =
  String.sub text 0 (min column (String.length text))
  |> String.fold_left
       (fun count char ->
         if Char.code char land 0xC0 = 0x80 then count else count + 1)
       0

let print_source_line ?(failed = false) at =
  match at with
  | Location.Span { file; left; right } -> (
      match lines_of_file file with
      | Some lines when left.line <= Array.length lines ->
          let text = lines.(left.line - 1) in
          print_line "%7d  %s" left.line text;
          if failed then
            let start = chars_before text left.column in
            let stop, rest =
              if right.line = left.line then (chars_before text right.column, "")
              else (chars_before text (String.length text), "...")
            in
            print_line "         %s%s%s failed" (String.make start ' ')
              (String.make (max 1 (stop - start)) '^')
              rest
      | _ -> ())
  | Location.Unknown | Location.File _ -> ()

let print_breakpoints () =
  match Engine.breakpoints () with
  | [] -> print_line "No breakpoints."
  | breakpoints ->
      List.iter
        (fun ({ number; target } : Engine.breakpoint) ->
          print_line "  %d  %s" number (Engine.string_of_target target))
        breakpoints

(* Commands *)

type action =
  | Plain of (running:bool -> Engine.resume option)
  | With_arg of string * (running:bool -> string -> Engine.resume option)

type command = { names : string list; summary : string; action : action }

let plain names ~summary run = { names; summary; action = Plain run }

let with_arg names ~arg ~summary run =
  { names; summary; action = With_arg (arg, run) }

let require_running ~running =
  if not running then raise (Bad_command "The run hasn't started.")

let start ~running =
  if running then raise (Bad_command "The run is already in progress.");
  Some Engine.Continue

let resume (resume : Engine.resume) ~running =
  require_running ~running;
  (match resume with
  | Continue -> ()
  | Step _ ->
      if Engine.frames () = [] then raise (Bad_command "No call in progress."));
  Some resume

let inspect print ~running =
  require_running ~running;
  print ();
  None

let add_breakpoint ~running:_ name =
  (match Engine.add_breakpoint (resolve_where name) with
  | `New { number; target } ->
      print_line "Breakpoint %d at %s." number (Engine.string_of_target target)
  | `Existing { number; target } ->
      print_line "Breakpoint %d is already at %s." number
        (Engine.string_of_target target));
  None

let delete_breakpoint ~running:_ number =
  match int_of_string_opt number with
  | None -> raise (Bad_command ("Not a breakpoint number: " ^ number))
  | Some number ->
      Engine.delete_breakpoint number;
      None

let info ~running:_ = function
  | "b" | "breakpoints" ->
      print_breakpoints ();
      None
  | _ -> raise (Bad_command "Usage: info b")

let quit () = raise Engine.Quit

(* The command's names and its argument, such as [p, print NAME]. *)
let usage { names; action; _ } =
  let names = String.concat ", " names in
  match action with Plain _ -> names | With_arg (arg, _) -> names ^ " " ^ arg

let help_of commands =
  let indent = String.make 21 ' ' in
  "Commands:"
  :: List.map
       (fun command ->
         Format.sprintf "  %-19s%s" (usage command)
           (String.split_on_char '\n' command.summary
           |> String.concat ("\n" ^ indent)))
       commands
  |> String.concat "\n"

(* Lazy, so that [help] can list the commands it is one of. *)
let rec commands =
  lazy
    [
      plain [ "r"; "run" ] ~summary:"start the run" start;
      plain [ "c"; "continue" ] ~summary:"resume until the next breakpoint"
        (resume Continue);
      plain [ "s"; "step" ]
        ~summary:"run to the next premise or failure, entering calls"
        (resume (Step In));
      plain [ "n"; "next" ]
        ~summary:"run to the next premise or failure, stepping over calls"
        (resume (Step Over));
      plain [ "f"; "finish" ] ~summary:"run until the current call returns"
        (resume (Step Out));
      plain [ "bt"; "backtrace" ]
        ~summary:"show the call stack, innermost call first"
        (inspect print_backtrace);
      plain [ "args" ] ~summary:"show the current call's input values"
        (inspect print_args);
      plain [ "locals" ] ~summary:"show the bindings in scope"
        (inspect print_locals);
      with_arg [ "p"; "print" ] ~arg:"NAME" ~summary:"show the binding of NAME"
        (fun ~running name -> inspect (fun () -> print_local name) ~running);
      plain [ "show" ] ~summary:"show the source of the current rule or clause"
        (inspect print_current_source);
      with_arg [ "b"; "break" ] ~arg:"WHERE"
        ~summary:
          "stop at WHERE: Rel, Rel/rule, or the premise at\n\
           FILE:LINE (LINE alone: in the current file)"
        add_breakpoint;
      with_arg [ "d"; "delete" ] ~arg:"N" ~summary:"remove breakpoint N"
        delete_breakpoint;
      with_arg [ "info" ] ~arg:"b" ~summary:"list breakpoints" info;
      plain [ "q"; "quit" ] ~summary:"abort the run" (fun ~running:_ -> quit ());
      plain [ "h"; "help" ] ~summary:"show this help" (fun ~running:_ ->
          print_line "%s" (help_of (Lazy.force commands));
          None);
    ]

(* The command a line names, and the rest of the line as its argument. *)
let read_command () =
  Format.printf "(dbg) %!";
  match In_channel.input_line stdin with
  | None ->
      print_line "";
      quit ()
  | Some line -> (
      if echo_commands then print_line "%s" line;
      let line = String.trim line in
      match String.index_opt line ' ' with
      | None -> (line, "")
      | Some idx ->
          ( String.sub line 0 idx,
            String.trim (String.sub line idx (String.length line - idx)) ))

let run_command ~running (name, arg) =
  match
    List.find_opt
      (fun { names; _ } -> List.mem name names)
      (Lazy.force commands)
  with
  | None -> raise (Bad_command ("Unknown command `" ^ name ^ "`. Try `help`."))
  | Some command -> (
      match (command.action, arg) with
      | Plain run, "" -> run ~running
      | Plain _, _ -> raise (Bad_command ("`" ^ name ^ "` takes no arguments."))
      | With_arg (_, run), arg when arg <> "" -> run ~running arg
      | With_arg (placeholder, _), _ ->
          raise (Bad_command ("Usage: " ^ name ^ " " ^ placeholder)))

(* Reads commands until one starts or resumes the run. Before the run,
   [running] is false and [run] starts it. *)
let rec prompt ~running : Engine.resume =
  let resumed =
    match read_command () with
    | "", _ -> None
    | line -> (
        try run_command ~running line
        with Bad_command message | Engine.Error message ->
          print_line "%s" message;
          None)
  in
  match resumed with Some resume -> resume | None -> prompt ~running

(* Stops *)

(* Prints where [name] is, then the first line of [at], as gdb does when
   stepping. [where] joins [name] and [at]'s file and line. *)
let print_location ?(where = ", ") ?failed name at =
  match at with
  | Location.Span { file; left; _ } ->
      print_line "%s%s%s:%d" name where file left.line;
      print_source_line ?failed at
  | Location.Unknown | Location.File _ -> print_line "%s" name

let current_name () =
  match Engine.frames () with frame :: _ -> frame.name | [] -> ""

let print_stop : Engine.stop_reason -> unit = function
  | Breakpoints hits -> (
      let numbers =
        List.map
          (fun ({ number; _ } : Engine.breakpoint) -> string_of_int number)
          hits
      in
      print_line "Breakpoint%s %s, %s%s"
        (if List.length hits > 1 then "s" else "")
        (String.concat " and " numbers)
        (current_name ()) (current_call_site ());
      match Engine.frames () with
      | { premise = Some at; _ } :: _ -> print_source_line at
      | _ -> ())
  | Stepped at -> print_location (current_name ()) at
  | Premise_failed at ->
      print_location ~where:" failed at " ~failed:true (current_name ()) at
  | Returned { name; result = Failed } -> print_line "%s failed." name
  | Returned { name; result = Rel_outputs [] } -> print_line "%s holds." name
  | Returned { name; result = Rel_outputs outputs } ->
      print_line "%s returned:" name;
      print_values outputs
  | Returned { name; result = Func_output value } ->
      print_value (name ^ " returned ") value

let before_run () =
  print_line "Set breakpoints, then `run` to start. `help` lists commands.";
  ignore (prompt ~running:false)

let stopped stop =
  print_stop stop;
  prompt ~running:true

let after_run () = ()

let config : Instrumentation_config.Handler_config.t =
  {
    name = "debugger";
    modes = [ `AL ];
    handler = Engine.handler ~before_run ~stopped ~after_run;
    output = Instrumentation_api.Output.stdout;
  }
