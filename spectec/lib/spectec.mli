(** Spectec - Entrypoint API facade.

    Provides the core pipeline, a unified interpreter entry point, and the core
    type modules (Error, Task, Target). *)

module Error = Error
module Task = Task
module Target = Target
module Interp_mode = Interp_mode
module Diagnostic = Diag

type 'a result = ('a, Error.t) Stdlib.result

(** {1 Diagnostics}

    A diagnostic is a single message about the spec (an error, a warning, or a
    note) tied to a place in the source. The pipeline passes (parse, elaborate,
    interpret) report warnings as they run; {!with_warnings} and
    {!with_diagnostics} run a pass and hand those back as a [Diag.Bag.t], so
    callers gather them in one place instead of by hand. *)

(** [with_warnings f] runs [f] and returns its result together with every
    warning [f] reported. Warnings are cleared first, so the bag holds only the
    ones from this call. *)
val with_warnings : (unit -> 'a) -> 'a * Diag.Bag.t

(** [with_diagnostics f] is like {!with_warnings}, but when [f] returns
    [Error e] the error [e] is turned into a diagnostic and added to the bag
    too. The bag is then the complete set to show the user: the warnings plus
    the error the run failed with. *)
val with_diagnostics : (unit -> 'a result) -> 'a result * Diag.Bag.t

(** {1 Spec membership}

    A spec is elaborated from an ordered set of [.spectec] files; a [*.spec]
    marker file (e.g. [specs/p4/p4.spec]) marks its directory as the root of one
    spec. *)

(** [find_spec_root_opt directory] is the nearest directory holding a [*.spec]
    marker among [directory] and its ancestors, if any. *)
val find_spec_root_opt : string -> string option

(** [collect_spec_files dir] lists the [.spectec] files under [dir], including
    files in nested directories by default. With [recursive:false], it lists
    only files directly inside [dir]. Both modes use {!compare_spec_files} to
    order files, so digit runs in names compare as numbers ([5.9-] before
    [5.11-]).

    - fact: An entry with a [.spectec] name is listed even when it cannot be
      read, such as a broken symbolic link. *)
val collect_spec_files : ?recursive:bool -> string -> string list

(** - fact: [is_spec_marker filename] tests whether [filename] names a [*.spec]
      marker file. *)
val is_spec_marker : string -> bool

(** Compare file paths in natural order, component by component. *)
val compare_spec_files : string -> string -> int

(** {1 Pipeline transformations} *)

(** Spec source [contents] paired with the [filename] its diagnostics are
    attributed to. [contents] may be a file's bytes on disk or an unsaved editor
    buffer; a synthetic input, such as a reparse check, uses an angle-bracketed
    name like [<roundtrip>]. *)
type spec_source = Pass.spec_source = { filename : string; contents : string }

val parse_spec_source : spec_source -> Lang.El.spec result

(** Parses each source in order into one concatenated spec. Order matters:
    parsing shares an atom and variable table, so each source must follow those
    it takes names from. *)
val parse_spec_sources : spec_source list -> Lang.El.spec result

(** Reads and parses each path in order into one concatenated spec; each path
    becomes the [filename] labeling its own diagnostics. The on-disk counterpart
    of {!parse_spec_sources}. *)
val parse_spec_files : string list -> Lang.El.spec result

val elaborate : Lang.El.spec -> Lang.Il.spec result

(** Runs algo on the rules and clauses accepted by elaboration, including when
    elaboration reports errors elsewhere. Returns errors from elaboration and
    algo. *)
val elaborate_and_algorithmize : Lang.El.spec -> Lang.Al.spec result

val structure : Lang.Al.spec -> Lang.Sl.spec
val henv_of_el_spec : Lang.El.spec -> Hints.Henv.t
val henv_with_al_spec : Hints.Henv.t -> Lang.Al.spec -> Hints.Henv.t
val annotate : henv:Hints.Henv.t -> Lang.Sl.spec -> Pl.spec
val shorten : Pl.spec -> Pl.spec

(** Validate instrumentation config against the current mode. *)
val validate_config :
  Instrumentation.Config.t -> mode:Interp_mode.request -> unit result

(** {1 Unified interpreter entry points}

    [eval_task] and [eval_task_with_instrumentation] parse task input and run
    the selected interpreter with fresh target state. *)

(** Evaluate without instrumentation session. Use when a session is managed
    externally (e.g., suite-level wrapping). With [check_determinism=true], the
    interpreter rejects multiple successful alternatives, even when their
    outputs agree. [check_determinism] defaults to [false]. *)
val eval_task :
  (module Task.S with type input = 'i) ->
  ?check_determinism:bool ->
  mode:Interp_mode.t ->
  spec_al:Lang.Al.spec ->
  'i ->
  Lang.Il.Value.t list result

(** Evaluate with instrumentation wrapping the call. The task decodes its input
    through [parse_input] inside the instrumentation session, so handlers
    receive the events that the decoder emits.
    [Instrumentation.with_instrumentation] finishes handlers and closes outputs
    when the call returns or raises, including when decoding fails. See
    {!eval_task} for [check_determinism]. *)
val eval_task_with_instrumentation :
  (module Task.S with type input = 'i) ->
  ?config:Instrumentation.Config.t ->
  ?check_determinism:bool ->
  mode:Interp_mode.t ->
  spec_al:Lang.Al.spec ->
  'i ->
  Lang.Il.Value.t list result
