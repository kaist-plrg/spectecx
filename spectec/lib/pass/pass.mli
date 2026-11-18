(** The pipeline passes share one {!error} type for parse, elaboration and algo
    failures. *)

type error
type spec_source = Parse.spec_source = { filename : string; contents : string }

val error_to_diagnostics : error -> Diag.Bag.t
val parse_source : spec_source -> (Lang.El.spec, error) result
val parse_sources : spec_source list -> (Lang.El.spec, error) result
val parse_files : string list -> (Lang.El.spec, error) result

(** EL accepted by elaboration. *)
type elaborable = private Lang.El.spec

val elaborate : Lang.El.spec -> (elaborable * Lang.Il.spec, error) result

val elaborate_and_algorithmize :
  Lang.El.spec -> (elaborable * Lang.Il.spec * Lang.Al.spec, error) result

val structure : Lang.Al.spec -> Lang.Sl.spec
val henv_of_el_spec : Lang.El.spec -> Hints.Henv.t
val henv_load_il_spec : Hints.Henv.t -> spec:Lang.Il.spec -> Hints.Henv.t
val annotate : henv:Hints.Henv.t -> Lang.Sl.spec -> Pl.spec
val shorten : Pl.spec -> Pl.spec
