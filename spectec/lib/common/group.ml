(** - fact: Operations on keyed values that keep the order in which each key
      first occurs. *)

(** - fact: [in_order pairs] groups [(key, value)] pairs by key. *)
let in_order (pairs : (string * 'a) list) : (string * 'a list) list =
  let table = Hashtbl.create 16 in
  let order = ref [] in
  List.iter
    (fun (key, v) ->
      if not (Hashtbl.mem table key) then order := key :: !order;
      let prev = try Hashtbl.find table key with Not_found -> [] in
      Hashtbl.replace table key (prev @ [ v ]))
    pairs;
  List.rev_map (fun key -> (key, Hashtbl.find table key)) !order

(** - fact: [first_of_each ~key values] keeps the first of the values that share
      a key, in the order of [values]. *)
let first_of_each ~key values =
  let seen = Hashtbl.create 16 in
  List.filter
    (fun value ->
      let key = key value in
      if Hashtbl.mem seen key then false
      else (
        Hashtbl.add seen key ();
        true))
    values
