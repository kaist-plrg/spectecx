fact: The query commands look up names and definitions in a spec.
fact: Answers show paths relative to the working directory, so the specs are copied there first.

  $ cp -RL ../../specs/impty/base imp
  $ cp -RL ../../specs/p4 p4
  $ mkdir step && touch step/step.spec
  $ cat > step/1-syntax.spectec <<'EOF'
  > syntax exp
  > syntax val = NUM nat | BOOL bool
  > 
  > relation Step: exp ~> exp
  >   hint(input %0)
  > 
  > dec $size(exp) : nat
  > EOF
  $ cat > step/2-arith.spectec <<'EOF'
  > syntax exp = NUM nat | ADD exp exp | IF exp exp exp
  > 
  > rule Step/add-left:
  >   ADD e_1 e_2 ~> ADD e_1' e_2
  >   -- Step: e_1 ~> e_1'
  > 
  > def $size(NUM n) = 1
  > def $size(ADD e_1 e_2) = $size(e_1)
  > EOF
  $ cat > step/3-cond.spectec <<'EOF'
  > var e : exp
  > var n : nat
  > 
  > rule Step/cond:
  >   IF e_1 e_2 e_3 ~> IF e_1' e_2 e_3
  >   -- Step: e_1 ~> e_1'
  > 
  > def $size(IF e_1 e_2 e_3) = $size(e_2)
  > EOF

fact: Without --spec, a command that takes names fails when no spec lies at or above the working directory, and lists the specs below it.
fact: The list leaves out hidden directories, directories named _build and symbolic links.
fact: A directory comes before the directories nested in it.

  $ mkdir .hidden _build && touch .hidden/hidden.spec _build/build.spec
  $ mkdir step/inner && touch step/inner/inner.spec
  $ ln -s step step-link
  $ spectec query refs '$bound' --color never
  error: cannot tell which spec to search
  
    source: query
  
    note: pass `--spec` with one of these specs:
          `imp`
          `p4`
          `step`
          `step/inner`
  [1]

fact: With no spec below the working directory either, the note says that the directory holds no spec.

  $ mkdir nothing
  $ (cd nothing && spectec query refs x --color never)
  error: cannot tell which spec to search
  
    source: query
  
    note: this directory holds no spec. Pass `--spec` with the path of a spec.
  [1]

fact: Without --spec, the command searches the nearest directory at or above the working directory that holds a *.spec marker.
fact: Clause heads define a function and do not count as references to it.

  $ (cd imp && spectec query refs '$lookup')
  spec.spectec:13 def $lookup
  spec.spectec:76 rule Check_expr/id
  spec.spectec:115 rule Check_command/assign
  spec.spectec:169 rule Eval_expr/id
  4 references in 4 definitions across 1 file

fact: refs prints one line for each source line that holds references, with the definition that holds them, then a summary.

  $ spectec query refs '$add_constructorDef_t' --spec p4
  p4/5-typing/5.02.1-typing-context.spectec:356 def $add_constructorDefs_t
  p4/5-typing/5.11-typing-declaration.spectec:694 rule Decl_ok/parserDeclaration
  p4/5-typing/5.11-typing-declaration.spectec:747 rule Decl_ok/controlDeclaration
  3 references in 3 definitions across 2 files

fact: The clauses of one function count as one definition, even across files.

  $ spectec query refs '$size' --spec step
  step/2-arith.spectec:8 def $size
  step/3-cond.spectec:8 def $size
  2 references in 1 definition across 2 files

fact: With color, locations are blue, the summary is dim, and the name a definition introduces is yellow.

  $ spectec query refs '$size' --spec step --color always | cat -v
  ^[[34mstep/2-arith.spectec:8^[[0m def ^[[33m$size^[[0m
  ^[[34mstep/3-cond.spectec:8^[[0m def ^[[33m$size^[[0m
  ^[[2m2 references in 1 definition across 2 files^[[0m

fact: A repeated --spec loads its paths in the order given, and each file once.

  $ spectec query refs '$size' --spec step/3-cond.spectec --spec step
  step/3-cond.spectec:8 def $size
  step/2-arith.spectec:8 def $size
  2 references in 1 definition across 2 files

fact: A relation's references are the premises that apply it, not its own rule headers.

  $ spectec query refs Check_command --spec imp
  imp/spec.spectec:120 rule Check_command/ite
  imp/spec.spectec:121 rule Check_command/ite
  imp/spec.spectec:126 rule Check_command/while
  imp/spec.spectec:130 rule Check_command/seq
  imp/spec.spectec:131 rule Check_command/seq
  imp/spec.spectec:142 rule Check_prog
  6 references in 4 definitions across 1 file

fact: A query for a metavariable also finds its suffixed forms, such as c_1 and c_2.

  $ spectec query refs c --spec imp | tail -3
  imp/spec.spectec:234 rule Eval_command/seq
  imp/spec.spectec:235 rule Eval_command/seq
  24 references in 8 definitions across 1 file

fact: Inside a definition, the name of a type parameter refers to the parameter, not to a definition with the same name, and so does a variable named after it.
fact: Names inside hints are not references.

  $ mkdir generic && cat > generic/a.spectec <<'EOF'
  > syntax T = nat
  > dec $id<T>(T) : T
  > def $id<T>(x) = x
  > relation Sub: T SUB T
  > rule Sub/refl: t SUB t
  > syntax U hint(show T) = nat
  > dec $app(def $g(nat) : nat, nat) : nat
  > def $app(def $g, n) = $g(n)
  > dec $use(nat) : nat
  > def $use(n) = $app(def $id, n)
  > dec $pick<T>(T) : T
  > def $pick<T>(T_1) = T_1
  > EOF
  $ spectec query refs T --spec generic
  generic/a.spectec:4 relation Sub
  2 references in 1 definition across 1 file

fact: A function passed as an argument counts as a reference to it.

  $ spectec query refs '$id' --spec generic
  generic/a.spectec:10 def $use
  1 reference in 1 definition across 1 file

fact: A directory names the spec around it, and a file names only itself, through the target of a symbolic link.

  $ mkdir -p via-link/real via-link/view
  $ printf 'syntax real = nat\nsyntax pair = real\n' > via-link/real/a.spectec
  $ echo 'syntax view = real' > via-link/view/b.spectec
  $ ln -s ../real/a.spectec via-link/view/a.spectec
  $ spectec query refs real --spec via-link/view
  via-link/real/a.spectec:2 syntax pair
  via-link/view/b.spectec:1 syntax view
  2 references in 2 definitions across 2 files
  $ spectec query refs real --spec via-link/view/a.spectec
  via-link/real/a.spectec:2 syntax pair
  1 reference in 1 definition across 1 file
  $ spectec query refs real --spec via-link/view/b.spectec
  error: no definition named `real`
  
    source: query
  
    note: to list the definitions of the spec, run
          `spectecx query outline via-link/view/b.spectec`.
  [1]

fact: The query answers even for a spec with elaboration errors.

  $ mkdir untyped && cat > untyped/a.spectec <<'EOF'
  > syntax point hint(show X) = { X nat, Y nat }
  > dec $f(nat) : undefinedtype
  > def $f(n) = n
  > dec $x(point) : nat
  > def $x(p) = p.X
  > EOF
  $ spectec query refs point --spec untyped
  untyped/a.spectec:4 dec $x
  1 reference in 1 definition across 1 file

fact: A declared name without references gets one line that says where it is declared, and the command succeeds.

  $ spectec query refs '$codom_map' --spec p4
  0 references to $codom_map, declared at p4/0-aux/0.0-stdlib.spectec:263

fact: A name that no definition has gets suggestions, and the command fails.

  $ spectec query refs '$find_var' --spec p4 --color never
  error: no definition named `$find_var`
  
    source: query
  
    note: similar names: `$find_var_e`, `$find_var_i`, `$find_var_t`, `$find_map`
  [1]
  $ spectec query refs lookup --spec imp --color never
  error: no definition named `lookup`
  
    source: query
  
    note: similar names: `$lookup`
  [1]
  $ spectec query refs TC_0 --spec p4 --color never
  error: no definition named `TC_0`
  
    source: query
  
    note: similar names: `TC`
  [1]
  $ spectec query refs nothere --spec imp --color never
  error: no definition named `nothere`
  
    source: query
  
    note: to list the definitions of the spec, run `spectecx query outline imp`.
  [1]

fact: A name of one or two characters gets no suggestions by spelling, because nearly every short name is that close to it.

  $ spectec query refs K --spec p4 --color never
  error: no definition named `K`
  
    source: query
  
    note: to list the definitions of the spec, run `spectecx query outline p4`.
  [1]

fact: An atom is not a definition, so the query names the syntax types or relations that declare it.

  $ spectec query refs INT --spec p4 --color never
  error: `INT` is an atom, not a definition
  
    source: query
  
    note: the syntax types `baseType`, `annotationToken`, `intTypeIR` and
          `fixedIntTypeIR` declare `INT`. Show one of them, or look up one
          occurrence by its location in the editor.
  [1]
  $ spectec query refs SUB --spec generic --color never
  error: `SUB` is an atom, not a definition
  
    source: query
  
    note: the relation `Sub` declares `SUB`. Show it, or look up one occurrence by
          its location in the editor.
  [1]
  $ spectec query refs X --spec untyped --color never
  error: `X` is an atom, not a definition
  
    source: query
  
    note: the syntax type `point` declares `X`. Show it, or look up one occurrence
          by its location in the editor.
  [1]

fact: An empty name, which the shell leaves for an unquoted name that starts with $, gets an error that says to quote it.

  $ spectec query refs --spec p4 --color never
  error: no name given
  
    source: query
  
    note: the shell replaces an unquoted name that starts with `$` by nothing. Put
          the name in single quotes, as in `'$lookup'`.
  [1]

fact: A name that the shell expands to an empty string, as it does for a double-quoted $bound, gets the same error.

  $ spectec query refs '' --spec p4 --color never
  error: no name given
  
    source: query
  
    note: the shell replaces an unquoted name that starts with `$` by nothing. Put
          the name in single quotes, as in `'$lookup'`.
  [1]

fact: A path where a name belongs gets an error that points to --spec.

  $ spectec query refs p4 --color never
  error: `p4` is a directory, not a name
  
    source: query
  
    note: to search the spec there, pass `--spec p4`.
  [1]
  $ spectec query refs imp/spec.spectec --color never
  error: `imp/spec.spectec` is a file, not a name
  
    source: query
  
    note: to search that file, pass `--spec imp/spec.spectec`.
  [1]
  $ spectec query refs p4 '$bound' 2>&1 | head -3
  Error parsing command line:
  
    too many anonymous arguments

fact: A spec file that cannot be read gets one error that names the file.

  $ chmod 000 step/1-syntax.spectec
  $ spectec query refs exp --spec step/1-syntax.spectec --color never
  error: cannot read 1-syntax.spectec: Permission denied
    --> step/1-syntax.spectec
    |
    | source: io
  [1]
  $ chmod 644 step/1-syntax.spectec

fact: A spec path that does not exist gets one error.

  $ spectec query refs '$bound' --spec spec/nope --color never
  error: `spec/nope` does not exist
  
    source: io
  [1]

fact: When the parser rejects the spec, the query reports the diagnostics and fails.

  $ mkdir broken && echo 'syntax t =' > broken/a.spectec
  $ spectec query refs t --spec broken --color never
  error[parse/syntax-empty-body]: empty type
    --> broken/a.spectec:1:11
    |
  1 | syntax t =
    |           ^
  [1]

fact: The query also fails when it cannot list a directory of the spec.

  $ mkdir -p locked/inner/sub && touch locked/locked.spec locked/a.spectec
  $ chmod 000 locked/inner/sub
  $ spectec query refs x --spec locked --color never
  error: cannot list locked/inner/sub: Permission denied
    --> locked
    |
    | source: io
  [1]

fact: The search for specs below the working directory skips a directory it cannot read.

  $ spectec query refs x --color never 2>&1 | grep locked
          `locked`

fact: Run from inside the spec, the message names the directory relative to the working directory.

  $ (cd locked/inner && spectec query refs x --color never)
  error: cannot list sub: Permission denied
    --> ..
    |
    | source: io
  [1]
  $ chmod 755 locked/inner/sub

fact: show prints a rule by its name.

  $ spectec query show Expr_ok/this --spec p4
  p4/5-typing/5.06.1-typing-expression.spectec:51-55
  rule Expr_ok/this:
    p TC |- THIS : prefixedNameIR '#' expressionNoteIR
    -- if prefixedNameIR = _BARE "this"
    -- if _ typeIR ctk _ = $find_var_t(prefixedNameIR, p, TC)
    -- if expressionNoteIR = `( typeIR ctk `)

fact: show prints a relation's declaration, then the number of its rules and one line for each rule.

  $ spectec query show Expr_ok --spec p4 | head -10
  p4/5-typing/5.04-typing-relation.spectec:92-96
  relation Expr_ok:
    cursor typingContext |- expression : typedExpressionIR
    hint(input %0 %1 %2)
    hint(prose_in "typing" %2#", under context" %1 "at" %0)
    hint(prose_out %3)
  
  58 rules of Expr_ok
  p4/5-typing/5.06.1-typing-expression.spectec
    14-16 rule Expr_ok/booleanLiteral

fact: show prints its names in the order given.

  $ spectec query show Expr_ok Expr_ok/this --spec p4 | grep -v '^  [0-9]'
  p4/5-typing/5.04-typing-relation.spectec:92-96
  relation Expr_ok:
    cursor typingContext |- expression : typedExpressionIR
    hint(input %0 %1 %2)
    hint(prose_in "typing" %2#", under context" %1 "at" %0)
    hint(prose_out %3)
  
  58 rules of Expr_ok
  p4/5-typing/5.06.1-typing-expression.spectec
  
  p4/5-typing/5.06.1-typing-expression.spectec:51-55
  rule Expr_ok/this:
    p TC |- THIS : prefixedNameIR '#' expressionNoteIR
    -- if prefixedNameIR = _BARE "this"
    -- if _ typeIR ctk _ = $find_var_t(prefixedNameIR, p, TC)
    -- if expressionNoteIR = `( typeIR ctk `)

fact: A relation whose rules lie in several files lists them under each file.

  $ spectec query show Step --spec step
  step/1-syntax.spectec:4-5
  relation Step: exp ~> exp
    hint(input %0)
  
  2 rules of Step
  step/2-arith.spectec
    3-5 rule Step/add-left
  step/3-cond.spectec
    4-6 rule Step/cond

fact: A rule without a name takes its relation's name, so show prints the relation and the rule together.

  $ spectec query show Check_prog --spec imp
  imp/spec.spectec:135-138
  relation Check_prog:
    |- prog
    hint(input %0)
    hint(prose_true "program" %0 "is well-typed")
  
  1 rule of Check_prog
  imp/spec.spectec
    140-142 rule Check_prog
  
  imp/spec.spectec:140-142
  rule Check_prog:
    |- command
    -- Check_command: eps |- command -| tenv

fact: A function prints one block for each run of its declaration and clauses.

  $ spectec query show '$size' --spec step
  step/1-syntax.spectec:7
  dec $size(exp) : nat
  
  step/2-arith.spectec:7-8
  def $size(NUM n) = 1
  def $size(ADD e_1 e_2) = $size(e_1)
  
  step/3-cond.spectec:8
  def $size(IF e_1 e_2 e_3) = $size(e_2)
  $ spectec query show '$lookup' --spec imp
  imp/spec.spectec:7-8
  dec $lookup<K, V>(map<K, V>, K) : V?
    hint(prose_in "lookup of" %1 "in" %0)
  
  imp/spec.spectec:9-14
  def $lookup<K, V>(eps, K_query) = eps
  def $lookup<K, V>((K_h -> V_h)::(K_t -> V_t)*, K_query) = V_h
    -- if K_h = K_query
  def $lookup<K, V>((K_h -> V_h):: (K_t -> V_t)*, K_query)
    = $lookup<K, V>((K_t -> V_t)*, K_query)
    -- otherwise

fact: A syntax declaration that names several types counts as a definition of each of them.

  $ spectec query show initializerOpt --spec p4
  p4/1-p4-surface/1-syntax.spectec:209
  syntax annotationList, initializerOpt
  
  p4/1-p4-surface/1-syntax.spectec:926-928
  syntax initializerOpt =
    | _EMPTY
    | initializer

fact: show without a name, or with an empty name, gets the error for a missing name.

  $ spectec query show --spec imp --color never
  error: no name given
  
    source: query
  
    note: the shell replaces an unquoted name that starts with `$` by nothing. Put
          the name in single quotes, as in `'$lookup'`.
  [1]
  $ spectec query show tenv '' --spec imp --color never
  error: no name given
  
    source: query
  
    note: the shell replaces an unquoted name that starts with `$` by nothing. Put
          the name in single quotes, as in `'$lookup'`.
  [1]

fact: show prints the definitions it finds before it reports the names it does not find.

  $ spectec query show tenv nothere --spec imp --color never
  imp/spec.spectec:59
  syntax tenv = map<id, type>
  error: no definition named `nothere`
  
    source: query
  
    note: to list the definitions of the spec, run `spectecx query outline imp`.
  [1]

fact: outline lists the definitions in a file, one per line with its line range, and the clauses of one function share a line.

  $ spectec query outline p4/5-typing/5.00.1-flow.spectec
  p4/5-typing/5.00.1-flow.spectec
    5 syntax flow
    7 var f
    9-10 dec $join_flow
    11-13 def $join_flow (2 clauses)

fact: A run that holds only some of a function's clauses says how many of them it holds.

  $ spectec query outline step
  step/1-syntax.spectec
    1 syntax exp
    2 syntax val
    4-5 relation Step
    7 dec $size
  step/2-arith.spectec
    1 syntax exp
    3-5 rule Step/add-left
    7-8 def $size (2 of 3 clauses)
  step/3-cond.spectec
    1 var e
    2 var n
    4-6 rule Step/cond
    8 def $size (1 of 3 clauses)

fact: With color, file lines are blue, line ranges and clause counts are dim, and the name a definition introduces is yellow.

  $ spectec query outline step --color always | cat -v
  ^[[34mstep/1-syntax.spectec^[[0m
    ^[[2m1^[[0m syntax ^[[33mexp^[[0m
    ^[[2m2^[[0m syntax ^[[33mval^[[0m
    ^[[2m4-5^[[0m relation ^[[33mStep^[[0m
    ^[[2m7^[[0m dec ^[[33m$size^[[0m
  ^[[34mstep/2-arith.spectec^[[0m
    ^[[2m1^[[0m syntax ^[[33mexp^[[0m
    ^[[2m3-5^[[0m rule ^[[33mStep/add-left^[[0m
    ^[[2m7-8^[[0m def ^[[33m$size^[[0m^[[2m (2 of 3 clauses)^[[0m
  ^[[34mstep/3-cond.spectec^[[0m
    ^[[2m1^[[0m var ^[[33me^[[0m
    ^[[2m2^[[0m var ^[[33mn^[[0m
    ^[[2m4-6^[[0m rule ^[[33mStep/cond^[[0m
    ^[[2m8^[[0m def ^[[33m$size^[[0m^[[2m (1 of 3 clauses)^[[0m

fact: With --spec, outline lists the definitions of PATH in that spec.

  $ spectec query outline step/2-arith.spectec --spec step
  step/2-arith.spectec
    1 syntax exp
    3-5 rule Step/add-left
    7-8 def $size (2 of 3 clauses)

fact: Without --spec, outline searches the spec around the file that a linked PATH points to.

  $ mkdir m u && touch m/m.spec
  $ printf 'dec $f(nat) : nat\ndef $f(0) = 0\n' > m/a.spectec
  $ echo 'def $f(1) = 1' > m/b.spectec
  $ ln -s ../m/b.spectec u/b.spectec
  $ spectec query outline u/b.spectec
  m/b.spectec
    1 def $f (1 of 2 clauses)

fact: outline names a builtin declaration by both of its keywords.

  $ spectec query outline p4/2-static-runtime/2.0-domain.spectec | grep builtin
    49-50 builtin dec $fresh_typeId

fact: A file outside the working directory is shown by a relative path that starts with ..

  $ (cd imp && spectec query outline ../p4/5-typing/5.00.1-flow.spectec | head -1)
  ../p4/5-typing/5.00.1-flow.spectec

fact: For a directory, outline lists the files under it in spec order.

  $ spectec query outline p4/0-aux | grep -v '^ '
  p4/0-aux/0.0-stdlib.spectec
  p4/0-aux/0.2-example.spectec

fact: For a directory without a marker, outline lists only the files directly inside it, because the spec holds only those.

  $ mkdir -p nested/inner
  $ echo 'syntax top = nat' > nested/a.spectec
  $ echo 'syntax deep = nat' > nested/inner/b.spectec
  $ spectec query outline nested
  nested/a.spectec
    1 syntax top

fact: With a marker, the spec also holds the files in nested directories.

  $ touch nested/nested.spec
  $ spectec query outline nested
  nested/a.spectec
    1 syntax top
  nested/inner/b.spectec
    1 syntax deep

fact: outline prints no file line for a file without definitions.

  $ mkdir empty && touch empty/a.spectec
  $ spectec query outline empty

fact: A linked file is outlined under the path of the file it links to.

  $ mkdir linked && cp imp/spec.spectec real.spectec
  $ ln -s ../real.spectec linked/spec.spectec
  $ spectec query outline linked | head -3
  real.spectec
    4 syntax pair
    5 syntax map

fact: outline of a path that does not exist gets one error.

  $ spectec query outline nope --color never
  error: `nope` does not exist
  
    source: io
  [1]

fact: outline fails when it cannot list a directory under PATH.

  $ chmod 000 locked/inner/sub
  $ spectec query outline locked --spec imp --color never
  error: cannot list locked/inner/sub: Permission denied
    --> locked
    |
    | source: io
  [1]
  $ chmod 755 locked/inner/sub
