(** The shared invocation steps raise [Context.Error] on error. *)

(** [invoke_func] emits [Func_enter] and [Func_exit] for builtins and defined
    functions. On success, it emits an [Invoked] value event, marked [cached]
    for a cache hit. For a defined function, [eval_body] receives a fresh callee
    context with the type arguments bound. Builtin callbacks pass a function's
    result to [get_exn], which raises the interpreter's failure exception on
    [Error]. *)
val invoke_func :
  ('f, 'r) Context.t ->
  id:Lang.Il.id ->
  targs:Lang.Il.targ list ->
  values:Lang.Il.Value.t list ->
  eval_body:
    (caller:('f, 'r) Context.t ->
    callee:('f, 'r) Context.t ->
    id:Lang.Il.id ->
    values:Lang.Il.Value.t list ->
    'f ->
    (Lang.Il.Value.t, 'error) result) ->
  get_exn:((Lang.Il.Value.t, 'error) result -> Lang.Il.Value.t) ->
  (Lang.Il.Value.t, 'error) result

(** The returned callback checks the values passed by a builtin against the
    called function's signature, then invokes that function in a fresh call
    context. *)
val callback :
  ('f, 'r) Context.t ->
  eval_body:
    (caller:('f, 'r) Context.t ->
    callee:('f, 'r) Context.t ->
    id:Lang.Il.id ->
    values:Lang.Il.Value.t list ->
    'f ->
    (Lang.Il.Value.t, 'error) result) ->
  get_exn:((Lang.Il.Value.t, 'error) result -> Lang.Il.Value.t) ->
  Builtins.Callback.t

(** [None] means that the event wrapper's body raised an exception. *)
val is_success : ('a, 'error) result option -> bool

(** [with_clause_events] emits [Clause_enter] and [Clause_exit] around [f],
    using the context's local values as the clause's environment. *)
val with_clause_events :
  ('f, 'r) Context.t ->
  id:Lang.Il.id ->
  clause_idx:int ->
  f:(unit -> ('a, 'error) result) ->
  ('a, 'error) result
