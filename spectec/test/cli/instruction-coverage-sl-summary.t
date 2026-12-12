impty CLI: instruction-coverage summary in SL mode against hello.imp.

  $ SPEC=../../specs/impty/base/spec.spectec
  $ HELLO=../../testdata/interp/impty/base/hello.imp

In SL mode the handler counts instruction attempts, successes and failures,
and matches and failures of individual case guards. The summary lists every
instruction and case that never succeeded, including nested entries.

  $ spectec impty eval --spec $SPEC -p $HELLO --color never --sl --instruction-coverage.level summary
  
  === SL Instruction Coverage ===
  
  SL Instructions: 63/145 attempted (43.45%), 63/145 succeeded (43.45%)
  36 rel instructions
  32 if and case instructions: succeeded 16/32 (50.00%), failed 0/32 (0.00%), neither 16/32 (50.00%), total 16/64 (25.00%)
  
  Never succeeded:
    lookup:
      % matches []
    lookup:
      return ?()
    lookup:
      if pair<K, V>* matches _ :: _
    lookup:
      let (K_h -> V_h) :: (K_t -> V_t)*{<- K_t*, V_t*} = pair<K, V>*
    lookup:
      return $lookup<K, V>((K_t -> V_t)*{<- K_t*, V_t*}, K_query)
    Check_expr:
      % matches _BOOL _
    Check_expr:
      let _BOOL b = literal
    Check_expr:
      output BOOL
    Check_expr:
      % matches '!' _
    Check_expr:
      let '!' e = expr
    Check_expr:
      rel Check_expr: tenv |- e : type
    Check_expr:
      if type matches BOOL
    Check_expr:
      output BOOL
    Check_expr:
      % matches _ '+' _
    Check_expr:
      let e_l '+' e_r = expr
    Check_expr:
      rel Check_expr: tenv |- e_l : type
    Check_expr:
      if type matches INT
    Check_expr:
      rel Check_expr: tenv |- e_r : type'
    Check_expr:
      if type' matches INT
    Check_expr:
      output INT
    Check_expr:
      % matches _ '&&' _
    Check_expr:
      let e_l '&&' e_r = expr
    Check_expr:
      rel Check_expr: tenv |- e_l : type
    Check_expr:
      if type matches BOOL
    Check_expr:
      rel Check_expr: tenv |- e_r : type'
    Check_expr:
      if type' matches BOOL
    Check_expr:
      output BOOL
    Check_command:
      % matches SKIP
    Check_command:
      output tenv
    Check_command:
      % matches _ '=' _
    Check_command:
      let x '=' e = command
    Check_command:
      rel Check_expr: tenv |- e : t
    Check_command:
      if ($lookup<id, type>(tenv, x) = ?(t))
    Check_command:
      output tenv
    Check_command:
      % matches IF _ THEN _ ELSE _ END
    Check_command:
      let IF e THEN c_1 ELSE c_2 END = command
    Check_command:
      rel Check_expr: tenv |- e : type
    Check_command:
      if type matches BOOL
    Check_command:
      rel Check_command: tenv |- c_1 -| tenv_1
    Check_command:
      rel Check_command: tenv |- c_2 -| tenv_2
    Check_command:
      output tenv
    Check_command:
      % matches WHILE _ DO _ END
    Check_command:
      let WHILE e DO c END = command
    Check_command:
      rel Check_expr: tenv |- e : type
    Check_command:
      if type matches BOOL
    Check_command:
      rel Check_command: tenv |- c -| tenv_1
    Check_command:
      output tenv
    Eval_expr:
      % matches _BOOL _
    Eval_expr:
      let _BOOL b = literal
    Eval_expr:
      output _BOOL b
    Eval_expr:
      % matches '!' _
    Eval_expr:
      let '!' e = expr
    Eval_expr:
      rel Eval_expr: env |- e ==> literal
    Eval_expr:
      if literal matches _BOOL _
    Eval_expr:
      let _BOOL b_e = literal
    Eval_expr:
      let b = ~b_e
    Eval_expr:
      output _BOOL b
    Eval_expr:
      % matches _ '+' _
    Eval_expr:
      let e_l '+' e_r = expr
    Eval_expr:
      rel Eval_expr: env |- e_l ==> literal
    Eval_expr:
      if literal matches _NUM _
    Eval_expr:
      let _NUM i_l = literal
    Eval_expr:
      rel Eval_expr: env |- e_r ==> literal'
    Eval_expr:
      if literal' matches _NUM _
    Eval_expr:
      let _NUM i_r = literal'
    Eval_expr:
      let i = (i_l + i_r)
    Eval_expr:
      output _NUM i
    Eval_expr:
      % matches _ '&&' _
    Eval_expr:
      let e_l '&&' e_r = expr
    Eval_expr:
      rel Eval_expr: env |- e_l ==> literal
    Eval_expr:
      if literal matches _BOOL _
    Eval_expr:
      let _BOOL b_l = literal
    Eval_expr:
      rel Eval_expr: env |- e_r ==> literal'
    Eval_expr:
      if literal' matches _BOOL _
    Eval_expr:
      let _BOOL b_r = literal'
    Eval_expr:
      let b = (b_l /\ b_r)
    Eval_expr:
      output _BOOL b
    Eval_command:
      % matches SKIP
    Eval_command:
      output env
    Eval_command:
      % matches _ '=' _
    Eval_command:
      let x '=' e = command
    Eval_command:
      rel Eval_expr: env |- e ==> v
    Eval_command:
      output (x -> v) :: env
    Eval_command:
      % matches IF _ THEN _ ELSE _ END
    Eval_command:
      let IF e THEN c_1 ELSE c_2 END = command
    Eval_command:
      rel Eval_expr: env |- e ==> literal
    Eval_command:
      case literal
    Eval_command:
      % = (_BOOL true)
    Eval_command:
      rel Eval_command: env |- c_1 -| env_1
    Eval_command:
      output env_1
    Eval_command:
      % = (_BOOL false)
    Eval_command:
      rel Eval_command: env |- c_2 -| env_2
    Eval_command:
      output env_2
    Eval_command:
      % matches WHILE _ DO _ END
    Eval_command:
      let WHILE e DO c END = command
    Eval_command:
      rel Eval_expr: env |- e ==> literal
    Eval_command:
      case literal
    Eval_command:
      % = (_BOOL false)
    Eval_command:
      output env
    Eval_command:
      % = (_BOOL true)
    Eval_command:
      rel Eval_command: env |- c -| env_1
    Eval_command:
      rel Eval_command: env_1 |- (WHILE e DO c END) -| env_2
    Eval_command:
      output env_2
  [
    _ID y -> _BOOL true,
    _ID x -> _NUM 5
  ]

An SL batch reports instruction coverage across its inputs.

  $ spectec impty batch --spec $SPEC --batch-dir ../../testdata/interp/impty/base --color never --sl --instruction-coverage.level summary
  
  === SL Instruction Coverage ===
  
  SL Instructions: 145/145 attempted (100.00%), 145/145 succeeded (100.00%)
  36 rel instructions
  32 if and case instructions: succeeded 32/32 (100.00%), failed 7/32 (21.88%), neither 0/32 (0.00%), total 39/64 (60.94%)
  typechecker: 14/14 passed, 0 failed
  evaluator: 14/14 passed, 0 failed

SL typechecking over a directory reports instruction coverage across its inputs.

  $ spectec impty typecheck --spec $SPEC -p $HELLO --batch-dir ../../testdata/interp/impty/base --color never --sl --instruction-coverage.level summary | grep -A2 'SL Instruction Coverage'
  === SL Instruction Coverage ===
  
  SL Instructions: 69/145 attempted (47.59%), 69/145 succeeded (47.59%)
