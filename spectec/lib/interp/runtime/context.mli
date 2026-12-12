open Common.Domain
module Var = Envs.Interp.Var
module Value = Lang.Il.Value
module Syntax = Envs.Il.Syntax

exception Error of Common.Location.t * string

(** Raise [Error] with the combined failure locations and messages on failure.
*)
val get_exn : 'a Common.Attempt.attempt -> 'a

type signature = {
  tparams : Lang.Il.tparam list;
  typs_input : Lang.Il.typ list;
}

type 'body func =
  | Builtin of signature * Lang.Il.typ
  | Defined of signature * 'body

type 'body rel = { mode : (Lang.Il.typ, unit) Lang.Il.Mode.t; body : 'body }

val signature_of_args :
  tparams:Lang.Il.tparam list -> 'ann Lang.Il.Expression.arg list -> signature

(** Binding updates preserve the original context. Derived contexts share global
    definitions, builtins, and the mutable invocation cache. *)
type ('func_body, 'rel_body) t

module Global : sig
  type ('func_body, 'rel_body) definition =
    | Syntax of TId.t * Syntax.t
    | Function of FId.t * 'func_body func
    | Relation of RId.t * 'rel_body rel
end

(** [make_exn] builds the builtins, invocation cache and opaque types from
    [target]. It raises [Error] for duplicate opaque type bindings, opaque
    declarations without a target binding, or duplicate identifiers within a
    definition category. It raises [Failure] for duplicate builtin definitions
    in the target. *)
val make_exn :
  ('f, 'r) Global.definition list ->
  target:(module Target.S) ->
  check_determinism:bool ->
  ('f, 'r) t

(** Local value bindings in scope, without global definitions. *)
val local_values : ('f, 'r) t -> Envs.Interp.VEnv.t

val find_value_opt : ('f, 'r) t -> var:Var.t -> Value.t option
val find_value_exn : ('f, 'r) t -> var:Var.t -> Value.t

(** Syntax-definition and function lookups prefer local bindings to global
    definitions. *)
val find_syntax_opt : ('f, 'r) t -> id:TId.t -> Syntax.t option

val find_syntax_exn : ('f, 'r) t -> id:TId.t -> Syntax.t
val find_func_opt : ('f, 'r) t -> id:FId.t -> 'f func option
val find_func_exn : ('f, 'r) t -> id:FId.t -> 'f func
val find_rel_opt : ('f, 'r) t -> id:RId.t -> 'r rel option
val find_rel_exn : ('f, 'r) t -> id:RId.t -> 'r rel
val has_value : ('f, 'r) t -> var:Var.t -> bool
val has_local_func : ('f, 'r) t -> id:FId.t -> bool

(** Checked insertion rejects existing bindings and repeated incoming keys.
    Syntax-definition and function checks also include visible global
    definitions. *)
val add_value_exn : ('f, 'r) t -> var:Var.t -> value:Value.t -> ('f, 'r) t

val add_values_exn : ('f, 'r) t -> bindings:(Var.t * Value.t) list -> ('f, 'r) t

val add_syntaxes_exn :
  ('f, 'r) t -> bindings:(TId.t * Syntax.t) list -> ('f, 'r) t

val add_func_exn : ('f, 'r) t -> id:FId.t -> func:'f func -> ('f, 'r) t

(** Insert or replace a value binding. *)
val set_value : ('f, 'r) t -> var:Var.t -> value:Value.t -> ('f, 'r) t

(** Insert or replace value bindings. Later entries take precedence when a
    variable occurs more than once. *)
val set_values : ('f, 'r) t -> bindings:(Var.t * Value.t) list -> ('f, 'r) t

(** Remove local type, function, and value bindings. Global definitions,
    builtins, the cache, and the determinism setting are retained. *)
val for_call : ('f, 'r) t -> ('f, 'r) t

(** Retain local types and functions, without local value bindings. *)
val without_values : ('f, 'r) t -> ('f, 'r) t

(** Substitute local type bindings in [targs]. *)
val resolve_targs : ('f, 'r) t -> targs:Lang.Il.targ list -> Lang.Il.targ list

(** {2 Iteration}

    Expansion binds input variables in one context per body evaluation.
    Collection combines body results into option/list values or bindings. Nested
    [iterexps] and [iterinstrs] are ordered innermost first. *)

(** Expand [vars] into body contexts. Mixed option presence or unequal list
    lengths return [Error]. Empty [vars] yields one context for [Opt], none for
    [List]. *)
val expand_iteration_inputs :
  ('f, 'r) t ->
  iter:Lang.Il.iter ->
  vars:Lang.Il.var list ->
  ('f, 'r) t list Common.Attempt.attempt

(** Collect body results into an option/list of complete type [result_typ].
    Raise [Error] for multiple results under [Opt]. *)
val collect_iteration_value :
  Value.t list -> iter:Lang.Il.iter -> result_typ:Lang.Il.typ' -> Value.t

(** Collect [vars] across body result contexts, appending [iter] to each
    binding's iterations. Raise [Error] for missing bindings or multiple values
    for an [Opt] binding. *)
val collect_iteration_bindings :
  ('f, 'r) t list ->
  iter:Lang.Il.iter ->
  vars:Lang.Il.var list ->
  (Var.t * Value.t) list

(** Emits instruction events around [f]. On return, [success_and_ctx] supplies
    the outcome and context. If [f] raises, the exit reports failure and uses
    the input context. The exit reads the variables named by [ids], which is
    forced only when handlers are active. *)
val with_instr_events :
  ('f, 'r) t ->
  instr:Instrumentation_api.Event.instr ->
  at:Common.Location.t ->
  ids:IdSet.t Lazy.t ->
  success_and_ctx:('a -> bool * ('f, 'r) t) ->
  f:(unit -> 'a) ->
  'a

(** Expands [vars_input] and replaces [vars_output] for each iteration. Emits
    repetition events at [at] and stops at the first [Error]. Calls [f] directly
    when [iterinstrs] is empty. *)
val eval_iterations :
  ('f, 'r) t ->
  at:Common.Location.t ->
  iterinstrs:Lang.Al.iterinstr list ->
  f:(('f, 'r) t -> ('f, 'r) t Common.Attempt.attempt) ->
  ('f, 'r) t Common.Attempt.attempt

(** Tests [f] in each body context, emitting repetition events at [at]. Stops at
    [false] or an input mismatch. No body contexts yields [Ok true]. Calls [f]
    directly when [iterexps] is empty. *)
val for_all_body_contexts :
  ('f, 'r) t ->
  at:Common.Location.t ->
  iterexps:Lang.Il.iterexp list ->
  f:(('f, 'r) t -> bool) ->
  bool Common.Attempt.attempt

val has_determinism_checks : ('f, 'r) t -> bool
val opaque_types : ('f, 'r) t -> Opaque_types.t
val has_builtin : ('f, 'r) t -> id:Lang.Il.id -> bool

val call_builtin :
  ('f, 'r) t ->
  callback:Builtins.Callback.t ->
  id:Lang.Il.id ->
  targs:Lang.Il.targ list ->
  values:Value.t list ->
  Value.t Builtins.result

val check_func_inputs_exn :
  ('f, 'r) t ->
  id:Lang.Il.id ->
  targs:Lang.Il.targ list ->
  values:Value.t list ->
  unit

val check_rel_inputs_exn :
  ('f, 'r) t -> id:Lang.Il.id -> values:Value.t list -> unit

(** Return [f ()] or a cached result for the same [id] and equal [values]. The
    second component is [true] for a cache hit. *)
val memoize_func :
  ('f, 'r) t ->
  id:FId.t ->
  values:Value.t list ->
  f:(unit -> (Value.t, 'error) result) ->
  (Value.t, 'error) result * bool

(** Like {!memoize_func}, for relation outputs. *)
val memoize_rel :
  ('f, 'r) t ->
  id:RId.t ->
  values:Value.t list ->
  f:(unit -> (Value.t list, 'error) result) ->
  (Value.t list, 'error) result * bool

(** Emit a [Combined] value event for [value], built by an iteration of kind
    [iter] over [vars]. The event's sources are the lists or options bound to
    [vars] in the context, followed by the elements or content of [value]. Does
    nothing when no value handler subscribes. *)
val emit_iteration :
  ('f, 'r) t ->
  vars:Lang.Il.var list ->
  iter:Lang.Il.iter ->
  value:Value.t ->
  unit
