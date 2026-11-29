`elab` prints IL, `algo` prints AL, `struct` prints SL, and `annotate` prints PL.

  $ cat > flip.spectec <<'EOF'
  > dec $flip(bool) : bool
  > def $flip(true) = false
  > def $flip(false) = true
  > EOF

  $ spectec elab flip.spectec
  dec $flip(bool) : bool
  
     def 0(true) = false
  
     def 1(false) = true

  $ spectec algo flip.spectec
  dec $flip(bool) : bool
  
     def 0(bool) = false
        if (bool = true)
  
     def 1(bool) = true
        if (bool = false)

The PL declaration includes the builtin's result type, as in IL.

  $ cat > builtin.spectec <<'EOF'
  > builtin dec $sum_nat(nat*) : nat
  > EOF

  $ spectec annotate builtin.spectec
  builtin dec $sum_nat(nat*) : nat

`--locations` requests source locations for definitions in every language and for rules and clauses in IL and AL.

  $ spectec elab --locations flip.spectec
  ;; flip.spectec:1:1-1:23:
  dec $flip(bool) : bool
  
     ;; flip.spectec:2:1-2:24:
     def 0(true) = false
  
     ;; flip.spectec:3:1-3:24:
     def 1(false) = true

  $ spectec algo --locations flip.spectec
  ;; flip.spectec:1:1-1:23:
  dec $flip(bool) : bool
  
     ;; flip.spectec:2:1-2:24:
     def 0(bool) = false
        if (bool = true)
  
     ;; flip.spectec:3:1-3:24:
     def 1(bool) = true
        if (bool = false)

  $ cat > not.spectec <<'EOF'
  > relation Not: bool |- bool
  >   hint(input %0)
  > rule Not/true: true |- false
  > rule Not/false: false |- true
  > EOF

  $ spectec elab --locations not.spectec
  ;; not.spectec:1:1-2:17:
  relation Not: bool |- (% : bool)
  
     ;; not.spectec:3:1-3:29:
     rule true: true |- false
  
     ;; not.spectec:4:1-4:30:
     rule false: false |- true

  $ spectec algo --locations not.spectec
  ;; not.spectec:1:1-2:17:
  relation Not: bool |- (% : bool)
  
     ;; not.spectec:3:1-3:29:
     rule true: bool |- false
        if (bool = true)
  
     ;; not.spectec:4:1-4:30:
     rule false: bool |- true
        if (bool = false)

  $ spectec struct --locations not.spectec
  ;; not.spectec:1:1-2:17:
  relation Not: bool |- %
  
  1. Case analysis on bool
  
    1. Case (% = true)
  
      1. Result in false
  
    2. Case (% = false)
  
      1. Result in true

  $ spectec annotate --locations not.spectec
  ;; not.spectec:1:1-2:17:
  relation Not: bool|-%
  
  1. Case analysis on bool
  
    1. Case (% = true)
  
      1. Result in false
  
    2. Case (% = false)
  
      1. Result in true

  $ cat > lookup.spectec <<'EOF'
  > syntax pair<K, V> = K -> V
  > syntax map<K, V> = pair<K, V>*
  > dec $lookup<K, V>(map<K, V>, K) : V?
  > def $lookup<K, V>(eps, K_query) = eps
  > def $lookup<K, V>((K_h -> V_h) :: (K_t -> V_t)*, K_query) = V_h
  >   -- if K_h = K_query
  > def $lookup<K, V>((K_h -> V_h) :: (K_t -> V_t)*, K_query)
  >   = $lookup<K, V>((K_t -> V_t)*, K_query)
  >   -- otherwise
  > EOF

  $ spectec annotate lookup.spectec
  syntax pair<K, V> =
     | K -> V
  
  syntax map<K, V> = pair<K, V>*
  
  dec $lookup<K, V>(pair<K, V>*, K_query)
  
  1. Case analysis on pair<K, V>*
  
    1. Case (% matches [])
  
      1. Return ?()
  
    2. Case (let (K_h -> V_h) :: (K_t -> V_t)*{<- K_t*, V_t*} = % matches _ :: _)
  
      1. If ((K_h = K_query)), then
  
        1. Return ?(V_h)
  
  2. Otherwise,
  
    1. Otherwise
  
      1. If (pair<K, V>* matches _ :: _), then
  
        1. (Let (K_h -> V_h) :: (K_t -> V_t)*{<- K_t*, V_t*} be pair<K, V>*)
  
        2. Return $lookup<K, V>((K_t -> V_t)*{<- K_t*, V_t*}, K_query)
