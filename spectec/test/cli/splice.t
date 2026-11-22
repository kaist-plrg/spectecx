Splice warnings underline only the unknown name, including after indentation
and before arguments.

  $ mkdir input
  $ cat > input/anchors.adoc <<'EOF'
  > ${unknown:}
  >   ${unknown: key}
  > EOF
  $ spectec splice -i input -o output ../../specs/impty/base/spec.spectec --color never
  warning: unknown splice anchor: unknown
    --> input/anchors.adoc:1:3
    |
  1 | ${unknown:}
    |   ^^^^^^^
    |
    | source: splice
  
  warning: unknown splice anchor: unknown
    --> input/anchors.adoc:2:5
    |
  2 |   ${unknown: key}
    |     ^^^^^^^
    |
    | source: splice

Two documents spliced in one run share a single `[[lookup]]` link target.

  $ mkdir chapters
  $ cat > chapters/a.adoc <<'EOF'
  > ${func-prose: lookup}
  > EOF
  $ cp chapters/a.adoc chapters/b.adoc
  $ spectec splice -i chapters -o chapters-out ../../specs/impty/base/spec.spectec --color never
  $ cat chapters-out/a.adoc chapters-out/b.adoc | grep -c '^\[\[lookup\]\]$'
  1

The title and body prose for `lookup` share one link target.

  $ mkdir function
  $ cat > function/function.adoc <<'EOF'
  > ${func-title-prose: lookup}
  > ${func-prose: lookup}
  > EOF
  $ spectec splice -i function -o function-out ../../specs/impty/base/spec.spectec --color never
  $ grep -c '^\[\[lookup\]\]$' function-out/function.adoc
  1

Body prose alone supplies link targets for `lookup` and `Check_expr`.

  $ mkdir prose
  $ cat > prose/prose.adoc <<'EOF'
  > ${func-prose: lookup}
  > ${rel-prose: Check_expr}
  > EOF
  $ spectec splice -i prose -o prose-out ../../specs/impty/base/spec.spectec --color never
  $ grep -c '^\[\[lookup\]\]$' prose-out/prose.adoc
  1
  $ grep -c '^\[\[Check_expr\]\]$' prose-out/prose.adoc
  1

The driver places each known anchor's text inside its frame.

The driver writes each `[[key]]` link target at the first anchor that resolves the key and requests a header.

The unused-keys report includes every registered anchor name.

  $ mkdir known
  $ cat > known/known.adoc <<'EOF'
  > ${syntax: type}
  > ${syntax: type}
  > ${rel-title-prose: Check_prog}
  > EOF
  $ spectec splice -i known -o known-out --missing known.missing ../../specs/impty/base/spec.spectec --color never
  $ cat known-out/known.adoc
  [[type]]
  [source,bison]
  ----
  syntax type = 
     | INT
     | BOOL
  ----
  [source,bison]
  ----
  syntax type = 
     | INT
     | BOOL
  ----
  [[Check_prog]]
  [.sidebar-title]
  ****
  xref:Check_prog[Check_prog]:
  
  * Program ``command`` is well-typed
  ****
  $ grep '^#' known.missing
  # func-latex: 1/1 unused (100.00%)
  # func-prose: 1/1 unused (100.00%)
  # func-source: 1/1 unused (100.00%)
  # func-title-latex: 1/1 unused (100.00%)
  # func-title-prose: 1/1 unused (100.00%)
  # func-title-source: 1/1 unused (100.00%)
  # rel-latex: 7/7 unused (100.00%)
  # rel-prose: 7/7 unused (100.00%)
  # rel-source: 7/7 unused (100.00%)
  # rel-title-latex: 7/7 unused (100.00%)
  # rel-title-prose: 6/7 unused (85.71%)
  # rel-title-source: 7/7 unused (100.00%)
  # syntax: 10/11 unused (90.91%)

Every key used in the impty example resolves against the base spec.

  $ spectec splice -i ../../examples/splice -o example-out ../../specs/impty/base/spec.spectec --color never

One collapsible block holds a separate `[latexmath]` block for each key.

  $ mkdir latex
  $ cat > latex/latex.adoc <<'EOF'
  > ${rel-latex: Check_prog Eval_prog}
  > EOF
  $ spectec splice -i latex -o latex-out ../../specs/impty/base/spec.spectec --color never
  $ cat latex-out/latex.adoc
  ifdef::backend-html5[]
  .Click to view the mathematical definition
  [%collapsible]
  ====
  [latexmath]
  ++++
  \begin{array}{l}
  {\scriptstyle \texttt{Check\_prog}} \\
  {\displaystyle\frac{\epsilon \vdash \mathsf{command} \dashv \mathsf{tenv}}{\vdash\mathsf{command}}}
  \end{array}
  ++++
  
  [latexmath]
  ++++
  \begin{array}{l}
  {\scriptstyle \texttt{Eval\_prog}} \\
  {\displaystyle\frac{\epsilon \vdash \mathsf{command} \dashv \mathsf{env}}{\vdash\mathsf{command} \dashv \mathsf{env}}}
  \end{array}
  ++++
  ====
  
  [.empty]
  --
  
  
  --
  
  endif::[]

The LaTeX entries for relation and function titles render signatures. The function body entry aligns the equal signs of its clauses.

  $ mkdir kinds
  $ cat > kinds/kinds.adoc <<'EOF'
  > ${rel-title-latex: Check_prog}
  > ${func-title-latex: lookup}
  > ${func-latex: lookup}
  > EOF
  $ spectec splice -i kinds -o kinds-out ../../specs/impty/base/spec.spectec --color never
  $ cat kinds-out/kinds.adoc
  ifdef::backend-html5[]
  .Click to view the mathematical definition
  [%collapsible]
  ====
  [latexmath]
  ++++
  \mathrm{Check\_prog} : {\vdash\mathsf{prog}}
  ++++
  ====
  
  [.empty]
  --
  
  
  --
  
  endif::[]
  ifdef::backend-html5[]
  .Click to view the mathematical definition
  [%collapsible]
  ====
  [latexmath]
  ++++
  \mathrm{lookup}\langle\mathsf{K}, \mathsf{V}\rangle(\mathsf{map}\langle\mathsf{K}, \mathsf{V}\rangle, \mathsf{K}) : {\mathsf{V}}^{?}
  ++++
  ====
  
  [.empty]
  --
  
  
  --
  
  endif::[]
  ifdef::backend-html5[]
  .Click to view the mathematical definition
  [%collapsible]
  ====
  [latexmath]
  ++++
  \begin{array}{lcl}
  \mathrm{lookup}\langle\mathsf{K}, \mathsf{V}\rangle(\epsilon, {\mathsf{K}}_{\mathsf{query}}) & = & \epsilon \\[1ex]
  \mathrm{lookup}\langle\mathsf{K}, \mathsf{V}\rangle(({\mathsf{K}}_{\mathsf{h}} \to {\mathsf{V}}_{\mathsf{h}}) \mathbin{::} {({\mathsf{K}}_{\mathsf{t}} \to {\mathsf{V}}_{\mathsf{t}})}^{\ast}, {\mathsf{K}}_{\mathsf{query}}) & = & {\mathsf{V}}_{\mathsf{h}}\quad \mathrm{if}\mkern3mu{\mathsf{K}}_{\mathsf{h}} = {\mathsf{K}}_{\mathsf{query}} \\[1ex]
  \mathrm{lookup}\langle\mathsf{K}, \mathsf{V}\rangle(({\mathsf{K}}_{\mathsf{h}} \to {\mathsf{V}}_{\mathsf{h}}) \mathbin{::} {({\mathsf{K}}_{\mathsf{t}} \to {\mathsf{V}}_{\mathsf{t}})}^{\ast}, {\mathsf{K}}_{\mathsf{query}}) & = & \mathrm{lookup}\langle\mathsf{K}, \mathsf{V}\rangle({({\mathsf{K}}_{\mathsf{t}} \to {\mathsf{V}}_{\mathsf{t}})}^{\ast}, {\mathsf{K}}_{\mathsf{query}})\quad \mathrm{otherwise}
  \end{array}
  ++++
  ====
  
  [.empty]
  --
  
  
  --
  
  endif::[]
