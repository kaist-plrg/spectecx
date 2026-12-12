P4 CLI: instruction-coverage full in SL mode against header declarations.

The P4 spec supplies iterated SL instructions for these coverage tests.

  $ cat > two.p4 <<EOF
  > header h_t { bit<8> a; bit<8> b; }
  > EOF
  $ cat > none.p4 <<EOF
  > header h_t { }
  > EOF
  $ spectec p4 typecheck --spec-dir ../../specs/p4 -p two.p4 --color never --sl --instruction-coverage.level full > two.txt 2>/dev/null
  $ spectec p4 typecheck --spec-dir ../../specs/p4 -p none.p4 --color never --sl --instruction-coverage.level full > none.txt 2>/dev/null

The two fields of the header give two repetitions. Coverage counts an attempt and its result for each repetition.

  $ sed -n '/^relation Decl_ok:/,/^relation/p' two.txt | grep -A7 'Case (% <: headerTypeDeclaration):'
  [1]
  $ sed -n '/^relation Type_wf:/,/^relation/p' two.txt | grep -A5 'Case (% <: headerTypeIR):'
  [1]

An empty header gives zero repetitions. Coverage leaves the iterated instruction uncovered even though execution proceeds to the following instructions.

  $ sed -n '/^relation Decl_ok:/,/^relation/p' none.txt | grep -A7 'Case (% <: headerTypeDeclaration):'
  [1]
  $ sed -n '/^relation Type_wf:/,/^relation/p' none.txt | grep -A5 'Case (% <: headerTypeIR):'
  [1]
