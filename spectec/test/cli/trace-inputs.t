impty CLI: trace inputs against hello.imp.

  $ SPEC=../../specs/impty/base/spec.spectec
  $ HELLO=../../testdata/interp/impty/base/hello.imp

The inputs level adds the input values on enter and the output on exit:

  $ spectec impty eval --spec $SPEC -p $HELLO --color never --trace.level inputs
  [ 0] → Run_prog
  [ 0]     INT _ID x '=' _NUM 5 ';' BOOL _ID y '=' _ID x '<=' _NUM 10
  [ 1]   → Run_prog/
  [ 1]   → Check_prog
  [ 1]       INT _ID x '=' _NUM 5 ';' BOOL _ID y '=' _ID x '<=' _NUM 10
  [ 2]     → Check_prog/
  [ 2]     → Check_command
  [ 2]         []
  [ 2]         INT _ID x '=' _NUM 5 ';' BOOL _ID y '=' _ID x '<=' _NUM 10
  [ 3]       → Check_command/skip
  [ 3]       ← Check_command/skip [fail]
  [ 3]       → Check_command/decl
  [ 3]       ← Check_command/decl [fail]
  [ 3]       → Check_command/assign
  [ 3]       ← Check_command/assign [fail]
  [ 3]       → Check_command/ite
  [ 3]       ← Check_command/ite [fail]
  [ 3]       → Check_command/while
  [ 3]       ← Check_command/while [fail]
  [ 3]       → Check_command/seq
  [ 3]       → Check_command
  [ 3]           []
  [ 3]           INT _ID x '=' _NUM 5
  [ 4]         → Check_command/skip
  [ 4]         ← Check_command/skip [fail]
  [ 4]         → Check_command/decl
  [ 4]         → Check_expr
  [ 4]             []
  [ 4]             _NUM 5
  [ 5]           → Check_expr/num
  [ 5]           ← Check_expr/num [ok]
  [ 4]         ← Check_expr [ok]
  [ 4]             INT
  [ 4]         ← Check_command/decl [ok]
  [ 3]       ← Check_command [ok]
  [ 3]           [ _ID x -> INT ]
  [ 3]       → Check_command
  [ 3]           [ _ID x -> INT ]
  [ 3]           BOOL _ID y '=' _ID x '<=' _NUM 10
  [ 4]         → Check_command/skip
  [ 4]         ← Check_command/skip [fail]
  [ 4]         → Check_command/decl
  [ 4]         → Check_expr
  [ 4]             [ _ID x -> INT ]
  [ 4]             _ID x '<=' _NUM 10
  [ 5]           → Check_expr/num
  [ 5]           ← Check_expr/num [fail]
  [ 5]           → Check_expr/boollit
  [ 5]           ← Check_expr/boollit [fail]
  [ 5]           → Check_expr/id
  [ 5]           ← Check_expr/id [fail]
  [ 5]           → Check_expr/not
  [ 5]           ← Check_expr/not [fail]
  [ 5]           → Check_expr/add
  [ 5]           ← Check_expr/add [fail]
  [ 5]           → Check_expr/leq
  [ 5]           → Check_expr
  [ 5]               [ _ID x -> INT ]
  [ 5]               _ID x
  [ 6]             → Check_expr/num
  [ 6]             ← Check_expr/num [fail]
  [ 6]             → Check_expr/boollit
  [ 6]             ← Check_expr/boollit [fail]
  [ 6]             → Check_expr/id
  [ 6]             → $lookup
  [ 6]                 [ _ID x -> INT ]
  [ 6]                 _ID x
  [ 6]             ← $lookup
  [ 6]                 Some(INT)
  [ 6]             ← Check_expr/id [ok]
  [ 5]           ← Check_expr [ok]
  [ 5]               INT
  [ 5]           → Check_expr
  [ 5]               [ _ID x -> INT ]
  [ 5]               _NUM 10
  [ 6]             → Check_expr/num
  [ 6]             ← Check_expr/num [ok]
  [ 5]           ← Check_expr [ok]
  [ 5]               INT
  [ 5]           ← Check_expr/leq [ok]
  [ 4]         ← Check_expr [ok]
  [ 4]             BOOL
  [ 4]         ← Check_command/decl [ok]
  [ 3]       ← Check_command [ok]
  [ 3]           [ _ID y -> BOOL, _ID x -> INT ]
  [ 3]       ← Check_command/seq [ok]
  [ 2]     ← Check_command [ok]
  [ 2]         [ _ID y -> BOOL, _ID x -> INT ]
  [ 2]     ← Check_prog/ [ok]
  [ 1]   ← Check_prog [ok]
  [ 1]   → Eval_prog
  [ 1]       INT _ID x '=' _NUM 5 ';' BOOL _ID y '=' _ID x '<=' _NUM 10
  [ 2]     → Eval_prog/
  [ 2]     → Eval_command
  [ 2]         []
  [ 2]         INT _ID x '=' _NUM 5 ';' BOOL _ID y '=' _ID x '<=' _NUM 10
  [ 3]       → Eval_command/skip
  [ 3]       ← Eval_command/skip [fail]
  [ 3]       → Eval_command/decl
  [ 3]       ← Eval_command/decl [fail]
  [ 3]       → Eval_command/assign
  [ 3]       ← Eval_command/assign [fail]
  [ 3]       → Eval_command/ite-true
  [ 3]       ← Eval_command/ite-true [fail]
  [ 3]       → Eval_command/ite-false
  [ 3]       ← Eval_command/ite-false [fail]
  [ 3]       → Eval_command/while-false
  [ 3]       ← Eval_command/while-false [fail]
  [ 3]       → Eval_command/while-true
  [ 3]       ← Eval_command/while-true [fail]
  [ 3]       → Eval_command/seq
  [ 3]       → Eval_command
  [ 3]           []
  [ 3]           INT _ID x '=' _NUM 5
  [ 4]         → Eval_command/skip
  [ 4]         ← Eval_command/skip [fail]
  [ 4]         → Eval_command/decl
  [ 4]         → Eval_expr
  [ 4]             []
  [ 4]             _NUM 5
  [ 5]           → Eval_expr/num
  [ 5]           ← Eval_expr/num [ok]
  [ 4]         ← Eval_expr [ok]
  [ 4]             _NUM 5
  [ 4]         ← Eval_command/decl [ok]
  [ 3]       ← Eval_command [ok]
  [ 3]           [ _ID x -> _NUM 5 ]
  [ 3]       → Eval_command
  [ 3]           [ _ID x -> _NUM 5 ]
  [ 3]           BOOL _ID y '=' _ID x '<=' _NUM 10
  [ 4]         → Eval_command/skip
  [ 4]         ← Eval_command/skip [fail]
  [ 4]         → Eval_command/decl
  [ 4]         → Eval_expr
  [ 4]             [ _ID x -> _NUM 5 ]
  [ 4]             _ID x '<=' _NUM 10
  [ 5]           → Eval_expr/num
  [ 5]           ← Eval_expr/num [fail]
  [ 5]           → Eval_expr/boollit
  [ 5]           ← Eval_expr/boollit [fail]
  [ 5]           → Eval_expr/id
  [ 5]           ← Eval_expr/id [fail]
  [ 5]           → Eval_expr/not
  [ 5]           ← Eval_expr/not [fail]
  [ 5]           → Eval_expr/add
  [ 5]           ← Eval_expr/add [fail]
  [ 5]           → Eval_expr/leq
  [ 5]           → Eval_expr
  [ 5]               [ _ID x -> _NUM 5 ]
  [ 5]               _ID x
  [ 6]             → Eval_expr/num
  [ 6]             ← Eval_expr/num [fail]
  [ 6]             → Eval_expr/boollit
  [ 6]             ← Eval_expr/boollit [fail]
  [ 6]             → Eval_expr/id
  [ 6]             → $lookup
  [ 6]                 [ _ID x -> _NUM 5 ]
  [ 6]                 _ID x
  [ 6]             ← $lookup
  [ 6]                 Some(_NUM 5)
  [ 6]             ← Eval_expr/id [ok]
  [ 5]           ← Eval_expr [ok]
  [ 5]               _NUM 5
  [ 5]           → Eval_expr
  [ 5]               [ _ID x -> _NUM 5 ]
  [ 5]               _NUM 10
  [ 6]             → Eval_expr/num
  [ 6]             ← Eval_expr/num [ok]
  [ 5]           ← Eval_expr [ok]
  [ 5]               _NUM 10
  [ 5]           ← Eval_expr/leq [ok]
  [ 4]         ← Eval_expr [ok]
  [ 4]             _BOOL true
  [ 4]         ← Eval_command/decl [ok]
  [ 3]       ← Eval_command [ok]
  [ 3]           [ _ID y -> _BOOL true, _ID x -> _NUM 5 ]
  [ 3]       ← Eval_command/seq [ok]
  [ 2]     ← Eval_command [ok]
  [ 2]         [ _ID y -> _BOOL true, _ID x -> _NUM 5 ]
  [ 2]     ← Eval_prog/ [ok]
  [ 1]   ← Eval_prog [ok]
  [ 1]       [ _ID y -> _BOOL true, _ID x -> _NUM 5 ]
  [ 1]   ← Run_prog/ [ok]
  [ 0] ← Run_prog [ok]
  [ 0]     [ _ID y -> _BOOL true, _ID x -> _NUM 5 ]
  [
    _ID y -> _BOOL true,
    _ID x -> _NUM 5
  ]

The PL trace includes the function arguments, as the AL trace does.

  $ spectec impty eval --spec $SPEC -p $HELLO --color never --pl --trace.level inputs | grep -A4 '→ \$lookup'
  [ 6]             → $lookup
  [ 6]                 [ _ID x -> INT ]
  [ 6]                 _ID x
  [ 6]             ← $lookup
  [ 6]                 Some(INT)
  --
  [ 6]             → $lookup
  [ 6]                 [ _ID x -> _NUM 5 ]
  [ 6]                 _ID x
  [ 6]             ← $lookup
  [ 6]                 Some(_NUM 5)
