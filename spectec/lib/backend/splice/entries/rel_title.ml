(** Entries for [${rel-title-source: ids}], [${rel-title-prose: ids}] and
    [${rel-title-latex: ids}] render the headers of the relations named by
    [ids]. *)

open Lang
open Common.Annotated

(* Source *)

let source_key_of_def (def : El.def) : (string * El.def) option =
  match def.it with RelD (id, _, _) -> Some (id.it, def) | _ -> None

let source_extract (spec_el : El.spec) : (string * string) list =
  spec_el
  |> List.filter_map source_key_of_def
  |> List.map (fun (key, def) -> (key, El.Print.string_of_def def))

let source : El.spec Anchor.entry =
  {
    frame =
      {
        name = "rel-title-source";
        prefix = Anchor.prefix_source;
        suffix = Anchor.suffix_source;
        separator = "\n\n";
        header = false;
      };
    extract = source_extract;
  }

(* Prose *)

let prose_extract (spec_pl : Pl.spec) : (string * string) list =
  spec_pl
  |> List.filter_map (fun (def_pl : Pl.def) ->
         match def_pl.node.it with
         | RelD (id, sig_, exps, _, _) ->
             Some
               (id.it, Pl.Render.render_rel_title_adoc def_pl.hints id sig_ exps)
         | _ -> None)

let prose : Pl.spec Anchor.entry =
  {
    frame =
      {
        name = "rel-title-prose";
        prefix = "[.sidebar-title]\n" ^ Anchor.prefix_prose;
        suffix = Anchor.suffix_prose;
        separator = "\n\n";
        header = true;
      };
    extract = prose_extract;
  }

(* LaTeX *)

let latex : Pass.elaborable Anchor.entry =
  Anchor.latex_entry ~name:"rel-title-latex" Latex.relation_signatures
