open Common.Annotated
module Location = Common.Location
module Il = Lang.Il

(* The EL parser supplies no type parameters for opaque syntax, so the test
   builds IL directly. *)
let () =
  let at = Location.Unknown in
  let def =
    Il.TypD
      {
        synid = "container" $ at;
        tparams = [ "K" $ at; "V" $ at ];
        deftyp = Il.OpaqueT $ at;
      }
    $ at
  in
  assert (Il.Print.string_of_def def = "opaque syntax container<K, V>")
