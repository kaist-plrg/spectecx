(** Splice anchors. *)

type frame = {
  name : string;
  prefix : string;
  suffix : string;
  separator : string;
  header : bool;
}

let prefix_collapsible ~(title : string) =
  "ifdef::backend-html5[]\n." ^ title ^ "\n[%collapsible]\n====\n"

let suffix_collapsible = "====\n\n[.empty]\n--\n\n\n--\n\n" ^ "endif::[]"

let prefix_source =
  prefix_collapsible ~title:"Click to view the specification source" ^ "----\n"

let suffix_source = "\n----\n" ^ suffix_collapsible
let prefix_prose = "****\n"
let suffix_prose = "\n****"
let open_latexmath = "[latexmath]\n++++\n"
let close_latexmath = "\n++++\n"

let prefix_latex =
  prefix_collapsible ~title:"Click to view the mathematical definition"
  ^ open_latexmath

let suffix_latex = close_latexmath ^ suffix_collapsible

(* A [latexmath] block holds one display formula, so open a new block
   for each key. *)
let separator_latex = close_latexmath ^ "\n" ^ open_latexmath

type 'spec entry = { frame : frame; extract : 'spec -> (string * string) list }

let latex_entry ~(name : string)
    (render : Pass.elaborable -> (string * Latex.t) list) :
    Pass.elaborable entry =
  {
    frame =
      {
        name;
        prefix = prefix_latex;
        suffix = suffix_latex;
        separator = separator_latex;
        (* Links target the prose because the LaTeX block starts collapsed. *)
        header = false;
      };
    extract =
      (fun spec ->
        render spec
        |> List.map (fun (key, formula) -> (key, Latex.to_string formula)));
  }
