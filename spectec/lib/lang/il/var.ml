open Common.Annotated
open Types.Expression
open Types

(** [as_exp var] rebuilds the expression form of [var], wrapping one [IterE] per
    iteration dimension. *)
let as_exp ({ varid; typ; iters } : var) : exp =
  let exp_base = VarE varid $$ (varid.at, { typ = typ.it; annot = () }) in
  let exp, _ =
    List.fold_left
      (fun ((exp : exp), iters_below) iter ->
        let typ' = IterT { typ = exp.note.typ $ exp.at; iter } in
        let iterexp = (iter, [ { varid; typ; iters = iters_below } ]) in
        let exp =
          IterE (exp, iterexp) $$ (exp.at, { typ = typ'; annot = () })
        in
        (exp, iters_below @ [ iter ]))
      (exp_base, []) iters
  in
  exp

(* Variables compare by name and iteration dimensions only. The type is carried
   for reconstruction but ignored for identity. *)
type t = var

let compare (var_a : t) (var_b : t) : int = Eq.compare_var var_a var_b
let equal (var_a : t) (var_b : t) : bool = Eq.eq_var var_a var_b

module Set = Set.Make (struct
  type nonrec t = t

  let compare = compare
end)
