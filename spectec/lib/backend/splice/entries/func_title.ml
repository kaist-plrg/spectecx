(** Entries for [${func-title-source: ids}], [${func-title-prose: ids}] and
    [${func-title-latex: ids}] render the signatures of the functions named by
    [ids].

    Both source and prose entries include built-in functions. *)

open Lang
open Common.Annotated

(* Source *)

let source_key_of_def (def : El.def) : (string * El.def) option =
  match def.it with
  | DecD (id, _, _, _, _) -> Some (id.it, def)
  | BuiltinDecD (id, _, _, _, _) -> Some (id.it, def)
  | _ -> None

let source_extract (spec_el : El.spec) : (string * string) list =
  spec_el
  |> List.filter_map source_key_of_def
  |> List.map (fun (key, def) -> (key, El.Print.string_of_def def))

let source : El.spec Anchor.entry =
  {
    frame =
      {
        name = "func-title-source";
        prefix = Anchor.prefix_source;
        suffix = Anchor.suffix_source;
        separator = "\n\n";
        header = false;
      };
    extract = source_extract;
  }

let prose_extract (spec_pl : Pl.spec) : (string * string) list =
  List.filter_map
    (fun (def_pl : Pl.def) ->
      match def_pl.node.it with
      | DecD (id, tparams, args, _, _) | BuiltinDecD (id, tparams, args, _) ->
          Some
            ( id.it,
              Pl.Render.render_func_title_adoc def_pl.hints id tparams args )
      | _ -> None)
    spec_pl

let prose : Pl.spec Anchor.entry =
  {
    frame =
      {
        name = "func-title-prose";
        prefix = "[.sidebar-title]\n" ^ Anchor.prefix_prose;
        suffix = Anchor.suffix_prose;
        separator = "\n\n";
        header = true;
      };
    extract = prose_extract;
  }

let latex : Pass.elaborable Anchor.entry =
  Anchor.latex_entry ~name:"func-title-latex" Latex.function_signatures
