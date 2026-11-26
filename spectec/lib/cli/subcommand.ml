let ( let* ) = Result.bind

open Error_handling

let load_al_spec source =
  let* filenames = Spec_source.files source in
  let* spec = Spectec.parse_spec_files filenames in
  let* _, spec_il, spec_al = Spectec.elaborate_and_algorithmize spec in
  let henv = Spectec.henv_of_el_spec spec in
  let henv = Spectec.henv_load_il_spec henv ~spec:spec_il in
  Ok (filenames, spec_al, henv)

let load_il_spec source =
  let* filenames = Spec_source.files source in
  let* spec = Spectec.parse_spec_files filenames in
  let* _, spec_il = Spectec.elaborate spec in
  Ok spec_il

let make_task (module Tgt : Spectec.Target.S) ~name ~summary
    (module TC : Task_cli.S) =
  let cmd =
    Core.Command.basic ~summary
    @@
    let open Core.Command.Let_syntax in
    let open Core.Command.Param in
    let%map cli_source = Cli_args.Spec.source_flag
    and mode = Cli_args.Interpreter.mode_flag
    and check_determinism = Cli_args.Interpreter.det_flag
    and verbose = flag "-v" no_arg ~doc:" verbose output"
    and batch_mode = Cli_args.Batch.mode_flag
    and batch_dir = Cli_args.Batch.dir_flag
    and input = TC.flags
    and config = Cli_args.Interpreter.config_flags
    and color = Cli_args.Output.color_flag in
    fun () ->
      guard_unit ~color
        ~suppress_trace:(Instrumentation.Config.has_handler config ~name:"tree")
      @@ fun () ->
      let ansi = resolve_ansi ~out:Unix.stdout color in
      let open Spectec in
      let* () = validate_config config ~mode in
      let* cfg = Config_file.load ~target:Tgt.name () in
      let source =
        Spec_source.resolve ~from_cli:cli_source
          ~from_config_file:cfg.Config_file.spec_source
          ~default_dir:Tgt.spec_dir
      in
      let* _files, spec_al, henv = load_al_spec source in
      let mode = Interp_mode.resolve ~henv mode in
      match (batch_mode, batch_dir) with
      | false, None ->
          Batch.run_and_print_single
            (module TC.Task)
            ~config ~check_determinism ~mode ~spec_al input
      | true, None ->
          Batch.run_and_print_batch
            (module TC.Task)
            ~config ~check_determinism ~ansi ~mode ~spec_al ~verbose
            (TC.Task.collect ())
      | _, Some dir ->
          Batch.run_and_print_batch
            (module TC.Task)
            ~config ~check_determinism ~ansi ~mode ~spec_al ~verbose
            (TC.Task.collect ~dir ())
  in
  (name, cmd)

let make_debug (module Tgt : Spectec.Target.S) ~name
    (tasks : (string * (module Task_cli.S)) list) =
  let debug_task (task_name, (module TC : Task_cli.S)) =
    let cmd =
      Core.Command.basic ~summary:("Run " ^ task_name ^ " under the debugger")
      @@
      let open Core.Command.Let_syntax in
      let open Core.Command.Param in
      let%map cli_source = Cli_args.Spec.source_flag
      and check_determinism = Cli_args.Interpreter.det_flag
      and input = TC.flags
      and config = Cli_args.Interpreter.config_flags
      and color = Cli_args.Output.color_flag
      and dap =
        flag "--dap" no_arg
          ~doc:
            " serve the Debug Adapter Protocol on stdin and stdout instead of \
             a prompt; the run's output goes to stderr"
      in
      fun () ->
        guard_unit ~color
          ~suppress_trace:
            (Instrumentation.Config.has_handler config ~name:"tree")
        @@ fun () ->
        let open Spectec in
        let* () = validate_config config ~mode:`AL in
        let* cfg = Config_file.load ~target:Tgt.name () in
        let source =
          Spec_source.resolve ~from_cli:cli_source
            ~from_config_file:cfg.Config_file.spec_source
            ~default_dir:Tgt.spec_dir
        in
        let* _files, spec_al, _henv = load_al_spec source in
        let debugger =
          if dap then Spectec_debugger.Dap.Server.config
          else Spectec_debugger.Repl.config
        in
        let config = config @ [ debugger ] in
        match
          Batch.run_and_print_single
            (module TC.Task)
            ~config ~check_determinism ~mode:Interp_mode.Al ~spec_al input
        with
        | result -> result
        | exception Spectec_debugger.Engine.Quit -> exit 1
    in
    (task_name, cmd)
  in
  let cmd =
    Core.Command.group
      ~summary:("Run " ^ Tgt.name ^ " tasks under the interactive debugger")
      (List.map debug_task tasks)
  in
  (name, cmd)

let make_parse (module Tgt : Spectec.Target.S) ~name ~summary
    (module TC : Task_cli.S) =
  let cmd =
    Core.Command.basic ~summary
    @@
    let open Core.Command.Let_syntax in
    let open Core.Command.Param in
    let%map cli_source = Cli_args.Spec.source_flag
    and input = TC.flags
    and output =
      choose_one ~if_nothing_chosen:(Default_to `Unparse)
        [
          flag "-r" (no_arg_some `Roundtrip) ~doc:" roundtrip parse/unparse";
          flag "-t" (no_arg_some `Tree)
            ~doc:" print the parsed values as a tree with locations";
        ]
    and color = Cli_args.Output.color_flag in
    fun () ->
      guard ~color ~on_ok:(Format.printf "%s\n") @@ fun () ->
      let open Spectec in
      let* cfg = Config_file.load ~target:Tgt.name () in
      let source =
        Spec_source.resolve ~from_cli:cli_source
          ~from_config_file:cfg.Config_file.spec_source
          ~default_dir:Tgt.spec_dir
      in
      let* spec_il = load_il_spec source in
      TC.Task.Target.with_state @@ fun () ->
      let* values = TC.Task.parse_input input in
      match output with
      | `Roundtrip ->
          let unparsed = TC.Task.unparse ~spec:spec_il values in
          let* values_rt =
            unparsed |> TC.Task.parse_string ~filename:(TC.Task.source input)
          in
          let eq = Lang.Il.Eq.eq_values ~dbg:true values values_rt in
          if eq then Ok unparsed
          else
            Error
              (Error.RoundtripError (Common.Location.Unknown, "Roundtrip failed"))
      | `Tree ->
          let ansi = resolve_ansi ~out:Unix.stdout color in
          let style part s =
            let open Spectec.Diagnostic.Ansi in
            let styles =
              match (part : Lang.Il.Print.tree_part) with
              | Type -> [ Cyan ]
              | Mixop | Atom -> [ Blue ]
              | Leaf -> [ Yellow ]
              | Location -> [ Dim ]
              | No_location -> [ Red ]
            in
            style ansi styles s
          in
          Ok
            (values
            |> List.map (Lang.Il.Print.string_of_value_tree ~style)
            |> String.concat "\n")
      | `Unparse -> Ok (TC.Task.unparse ~spec:spec_il values)
  in
  (name, cmd)

let make_batch (module Tgt : Spectec.Target.S) ~name
    (task_clis : (module Task_cli.S) list) =
  let packed_tasks =
    List.map
      (fun (module TC : Task_cli.S) -> Spectec.Task.Pack (module TC.Task))
      task_clis
  in
  let cmd =
    Core.Command.basic
      ~summary:("Run batch over all " ^ Tgt.name ^ " input specs")
    @@
    let open Core.Command.Let_syntax in
    let open Core.Command.Param in
    let%map mode = Cli_args.Interpreter.mode_flag
    and check_determinism = Cli_args.Interpreter.det_flag
    and verbose = flag "-v" no_arg ~doc:" verbose: print progress for each test"
    and batch_dir = Cli_args.Batch.dir_flag
    and cli_source = Cli_args.Spec.source_flag
    and checkpoint = Cli_args.Checkpoint.flags
    and config = Cli_args.Interpreter.config_flags
    and color = Cli_args.Output.color_flag in
    fun () ->
      guard_errors_only ~color @@ fun () ->
      let open Spectec in
      let ansi = resolve_ansi ~out:Unix.stdout color in
      let* () = validate_config config ~mode in
      let* cfg = Config_file.load ~target:Tgt.name () in
      let source =
        Spec_source.resolve ~from_cli:cli_source
          ~from_config_file:cfg.Config_file.spec_source
          ~default_dir:Tgt.spec_dir
      in
      let* spec_files, spec_al, henv = load_al_spec source in
      let mode = Interp_mode.resolve ~henv mode in
      let batch_dir =
        match batch_dir with None -> cfg.Config_file.batch_dir | some -> some
      in
      let checkpoint_config : Batch.Checkpoint.config =
        {
          output_file = checkpoint.output;
          resume_from = checkpoint.resume;
          save_interval = checkpoint.save_interval;
        }
      in
      let* results =
        Batch.run_target ~config ~check_determinism ?test_dir:batch_dir ~ansi
          ~checkpoint_config ~verbose ~mode ~spec_files spec_al packed_tasks
      in
      List.iter
        (fun Batch.{ task_name; summary; failures } ->
          let passed = Batch.summary_passed summary in
          let failed = Batch.summary_failed summary in
          let passed_str =
            Diagnostic.Ansi.style ansi [ Diagnostic.Ansi.Green ]
              (Printf.sprintf "%d/%d passed" passed summary.total)
          in
          let failed_str = Printf.sprintf "%d failed" failed in
          let failed_str =
            if failed > 0 then
              Diagnostic.Ansi.style ansi [ Diagnostic.Ansi.Red ] failed_str
            else failed_str
          in
          Format.printf "%s: %s, %s\n" task_name passed_str failed_str;
          List.iter
            (fun Batch.{ source; kind } ->
              let label =
                Diagnostic.Ansi.style ansi [ Diagnostic.Ansi.Red ]
                  (Printf.sprintf "%-16s" (Batch.failure_label kind))
              in
              Format.printf "  %s %s\n" label source)
            failures)
        results;
      Ok ()
  in
  (name, cmd)

let make_checkpoint (module Tgt : Spectec.Target.S) ~name =
  let report_command =
    Core.Command.basic ~summary:"Decode and display checkpoint contents"
    @@
    let open Core.Command.Let_syntax in
    let open Core.Command.Param in
    let%map checkpoint_file = anon ("checkpoint-file" %: string)
    and config = Cli_args.Interpreter.config_flags
    and color = Cli_args.Output.color_flag in
    fun () ->
      guard_unit ~color @@ fun () ->
      let* cfg = Config_file.load ~target:Tgt.name () in
      let source =
        Spec_source.resolve ~from_cli:None
          ~from_config_file:cfg.Config_file.spec_source
          ~default_dir:Tgt.spec_dir
      in
      let* spec_files, spec_al, _henv = load_al_spec source in
      let* checkpoint =
        Batch.Checkpoint.verify_and_load ~file:checkpoint_file ~spec_files
          ~verbose:true
      in
      Batch.Checkpoint.display_report ~spec:spec_al ~config checkpoint;
      Ok ()
  in
  let merge_command =
    Core.Command.basic ~summary:"Merge two checkpoint files"
    @@
    let open Core.Command.Let_syntax in
    let open Core.Command.Param in
    let%map checkpoint_file1 = anon ("checkpoint-file-1" %: string)
    and checkpoint_file2 = anon ("checkpoint-file-2" %: string)
    and output_file =
      flag "--output" (required string)
        ~doc:"FILE output file for merged checkpoint"
    and color = Cli_args.Output.color_flag in
    fun () ->
      guard_unit ~color @@ fun () ->
      let* spec_files = Spec_source.files (Spec_source.Dir Tgt.spec_dir) in
      let* checkpoint1 =
        Batch.Checkpoint.verify_and_load ~file:checkpoint_file1 ~spec_files
          ~verbose:false
      in
      let* checkpoint2 =
        Batch.Checkpoint.verify_and_load ~file:checkpoint_file2 ~spec_files
          ~verbose:false
      in
      let* merged = Batch.Checkpoint.merge checkpoint1 checkpoint2 in
      Batch.Checkpoint.save_to_file ~file:output_file merged;
      Format.printf "Merged checkpoint saved to: %s\n" output_file;
      Format.printf "  Checkpoint 1: %d tests\n"
        (List.length checkpoint1.completed_inputs);
      Format.printf "  Checkpoint 2: %d tests\n"
        (List.length checkpoint2.completed_inputs);
      Format.printf "  Merged: %d tests\n" (List.length merged.completed_inputs);
      Ok ()
  in
  let cmd =
    Core.Command.group ~summary:"Checkpoint utilities"
      [ ("report", report_command); ("merge", merge_command) ]
  in
  (name, cmd)
