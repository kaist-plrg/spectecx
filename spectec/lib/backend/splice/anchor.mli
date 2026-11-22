(** Splice anchors. *)

type frame = {
  name : string;
  prefix : string;
      (** The driver emits [prefix] before the rendered text of an anchor's
          keys. *)
  suffix : string;
      (** The driver emits [suffix] after the rendered text of an anchor's keys.
      *)
  separator : string;
      (** The driver emits [separator] between the rendered texts of an anchor's
          keys. *)
  header : bool;
      (** If [true], the driver emits [[[key]]] before the prefix on the first
          anchor that resolves a given key. *)
}

val prefix_source : string
val suffix_source : string
val prefix_prose : string
val suffix_prose : string

type 'spec entry = {
  frame : frame;
  extract : 'spec -> (string * string) list;
      (** Returns [(key, rendered_text)] pairs. *)
}

(** [latex_entry ~name render] gives each key its own [latexmath] block. Prose
    entries supply the [[[key]]] link targets. *)
val latex_entry :
  name:string ->
  (Pass.elaborable -> (string * Latex.t) list) ->
  Pass.elaborable entry
