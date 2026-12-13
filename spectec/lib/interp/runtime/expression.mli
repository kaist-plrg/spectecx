module type Interpreter = sig
  type annotation

  (** Raise the native interpreter's failure exception on [Error]. *)
  val get_exn : 'a Common.Attempt.attempt -> 'a

  val error : Common.Location.t -> string -> 'a
end

(** The evaluator emits the value events described in
    {!Instrumentation_api.Value_event} for expression evaluation and pattern
    matching. *)
module Make (I : Interpreter) : sig
  type exp = I.annotation Lang.Il.Expression.t
  type arg = I.annotation Lang.Il.Expression.arg

  (** Bind values to variables, replacing existing bindings. Constructor names
      and record-field layouts must already agree. Iterations export only their
      declared variables. *)
  val assign_exp :
    ('f, 'r) Context.t -> exp:exp -> value:Lang.Il.value -> ('f, 'r) Context.t

  val assign_exps :
    ('f, 'r) Context.t ->
    exps:exp list ->
    values:Lang.Il.value list ->
    ('f, 'r) Context.t

  (** Bind arguments in the callee. Resolve function references in the caller.
  *)
  val assign_args :
    ('f, 'r) Context.t ->
    caller:('f, 'r) Context.t ->
    args:arg list ->
    values:Lang.Il.value list ->
    ('f, 'r) Context.t

  (** The value must already satisfy the target type's runtime check. *)
  val downcast :
    Lang.Il.value ->
    to_typ:Lang.Il.typ ->
    ctx:('f, 'r) Context.t ->
    Lang.Il.value

  (** Evaluate the [SubE] type check on values from well-typed programs. This is
      not a general validator for arbitrary values. *)
  val matches_type :
    Lang.Il.value -> typ:Lang.Il.typ -> ctx:('f, 'r) Context.t -> bool

  val matches_pattern : Lang.Il.value -> pattern:Lang.Il.pattern -> bool

  (** [call_func] receives unevaluated arguments and must evaluate them in the
      supplied caller context. *)
  val eval_exp :
    exp ->
    ctx:('f, 'r) Context.t ->
    call_func:
      (('f, 'r) Context.t ->
      Lang.Il.id ->
      Lang.Il.targ list ->
      arg list ->
      Lang.Il.value) ->
    Lang.Il.value

  val eval_exps :
    exp list ->
    ctx:('f, 'r) Context.t ->
    call_func:
      (('f, 'r) Context.t ->
      Lang.Il.id ->
      Lang.Il.targ list ->
      arg list ->
      Lang.Il.value) ->
    Lang.Il.value list

  val eval_args :
    arg list ->
    ctx:('f, 'r) Context.t ->
    call_func:
      (('f, 'r) Context.t ->
      Lang.Il.id ->
      Lang.Il.targ list ->
      arg list ->
      Lang.Il.value) ->
    Lang.Il.value list
end
