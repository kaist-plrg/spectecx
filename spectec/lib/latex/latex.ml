open El

type t = Formula.t

let of_exp = Notation.formula_of_exp
let of_typ = Notation.formula_of_typ
let of_prem = Notation.formula_of_prem
let to_string = Formula.to_string
let defs_of_spec (spec : Pass.elaborable) : def list = (spec :> spec)

let relation_signatures (spec : Pass.elaborable) : (string * t) list =
  defs_of_spec spec
  |> List.filter_map (fun (def : def) ->
         match def.it with
         | RelD (id, nottyp, _) ->
             Some
               ( id.it,
                 Notation.formula_of_relation_signature id ~notation:nottyp )
         | _ -> None)

let rules_by_relation (spec : Pass.elaborable) : (string * t) list =
  defs_of_spec spec
  |> List.filter_map (fun (def : def) ->
         match def.it with
         | RuleD (id_rel, id_rule, exp, prems) ->
             Some (id_rel.it, (id_rel, id_rule, exp, prems))
         | _ -> None)
  |> Common.Group.in_order
  |> List.map (fun (name, rules) -> (name, Notation.formula_of_rules rules))

let function_signatures (spec : Pass.elaborable) : (string * t) list =
  defs_of_spec spec
  |> List.filter_map (fun (def : def) ->
         match def.it with
         | DecD (id, tparams, params, plaintyp, _) ->
             Some
               ( id.it,
                 Notation.formula_of_function_signature id ~tparams ~params
                   ~result_typ:plaintyp )
         | BuiltinDecD (id, tparams, params, plaintyp, _) ->
             Some
               ( id.it,
                 Notation.formula_of_builtin_signature id ~tparams ~params
                   ~result_typ:plaintyp )
         | _ -> None)

let clauses_by_function (spec : Pass.elaborable) : (string * t) list =
  defs_of_spec spec
  |> List.filter_map (fun (def : def) ->
         match def.it with
         | DefD (id, tparams, args, exp, prems) ->
             Some (id.it, (id, tparams, args, exp, prems))
         | _ -> None)
  |> Common.Group.in_order
  |> List.map (fun (name, clauses) ->
         (name, Notation.formula_of_clauses clauses))
