impty CLI: tree conclusion against hello.imp.

  $ SPEC=../../specs/impty/base/spec.spectec
  $ HELLO=../../testdata/interp/impty/base/hello.imp

The conclusion level renders each relation's conclusion as an inference figure:

  $ spectec impty eval --spec $SPEC -p $HELLO --color never --tree.level conclusion
  Run_prog:
  |- INT _ID x '=' _NUM 5 ';' BOOL _ID y '=' _ID x '<=' _NUM 10 -| [ _ID y -> _BOOL true, _ID x -> _NUM 5 ]
  ─────────────────────────────────────────────────────────────────────────────────────────────────────────
  -- Check_prog:
     |- INT _ID x '=' _NUM 5 ';' BOOL _ID y '=' _ID x '<=' _NUM 10
     ─────────────────────────────────────────────────────────────
     -- Check_command/seq:
        [] |- INT _ID x '=' _NUM 5 ';' BOOL _ID y '=' _ID x '<=' _NUM 10 -| [ _ID y -> BOOL, _ID x -> INT ]
        ───────────────────────────────────────────────────────────────────────────────────────────────────
        -- Check_command/decl:
           [] |- INT _ID x '=' _NUM 5 -| [ _ID x -> INT ]
           ──────────────────────────────────────────────
           -- Check_expr/num:
              [] |- _NUM 5 : INT
              ──────────────────
        -- Check_command/decl:
           [ _ID x -> INT ] |- BOOL _ID y '=' _ID x '<=' _NUM 10 -| [ _ID y -> BOOL, _ID x -> INT ]
           ────────────────────────────────────────────────────────────────────────────────────────
           -- Check_expr/leq:
              [ _ID x -> INT ] |- _ID x '<=' _NUM 10 : BOOL
              ─────────────────────────────────────────────
              -- Check_expr/id:
                 [ _ID x -> INT ] |- _ID x : INT
                 ───────────────────────────────
              -- Check_expr/num:
                 [ _ID x -> INT ] |- _NUM 10 : INT
                 ─────────────────────────────────
  -- Eval_prog:
     |- INT _ID x '=' _NUM 5 ';' BOOL _ID y '=' _ID x '<=' _NUM 10 -| [ _ID y -> _BOOL true, _ID x -> _NUM 5 ]
     ─────────────────────────────────────────────────────────────────────────────────────────────────────────
     -- Eval_command/seq:
        [] |- INT _ID x '=' _NUM 5 ';' BOOL _ID y '=' _ID x '<=' _NUM 10 -| [ _ID y -> _BOOL true, _ID x -> _NUM 5 ]
        ────────────────────────────────────────────────────────────────────────────────────────────────────────────
        -- Eval_command/decl:
           [] |- INT _ID x '=' _NUM 5 -| [ _ID x -> _NUM 5 ]
           ─────────────────────────────────────────────────
           -- Eval_expr/num:
              [] |- _NUM 5 ==> _NUM 5
              ───────────────────────
        -- Eval_command/decl:
           [ _ID x -> _NUM 5 ] |- BOOL _ID y '=' _ID x '<=' _NUM 10 -| [ _ID y -> _BOOL true, _ID x -> _NUM 5 ]
           ────────────────────────────────────────────────────────────────────────────────────────────────────
           -- Eval_expr/leq:
              [ _ID x -> _NUM 5 ] |- _ID x '<=' _NUM 10 ==> _BOOL true
              ────────────────────────────────────────────────────────
              -- Eval_expr/id:
                 [ _ID x -> _NUM 5 ] |- _ID x ==> _NUM 5
                 ───────────────────────────────────────
              -- Eval_expr/num:
                 [ _ID x -> _NUM 5 ] |- _NUM 10 ==> _NUM 10
                 ──────────────────────────────────────────
  [
    _ID y -> _BOOL true,
    _ID x -> _NUM 5
  ]

On failure the conclusion level renders the partial derivation with values,
crossing the rule that could not be completed and leaving its output slot blank.
With the tree shown, the diagnostic keeps only its headline:

  $ ERR=../../testdata/interp/impty/base/_errors_not_int.imp
  $ spectec impty eval --spec $SPEC -p $ERR --color never --tree.level conclusion
  Run_prog:
  |- BOOL _ID b '=' '!' _NUM 5 -| ?
  ─────────────────────────────────
  ✗  Check_prog:
     |- BOOL _ID b '=' '!' _NUM 5
     ────────────────────────────
     ✗  Check_command/decl:
        [] |- BOOL _ID b '=' '!' _NUM 5 -| ?
        ────────────────────────────────────
        ✗  Check_expr/not:
           [] |- '!' _NUM 5 : ?
           ────────────────────
           -- Check_expr/num:
              [] |- _NUM 5 : INT
              ──────────────────
  error: invocation of relation Run_prog failed
    --> ../../specs/impty/base/spec.spectec:256:6
      |
  256 |   -- Check_prog: |- command
      |      ^^^^^^^^^^
      |
      | source: al-interp
  [1]
