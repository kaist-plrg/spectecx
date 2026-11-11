module El = Lang.El
module Location = Common.Location

type reference = { owner : Definitions.definition; location : Location.t }
type occurrence = { name : string; location : Location.t; variable : bool }
type t = (occurrence * Definitions.definition) list

let add_occurrence ?(variable = false) acc ~name ~location =
  { name; location; variable } :: acc

let rec plaintyp_occurrences acc (plaintyp : El.plaintyp) =
  match plaintyp.it with
  | El.BoolT | El.NumT _ | El.TextT -> acc
  | El.VarT (id, targs) ->
      List.fold_left plaintyp_occurrences
        (add_occurrence acc ~name:(El.Print.string_of_typid id) ~location:id.at)
        targs
  | El.ParenT plaintyp -> plaintyp_occurrences acc plaintyp
  | El.TupleT plaintyps -> List.fold_left plaintyp_occurrences acc plaintyps
  | El.IterT (plaintyp, _) -> plaintyp_occurrences acc plaintyp

and typ_occurrences acc (typ : El.typ) =
  match typ with
  | El.PlainT plaintyp -> plaintyp_occurrences acc plaintyp
  | El.NotationT nottyp -> nottyp_occurrences acc nottyp

and nottyp_occurrences acc (nottyp : El.nottyp) =
  match nottyp.it with
  | El.AtomT _ -> acc
  | El.SeqT typs -> List.fold_left typ_occurrences acc typs
  | El.InfixT (typ_l, _atom, typ_r) ->
      typ_occurrences (typ_occurrences acc typ_l) typ_r
  | El.BrackT (_atom_l, typ, _atom_r) -> typ_occurrences acc typ

and deftyp_occurrences acc (deftyp : El.deftyp) =
  match deftyp.it with
  | El.OpaqueTD -> acc
  | El.PlainTD plaintyp -> plaintyp_occurrences acc plaintyp
  | El.StructTD typfields ->
      List.fold_left
        (fun acc (_atom, plaintyp, _hints) -> plaintyp_occurrences acc plaintyp)
        acc typfields
  | El.VariantTD typcases ->
      List.fold_left
        (fun acc (typ, _hints) -> typ_occurrences acc typ)
        acc typcases

and exp_occurrences acc (exp : El.exp) =
  match exp.it with
  | El.BoolE _ | El.NumE _ | El.TextE _ | El.EpsE | El.HoleE _ | El.LatexE _
  | El.AtomE _ ->
      acc
  | El.VarE id ->
      add_occurrence ~variable:true acc
        ~name:(El.Print.string_of_varid id)
        ~location:id.at
  | El.CallE (id, targs, args) ->
      let acc =
        add_occurrence acc ~name:(El.Print.string_of_defid id) ~location:id.at
      in
      let acc = List.fold_left plaintyp_occurrences acc targs in
      List.fold_left arg_occurrences acc args
  | El.UnE (_, exp)
  | El.ArithE exp
  | El.LenE exp
  | El.ParenE exp
  | El.IterE (exp, _)
  | El.UnparenE exp ->
      exp_occurrences acc exp
  | El.BinE (exp_l, _, exp_r)
  | El.CmpE (exp_l, _, exp_r)
  | El.ConsE (exp_l, exp_r)
  | El.CatE (exp_l, exp_r)
  | El.IdxE (exp_l, exp_r)
  | El.MemE (exp_l, exp_r)
  | El.FuseE (exp_l, exp_r) ->
      exp_occurrences (exp_occurrences acc exp_l) exp_r
  | El.SliceE (exp_1, exp_2, exp_3) ->
      exp_occurrences (exp_occurrences (exp_occurrences acc exp_1) exp_2) exp_3
  | El.ListE exps | El.TupleE exps | El.SeqE exps ->
      List.fold_left exp_occurrences acc exps
  | El.StrE fields ->
      List.fold_left
        (fun acc (_atom, exp) -> exp_occurrences acc exp)
        acc fields
  | El.DotE (exp, _atom) -> exp_occurrences acc exp
  | El.UpdE (exp_l, path, exp_r) ->
      exp_occurrences (path_occurrences (exp_occurrences acc exp_l) path) exp_r
  | El.SubE (exp, plaintyp) ->
      plaintyp_occurrences (exp_occurrences acc exp) plaintyp
  | El.InfixE (exp_l, _atom, exp_r) ->
      exp_occurrences (exp_occurrences acc exp_l) exp_r
  | El.BrackE (_atom_l, exp, _atom_r) -> exp_occurrences acc exp

and path_occurrences acc (path : El.path) =
  match path.it with
  | El.RootP -> acc
  | El.IdxP (path, exp) -> exp_occurrences (path_occurrences acc path) exp
  | El.SliceP (path, exp_1, exp_2) ->
      exp_occurrences (exp_occurrences (path_occurrences acc path) exp_1) exp_2
  | El.DotP (path, _atom) -> path_occurrences acc path

and arg_occurrences acc (arg : El.arg) =
  match arg.it with
  | El.ExpA exp -> exp_occurrences acc exp
  | El.DefA id ->
      add_occurrence acc ~name:(El.Print.string_of_defid id) ~location:id.at

and param_occurrences acc (param : El.param) =
  match param.it with
  | El.ExpP plaintyp -> plaintyp_occurrences acc plaintyp
  | El.DefP (_id, _tparams, params, plaintyp) ->
      plaintyp_occurrences
        (List.fold_left param_occurrences acc params)
        plaintyp

and prem_occurrences acc (prem : El.prem) =
  match prem.it with
  | El.VarPr (id, plaintyp) ->
      plaintyp_occurrences
        (add_occurrence ~variable:true acc
           ~name:(El.Print.string_of_varid id)
           ~location:id.at)
        plaintyp
  | El.RulePr (id, exp) | El.RuleNotPr (id, exp) ->
      exp_occurrences
        (add_occurrence acc ~name:(El.Print.string_of_relid id) ~location:id.at)
        exp
  | El.IfPr exp | El.DebugPr exp -> exp_occurrences acc exp
  | El.ElsePr -> acc
  | El.IterPr (prem, _) -> prem_occurrences acc prem

let def_occurrences acc (def : El.def) =
  match def.it with
  | El.SynD _ | El.SepD -> acc
  | El.TypD (_id, _tparams, deftyp, _hints) -> deftyp_occurrences acc deftyp
  | El.VarD (_id, plaintyp, _hints) -> plaintyp_occurrences acc plaintyp
  | El.RelD (_id, nottyp, _hints) -> nottyp_occurrences acc nottyp
  | El.RuleD (_relid, _ruleid, exp, prems) ->
      List.fold_left prem_occurrences (exp_occurrences acc exp) prems
  | El.DecD (_id, _tparams, params, plaintyp, _hints)
  | El.BuiltinDecD (_id, _tparams, params, plaintyp, _hints) ->
      plaintyp_occurrences
        (List.fold_left param_occurrences acc params)
        plaintyp
  | El.DefD (_id, _tparams, args, exp, prems) ->
      let acc = List.fold_left arg_occurrences acc args in
      List.fold_left prem_occurrences (exp_occurrences acc exp) prems

let type_params (def : El.def) =
  match def.it with
  | El.TypD (_, tparams, _, _)
  | El.DecD (_, tparams, _, _, _)
  | El.BuiltinDecD (_, tparams, _, _, _)
  | El.DefD (_, tparams, _, _, _) ->
      List.map El.Print.string_of_tparam tparams
  | El.SynD _ | El.VarD _ | El.RelD _ | El.RuleD _ | El.SepD -> []

let of_spec (spec : El.spec) : t =
  List.concat_map
    (fun def ->
      let type_params = type_params def in
      let names_type_param (occurrence : occurrence) =
        List.mem
          (if occurrence.variable then Definitions.base_name occurrence.name
           else occurrence.name)
          type_params
      in
      let occurrences =
        List.rev (def_occurrences [] def)
        |> List.filter (fun occurrence -> not (names_type_param occurrence))
        |> List.stable_sort (fun (a : occurrence) (b : occurrence) ->
               Location.compare a.location b.location)
      in
      List.concat_map
        (fun owner ->
          List.map (fun occurrence -> (occurrence, owner)) occurrences)
        (Definitions.of_def def))
    spec

let find_all (references : t) ~name =
  List.filter_map
    (fun ((occurrence : occurrence), owner) ->
      if
        String.equal occurrence.name name
        || occurrence.variable
           && String.equal (Definitions.base_name occurrence.name) name
      then Some { owner; location = occurrence.location }
      else None)
    references
