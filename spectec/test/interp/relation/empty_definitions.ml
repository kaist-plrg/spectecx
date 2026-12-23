module H = Harness
module V = Lang.Il.Value

let nat n = V.nat (Bigint.of_int n)

let spec =
  H.compile_file
    ~allowed_warnings:
      [
        "relation Never has no rules defined";
        "dec $never has no clauses defined";
      ]
    "empty_definitions.spectec"

let run () =
  H.check spec ~name:"a negated premise on a relation with no rules holds"
    ~relation:"Not_never"
    ~args:(fun () -> [ nat 0 ])
    (H.returns (fun () -> [ V.text "holds" ]));
  (* AL reports an unmatched function through its failure trace, without the
     "function was not matched" message. *)
  H.check spec ~modes:[ H.Sl; H.Pl ]
    ~name:"a function with no clauses is not matched" ~relation:"Calls_never"
    ~args:(fun () -> [ nat 0 ])
    (H.fails_with "function was not matched");
  H.check spec ~modes:[ H.Al ]
    ~name:"a function with no clauses fails without a warning"
    ~relation:"Calls_never"
    ~args:(fun () -> [ nat 0 ])
    H.fails
