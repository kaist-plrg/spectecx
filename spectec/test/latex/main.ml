(** Prints LaTeX math for variable types, relation types, rule conclusions and
    premises, substituting the renderer's error message for rejected forms.

    [--definitions] elaborates the spec and prints the LaTeX for signatures,
    rules and clauses. [--count-definitions] takes a spec directory and renders
    the same formulas. A rendering exception fails the run. On success the test
    prints only the counts by kind. *)

open Lang.El
module Diagnostic = Spectec.Diagnostic

let print_formula (render : unit -> Latex.t) : unit =
  match render () with
  | formula -> print_endline (Latex.to_string formula)
  | exception Invalid_argument message -> print_endline message

let print_def (def : def) : unit =
  match def.it with
  | VarD (id, plaintyp, _) ->
      Printf.printf "[%s]\n" id.it;
      print_formula (fun () -> Latex.of_typ (PlainT plaintyp))
  | RelD (id, nottyp, _) ->
      Printf.printf "[%s]\n" id.it;
      print_formula (fun () -> Latex.of_typ (NotationT nottyp))
  | RuleD (id_rel, id_rule, exp, prems) ->
      Printf.printf "[%s/%s]\n" id_rel.it id_rule.it;
      print_formula (fun () -> Latex.of_exp exp);
      List.iter
        (fun prem ->
          print_string "-- ";
          print_formula (fun () -> Latex.of_prem prem))
        prems
  | SynD _ | TypD _ | BuiltinDecD _ | DecD _ | DefD _ | SepD -> ()

let print_terms (spec : spec) : unit = List.iter print_def spec

let renderers_by_kind :
    (string * (Spectec.elaborable -> (string * Latex.t) list)) list =
  [
    ("relation-signature", Latex.relation_signatures);
    ("rules", Latex.rules_by_relation);
    ("function-signature", Latex.function_signatures);
    ("clauses", Latex.clauses_by_function);
  ]

let print_definitions (spec : Spectec.elaborable) : unit =
  List.iter
    (fun (kind, render) ->
      List.iter
        (fun (name, formula) ->
          Printf.printf "[%s %s]\n%s\n" kind name (Latex.to_string formula))
        (render spec))
    renderers_by_kind

let print_definition_counts (spec : Spectec.elaborable) : unit =
  List.iter
    (fun (kind, render) ->
      let formulas = render spec in
      List.iter (fun (_, formula) -> ignore (Latex.to_string formula)) formulas;
      Printf.printf "%s: %d\n" kind (List.length formulas))
    renderers_by_kind

let exit_with_error (error : Spectec.Error.t) : 'a =
  prerr_string
    (Diagnostic.Render.render_bag ~ansi:Diagnostic.Ansi.plain
       (Spectec.Error.to_diagnostics error));
  exit 1

let elaborate_files (filenames : string list) : Spectec.elaborable =
  match Result.bind (Spectec.parse_spec_files filenames) Spectec.elaborate with
  | Ok (spec, _) -> spec
  | Error error -> exit_with_error error

let () =
  match List.tl (Array.to_list Sys.argv) with
  | [ "--count-definitions"; directory ] ->
      print_definition_counts
        (elaborate_files (Spectec.collect_spec_files directory))
  | "--definitions" :: filenames ->
      print_definitions (elaborate_files filenames)
  | filenames -> (
      match Spectec.parse_spec_files filenames with
      | Ok spec -> print_terms spec
      | Error error -> exit_with_error error)
