(** Debugger engine: follows an AL run through its events and decides where it
    stops, leaving commands and display to a frontend.

    Breakpoints ({!Breakpoints}) name a relation, one of its rules, or a written
    premise of a rule or function clause ({!Sites}). Stepping stops at the
    premises written in the spec, skipping those the algo pass synthesized.

    The engine keeps one debugging session at a time: {!handler} builds the
    handler that runs it, and the other functions act on it, from the frontend's
    hooks. *)

module Il = Lang.Il
module Location = Common.Location
module VEnv = Envs_interp.VEnv

(** A request the engine refuses, with a message for the user. *)
exception Error of string

(** Frontends raise [Quit] to abort the run. The debug command catches it and
    exits with status 1. *)
exception Quit

(** {1 Breakpoints} *)

type site = Sites.site = { owner : string; span : Location.t; hit : Location.t }

type target = Breakpoints.target =
  | Rel of string
  | Rule of string * string
  | Prem of site

type breakpoint = Breakpoints.breakpoint = { number : int; target : target }

(** [Rel], [Rel/rule], or [file:line in owner]. *)
val string_of_target : target -> string

(** The spec file that [file] names (see {!Sites.file}). Raises {!Error} when no
    file, or more than one, matches. *)
val spec_file : string -> string

(** The written premise at [line] of the spec file named by [file] (as in
    {!spec_file}), or else the next one in the same rule or clause. Raises
    {!Error} when there is none. *)
val premise_at : file:string -> line:int -> site

(** {!Sites.canonical_path}. *)
val canonical_path : string -> string

(** Adds a breakpoint at [target], or returns the one already there. Raises
    {!Error} when no relation or rule matches. *)
val add_breakpoint : target -> [ `New of breakpoint | `Existing of breakpoint ]

(** Raises {!Error} when there is no breakpoint with that number. *)
val delete_breakpoint : int -> unit

(** In the order they were set. *)
val breakpoints : unit -> breakpoint list

(** {1 Calls} *)

(** A call in progress. *)
type frame = {
  name : string;
      (** [Rel], or [Rel/rule] once a rule is tried. Function calls use [$func],
          or [$func/i] once clause [i] is tried, counting from 0. *)
  call_site : Location.t;
  location : Location.t;  (** its current rule, clause, or definition *)
  premise : Location.t option;  (** the written premise it is at *)
  inputs : Il.Value.t list;
  env : VEnv.t;  (** the bindings in scope *)
}

(** The calls in progress, innermost first. *)
val frames : unit -> frame list

(** The bindings in [frame]'s scope whose full name matches [name], as
    {!Envs_interp.Var.to_string} prints it (e.g. [K_t*]). If no full name
    matches, returns every binding whose identifier is [name], at any iteration
    depth. *)
val find_local : frame -> string -> (Envs_interp.Var.t * Il.Value.t) list

(** {1 Running} *)

(** What a finished call produced. *)
type call_result =
  | Failed
  | Rel_outputs of Il.Value.t list  (** empty when the relation just holds *)
  | Func_output of Il.Value.t

(** Why the run stopped. *)
type stop_reason =
  | Breakpoints of breakpoint list
      (** One breakpoint, or a rule's and one on its first written premise. *)
  | Stepped of Location.t  (** at this written premise *)
  | Premise_failed of Location.t
      (** The step ended at this written premise because it failed, or a check
          on its results did, so its rule or clause does not apply. *)
  | Returned of { name : string; result : call_result }
      (** The call being finished returned. At this stop, {!frames} starts with
          its caller. *)

(** How a step moves from a stop. [In] stops at the next written premise,
    entering calls. [Over] steps over calls. Both also stop at
    {!Premise_failed}. [Out] runs until the current call returns. *)
type motion = In | Over | Out

(** How to go on from a stop. *)
type resume = Continue | Step of motion

(** Builds a session handler driven by three frontend callbacks.

    [before_run] runs once the spec is loaded. The run starts when [before_run]
    returns.

    [stopped] receives the reason whenever the run pauses. The run waits for
    [stopped] to return, then continues as the returned [resume] specifies.

    [after_run] runs once the run has ended, whether it succeeded or failed. *)
val handler :
  before_run:(unit -> unit) ->
  stopped:(stop_reason -> resume) ->
  after_run:(unit -> unit) ->
  (module Instrumentation_api.Handler.S)
