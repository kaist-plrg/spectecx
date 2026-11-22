(** [${func-source: ids}] and [${func-prose: ids}] — function bodies, keyed by
    function id.

    The source side aggregates every [DefD] equation declared for the same
    function id. The prose side reads the function body block from the PL
    [DecD]. *)

open Lang
open Common.Annotated

let source_extract (spec_el : El.spec) : (string * string) list =
  spec_el
  |> List.filter_map (fun (def : El.def) ->
         match def.it with
         | DefD (id, _, _, _, _) -> Some (id.it, def)
         | _ -> None)
  |> Common.Group.in_order
  |> List.map (fun (key, defs) ->
         let body =
           defs |> List.map El.Print.string_of_def |> String.concat "\n\n"
         in
         (key, body))

let source : El.spec Anchor.entry =
  {
    frame =
      {
        name = "func-source";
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
      | DecD (id, tparams, args, block, elseblock_opt) ->
          Some
            ( id.it,
              Pl.Render.render_defined_func_def def_pl.hints
                (id, tparams, args, block, elseblock_opt) )
      | _ -> None)
    spec_pl

let prose : Pl.spec Anchor.entry =
  {
    frame =
      {
        name = "func-prose";
        prefix = Anchor.prefix_prose;
        suffix = Anchor.suffix_prose;
        separator = "\n\n";
        header = true;
      };
    extract = prose_extract;
  }
