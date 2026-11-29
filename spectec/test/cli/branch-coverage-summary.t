impty CLI: branch-coverage summary against hello.imp.

  $ SPEC=../../specs/impty/base/spec.spectec
  $ HELLO=../../testdata/interp/impty/base/hello.imp

Summary branch coverage lists the uncovered rules and clauses. This run uses AL mode.

  $ spectec impty eval --spec $SPEC -p $HELLO --color never --branch-coverage.level summary
  
  === Branch Coverage ===
  
  Rules: 13/31 (41.94%)
  
  Uncovered rules:
    Check_command/skip
    Check_command/assign
    Check_command/ite
    Check_command/while
    Check_expr/boollit
    Check_expr/not
    Check_expr/add
    Check_expr/and
    Eval_command/skip
    Eval_command/assign
    Eval_command/ite-true
    Eval_command/ite-false
    Eval_command/while-false
    Eval_command/while-true
    Eval_expr/boollit
    Eval_expr/not
    Eval_expr/add
    Eval_expr/and
  
  Clauses: 1/3 (33.33%)
  
  Uncovered clauses:
    $lookup/0
    $lookup/2
  [
    _ID y -> _BOOL true,
    _ID x -> _NUM 5
  ]

An SL batch reports branch coverage against the SL relations.

  $ spectec impty batch --spec $SPEC --batch-dir ../../testdata/interp/impty/base --color never --sl --branch-coverage.level summary
  
  === Branch Coverage ===
  
  Rules: 7/7 (100.00%)
  
  Clauses: 1/1 (100.00%)
  typechecker: 14/14 passed, 0 failed
  evaluator: 14/14 passed, 0 failed
