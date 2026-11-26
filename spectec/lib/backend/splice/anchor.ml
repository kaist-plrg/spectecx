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

type 'spec entry = { frame : frame; extract : 'spec -> (string * string) list }
