impty CLI: instruction-coverage full in SL mode against hello.imp.

  $ SPEC=../../specs/impty/base/spec.spectec
  $ HELLO=../../testdata/interp/impty/base/hello.imp

Full instruction coverage emits a GCOV-style annotated spec over the SL
instructions:

The full report shows successes and failures for each `if` or case
instruction. It also shows how often each case guard held or failed.

  $ spectec impty eval --spec $SPEC -p $HELLO --color never --sl --instruction-coverage.level full
  
  === SL Instruction Coverage ===
  
  SL Instructions: 63/145 attempted (43.45%), 63/145 succeeded (43.45%)
  36 rel instructions
  32 if and case instructions: succeeded 16/32 (50.00%), failed 0/32 (0.00%), neither 16/32 (50.00%), total 16/64 (25.00%)
  
  dec $lookup:
     2/####   case pair<K, V>*
  ####/   2      % matches []:
  ####            return ?()
     2/####      % matches _ :: _:
     2            let (K_h -> V_h) :: (K_t -> V_t)*{<- K_t*, V_t*} = pair<K, V>*
     2/####         if (K_h = K_query)
     2                return ?(V_h)
  ####/####   if pair<K, V>* matches _ :: _
  ####          let (K_h -> V_h) :: (K_t -> V_t)*{<- K_t*, V_t*} = pair<K, V>*
  ####            return $lookup<K, V>((K_t -> V_t)*{<- K_t*, V_t*}, K_query)
  
  relation Check_expr:
     4/####   case expr
     2/   2      % <: literal:
     2            let literal = expr as! literal
     2/####         case literal
     2/####            % matches _NUM _:
     2                  let _NUM i = literal
     2                    output INT
  ####/####            % matches _BOOL _:
  ####                  let _BOOL b = literal
  ####                    output BOOL
     1/   1      % <: id:
     1            let x = expr as! id
     1              let type? = $lookup<id, type>(tenv, x)
     1/####           if type? matches ?(_)
     1                  let ?(t) = type?
     1                    output t
  ####/   1      % matches '!' _:
  ####            let '!' e = expr
  ####              rel Check_expr: tenv |- e : type
  ####/####           if type matches BOOL
  ####                  output BOOL
  ####/   1      % matches _ '+' _:
  ####            let e_l '+' e_r = expr
  ####              rel Check_expr: tenv |- e_l : type
  ####/####           if type matches INT
  ####                  rel Check_expr: tenv |- e_r : type'
  ####/####               if type' matches INT
  ####                      output INT
     1/####      % matches _ '<=' _:
     1            let e_l '<=' e_r = expr
     1              rel Check_expr: tenv |- e_l : type
     1/####           if type matches INT
     1                  rel Check_expr: tenv |- e_r : type'
     1/####               if type' matches INT
     1                      output BOOL
  ####/####      % matches _ '&&' _:
  ####            let e_l '&&' e_r = expr
  ####              rel Check_expr: tenv |- e_l : type
  ####/####           if type matches BOOL
  ####                  rel Check_expr: tenv |- e_r : type'
  ####/####               if type' matches BOOL
  ####                      output BOOL
  
  relation Check_command:
     3/####   case command
  ####/   3      % matches SKIP:
  ####            output tenv
     2/   1      % matches _ _ '=' _:
     2            let t x '=' e = command
     2              rel Check_expr: tenv |- e : type
     2/####           if (type = t)
     2                  output (x -> t) :: tenv
  ####/   1      % matches _ '=' _:
  ####            let x '=' e = command
  ####              rel Check_expr: tenv |- e : t
  ####/####           if ($lookup<id, type>(tenv, x) = ?(t))
  ####                  output tenv
  ####/   1      % matches IF _ THEN _ ELSE _ END:
  ####            let IF e THEN c_1 ELSE c_2 END = command
  ####              rel Check_expr: tenv |- e : type
  ####/####           if type matches BOOL
  ####                  rel Check_command: tenv |- c_1 -| tenv_1
  ####                    rel Check_command: tenv |- c_2 -| tenv_2
  ####                      output tenv
  ####/   1      % matches WHILE _ DO _ END:
  ####            let WHILE e DO c END = command
  ####              rel Check_expr: tenv |- e : type
  ####/####           if type matches BOOL
  ####                  rel Check_command: tenv |- c -| tenv_1
  ####                    output tenv
     1/####      % matches _ ';' _:
     1            let c_1 ';' c_2 = command
     1              rel Check_command: tenv |- c_1 -| tenv_1
     1                rel Check_command: tenv_1 |- c_2 -| tenv_2
     1                  output tenv_2
  
  relation Check_prog:
     1        rel Check_command: [] |- command -| tenv
     1          holds
  
  relation Eval_expr:
     4/####   case expr
     2/   2      % <: literal:
     2            let literal = expr as! literal
     2/####         case literal
     2/####            % matches _NUM _:
     2                  let _NUM i = literal
     2                    output _NUM i
  ####/####            % matches _BOOL _:
  ####                  let _BOOL b = literal
  ####                    output _BOOL b
     1/   1      % <: id:
     1            let x = expr as! id
     1              let value? = $lookup<id, value>(env, x)
     1/####           if value? matches ?(_)
     1                  let ?(v) = value?
     1                    output v
  ####/   1      % matches '!' _:
  ####            let '!' e = expr
  ####              rel Eval_expr: env |- e ==> literal
  ####/####           if literal matches _BOOL _
  ####                  let _BOOL b_e = literal
  ####                    let b = ~b_e
  ####                      output _BOOL b
  ####/   1      % matches _ '+' _:
  ####            let e_l '+' e_r = expr
  ####              rel Eval_expr: env |- e_l ==> literal
  ####/####           if literal matches _NUM _
  ####                  let _NUM i_l = literal
  ####                    rel Eval_expr: env |- e_r ==> literal'
  ####/####                 if literal' matches _NUM _
  ####                        let _NUM i_r = literal'
  ####                          let i = (i_l + i_r)
  ####                            output _NUM i
     1/####      % matches _ '<=' _:
     1            let e_l '<=' e_r = expr
     1              rel Eval_expr: env |- e_l ==> literal
     1/####           if literal matches _NUM _
     1                  let _NUM i_l = literal
     1                    rel Eval_expr: env |- e_r ==> literal'
     1/####                 if literal' matches _NUM _
     1                        let _NUM i_r = literal'
     1                          let b = (i_l <= i_r)
     1                            output _BOOL b
  ####/####      % matches _ '&&' _:
  ####            let e_l '&&' e_r = expr
  ####              rel Eval_expr: env |- e_l ==> literal
  ####/####           if literal matches _BOOL _
  ####                  let _BOOL b_l = literal
  ####                    rel Eval_expr: env |- e_r ==> literal'
  ####/####                 if literal' matches _BOOL _
  ####                        let _BOOL b_r = literal'
  ####                          let b = (b_l /\ b_r)
  ####                            output _BOOL b
  
  relation Eval_command:
     3/####   case command
  ####/   3      % matches SKIP:
  ####            output env
     2/   1      % matches _ _ '=' _:
     2            let t x '=' e = command
     2              rel Eval_expr: env |- e ==> v
     2                output (x -> v) :: env
  ####/   1      % matches _ '=' _:
  ####            let x '=' e = command
  ####              rel Eval_expr: env |- e ==> v
  ####                output (x -> v) :: env
  ####/   1      % matches IF _ THEN _ ELSE _ END:
  ####            let IF e THEN c_1 ELSE c_2 END = command
  ####              rel Eval_expr: env |- e ==> literal
  ####/####           case literal
  ####/####              % = (_BOOL true):
  ####                    rel Eval_command: env |- c_1 -| env_1
  ####                      output env_1
  ####/####              % = (_BOOL false):
  ####                    rel Eval_command: env |- c_2 -| env_2
  ####                      output env_2
  ####/   1      % matches WHILE _ DO _ END:
  ####            let WHILE e DO c END = command
  ####              rel Eval_expr: env |- e ==> literal
  ####/####           case literal
  ####/####              % = (_BOOL false):
  ####                    output env
  ####/####              % = (_BOOL true):
  ####                    rel Eval_command: env |- c -| env_1
  ####                      rel Eval_command: env_1 |- (WHILE e DO c END) -| env_2
  ####                        output env_2
     1/####      % matches _ ';' _:
     1            let c_1 ';' c_2 = command
     1              rel Eval_command: env |- c_1 -| env_1
     1                rel Eval_command: env_1 |- c_2 -| env_2
     1                  output env_2
  
  relation Eval_prog:
     1        rel Eval_command: [] |- command -| env
     1          output env
  
  relation Run_prog:
     1/####   relassert Check_prog: |- command
     1          rel Eval_prog: |- command -| env
     1            output env
  [
    _ID y -> _BOOL true,
    _ID x -> _NUM 5
  ]
