module El = Lang.El

type kind =
  | Syntax
  | Var
  | Relation
  | Rule of { relation : string }
  | Dec
  | BuiltinDec
  | Def

type definition = { kind : kind; name : string; location : Common.Location.t }
type t = definition list

let of_def (def : El.def) =
  let definition kind name = { kind; name; location = def.at } in
  match def.it with
  | El.SynD ids ->
      List.map
        (fun ((id : El.id), _tparams) ->
          definition Syntax (El.Print.string_of_typid id))
        ids
  | El.TypD (id, _, _, _) -> [ definition Syntax (El.Print.string_of_typid id) ]
  | El.VarD (id, _, _) -> [ definition Var (El.Print.string_of_varid id) ]
  | El.RelD (id, _, _) -> [ definition Relation (El.Print.string_of_relid id) ]
  | El.RuleD (relid, ruleid, _, _) ->
      let relation = El.Print.string_of_relid relid in
      [
        definition
          (Rule { relation })
          (relation ^ El.Print.string_of_ruleid ruleid);
      ]
  | El.DecD (id, _, _, _, _) -> [ definition Dec (El.Print.string_of_defid id) ]
  | El.BuiltinDecD (id, _, _, _, _) ->
      [ definition BuiltinDec (El.Print.string_of_defid id) ]
  | El.DefD (id, _, _, _, _) -> [ definition Def (El.Print.string_of_defid id) ]
  | El.SepD -> []

let of_spec spec = List.concat_map of_def spec

let find_all definitions ~name =
  List.filter (fun definition -> String.equal definition.name name) definitions

let missing_names definitions ~names =
  List.filter (fun name -> find_all definitions ~name = []) names

let is_rule_of definition ~relation =
  match definition.kind with
  | Rule rule -> String.equal rule.relation relation
  | Syntax | Var | Relation | Dec | BuiltinDec | Def -> false

let is_function kind =
  match kind with
  | Dec | BuiltinDec | Def -> true
  | Syntax | Var | Relation | Rule _ -> false

let base_name name =
  (Lang.Xl.Var.strip_var_suffix
     Common.Annotated.(name $ Common.Location.Unknown))
    .it

let edit_distance a b =
  let previous = Array.init (String.length b + 1) Fun.id in
  String.iteri
    (fun i char_a ->
      let current = Array.make (String.length b + 1) (i + 1) in
      String.iteri
        (fun j char_b ->
          current.(j + 1) <-
            min
              (min (previous.(j + 1) + 1) (current.(j) + 1))
              (previous.(j) + if char_a = char_b then 0 else 1))
        b;
      Array.blit current 0 previous 0 (Array.length current))
    a;
  previous.(String.length b)

let similar_names definitions ~name =
  let candidates =
    List.map (fun definition -> definition.name) definitions
    |> List.filter (fun candidate -> not (String.equal candidate name))
    |> Common.Group.first_of_each ~key:Fun.id
  in
  let max_distance =
    match String.length name with 0 | 1 | 2 -> 0 | 3 | 4 -> 1 | _ -> 2
  in
  let differs_by_dollar candidate =
    String.equal candidate ("$" ^ name) || String.equal ("$" ^ candidate) name
  in
  let is_metavariable candidate =
    let base = base_name name in
    (not (String.equal base name))
    && String.equal candidate base
    && List.exists
         (fun definition ->
           String.equal definition.name candidate
           && (definition.kind = Var || definition.kind = Syntax))
         definitions
  in
  let near =
    List.filter_map
      (fun candidate ->
        let distance = edit_distance name candidate in
        if
          distance <= max_distance
          && (not (differs_by_dollar candidate))
          && not (is_metavariable candidate)
        then
          Some
            ( ( distance,
                not (String.starts_with ~prefix:name candidate),
                candidate ),
              candidate )
        else None)
      candidates
    |> List.sort (fun (key_a, _) (key_b, _) -> compare key_a key_b)
    |> List.map snd
  in
  List.filter differs_by_dollar candidates
  @ List.filter is_metavariable candidates
  @ near
  |> List.filteri (fun i _ -> i < 5)

let atoms_of_nottyp (nottyp : El.nottyp) =
  let rec atoms_of_typ acc (typ : El.typ) =
    match typ with
    | El.PlainT _ -> acc
    | El.NotationT nottyp -> atoms_of_nottyp acc nottyp
  and atoms_of_nottyp acc (nottyp : El.nottyp) =
    match nottyp.it with
    | El.AtomT atom -> atom :: acc
    | El.SeqT typs -> List.fold_left atoms_of_typ acc typs
    | El.InfixT (typ_l, atom, typ_r) ->
        atoms_of_typ (atom :: atoms_of_typ acc typ_l) typ_r
    | El.BrackT (atom_l, typ, atom_r) ->
        atom_r :: atoms_of_typ (atom_l :: acc) typ
  in
  atoms_of_nottyp [] nottyp

let declared_atoms (def : El.def) =
  match def.it with
  | El.TypD (_, _, { it = El.VariantTD typcases; _ }, _) ->
      List.concat_map
        (fun ((typ : El.typ), _hints) ->
          match typ with
          | El.PlainT _ -> []
          | El.NotationT nottyp -> atoms_of_nottyp nottyp)
        typcases
  | El.TypD (_, _, { it = El.StructTD typfields; _ }, _) ->
      List.map (fun (atom, _plaintyp, _hints) -> atom) typfields
  | El.RelD (_, nottyp, _) -> atoms_of_nottyp nottyp
  | El.TypD _ | El.SynD _ | El.VarD _ | El.RuleD _ | El.DecD _
  | El.BuiltinDecD _ | El.DefD _ | El.SepD ->
      []

let is_named_atom (atom : El.atom) =
  match atom.it with
  | Lang.Xl.Atom.Keyword _ | Lang.Xl.Atom.Tag _ -> true
  | _ -> false

let declarers_of_atom spec ~atom =
  List.concat_map
    (fun def ->
      if
        List.exists
          (fun declared ->
            is_named_atom declared
            && String.equal (El.Print.string_of_atom declared) atom)
          (declared_atoms def)
      then of_def def
      else [])
    spec

let string_of_kind = function
  | Syntax -> "syntax"
  | Var -> "var"
  | Relation -> "relation"
  | Rule _ -> "rule"
  | Dec -> "dec"
  | BuiltinDec -> "builtin dec"
  | Def -> "def"
