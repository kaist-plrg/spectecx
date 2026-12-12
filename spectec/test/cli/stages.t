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
  relation Not: bool |- % {
    case bool {
      % = true {
        output false
      }
      % = false {
        output true
      }
    }
  }

  $ spectec annotate --locations not.spectec
  ;; not.spectec:1:1-2:17:
  relation Not: bool |- % {
    case bool {
      % = true {
        output false
      }
      % = false {
        output true
      }
    }
  }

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
  
  dec $lookup<K, V>(pair<K, V>*, K_query) {
    case pair<K, V>* {
      % matches [] {
        return ?()
      }
      let (K_h -> V_h) :: (K_t -> V_t)*{<- K_t*, V_t*} = % in {
        if (K_h = K_query) {
          return ?(V_h)
        }
      }
    }
  } otherwise {
    if let (K_h -> V_h) :: (K_t -> V_t)*{<- K_t*, V_t*} = pair<K, V>* in {
      return $lookup<K, V>((K_t -> V_t)*{<- K_t*, V_t*}, K_query)
    }
  }

The PL printer groups the alternatives of an SL block in `try { } or { }`. It prints a binding guard as the `let` line the guard includes. An option binding takes the form `if let ?(x) = e in`.

  $ spectec annotate ../../specs/impty/base/spec.spectec | sed -n '/^relation Check_expr/,/^}/p;/^relation Run_prog/,/^}/p'
  relation Check_expr: tenv |- expr : % {
    case expr {
      let literal = % as? literal in {
        case literal {
          let _NUM i = % in {
            output INT
          }
          let _BOOL b = % in {
            output BOOL
          }
        }
      }
      let x = % as? id in {
        if let ?(t) = $lookup<id, type>(tenv, x) in {
          output t
        }
      }
      let '!' e = % in {
        rel Check_expr: tenv |- e : type
        if type matches BOOL {
          output BOOL
        } else phantom#1
      }
      let e_l '+' e_r = % in {
        rel Check_expr: tenv |- e_l : type
        if type matches INT {
          rel Check_expr: tenv |- e_r : type'
          if type' matches INT {
            output INT
          } else phantom#2
        } else phantom#3
      }
      let e_l '<=' e_r = % in {
        rel Check_expr: tenv |- e_l : type
        if type matches INT {
          rel Check_expr: tenv |- e_r : type'
          if type' matches INT {
            output BOOL
          } else phantom#4
        } else phantom#5
      }
      let e_l '&&' e_r = % in {
        rel Check_expr: tenv |- e_l : type
        if type matches BOOL {
          rel Check_expr: tenv |- e_r : type'
          if type' matches BOOL {
            output BOOL
          } else phantom#6
        } else phantom#7
      }
    }
  }
  relation Run_prog: |- command -| % {
    relassert Check_prog: |- command {
      rel Eval_prog: |- command -| env
      output env
    } else phantom#22
  }

The PL printer combines a match check and its binding in `if let p = e in`.

  $ spectec annotate ../../specs/impty/base/spec.spectec | grep -m1 'if let _BOOL'
        if let _BOOL b_e = literal in {

The PL printer combines a subtype check and its binding in `if let x = e as? t in`.

  $ spectec annotate ../../specs/impty/closure/spec.spectec | grep -m1 'if let literal ='
        if let literal = value as? literal in {
