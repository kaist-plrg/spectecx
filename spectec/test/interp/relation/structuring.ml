module Location = Common.Location
module H = Harness
module V = Lang.Il.Value
module Typ = Lang.Il.Typ
module Case = Lang.Il.Case

let ( $ ) = Common.Annotated.( $ )
let spec = H.compile_file "structuring.spectec"
let nat_type = Typ.nat $ Location.Unknown
let nat n = V.nat (Bigint.of_int n)
let nats ns = V.list nat_type (List.map nat ns)
let nat_pair_type = Typ.tuple [ nat_type; nat_type ] $ Location.Unknown

let nat_pairs pairs =
  V.list nat_pair_type (List.map (fun (a, b) -> V.tuple [ nat a; nat b ]) pairs)

let letter name = Case.case_v ~var:"letter" [ Case.kw name ]
let check_text_results = H.check_text_results spec

let run () =
  check_text_results ~relation:"Describe"
    [
      ("2", (fun () -> [ nat 2 ]), "even");
      ("3", (fun () -> [ nat 3 ]), "small odd");
      ("11", (fun () -> [ nat 11 ]), "large odd");
    ];
  H.check spec ~name:"shared predicate rejects zero" ~relation:"Describe"
    ~args:(fun () -> [ nat 0 ])
    H.fails;
  check_text_results ~relation:"Different_assertions"
    [ ("0", (fun () -> [ nat 0 ]), "second") ];
  check_text_results ~relation:"Earlier_negated_assertion"
    [ ("0", (fun () -> [ nat 0 ]), "second") ];
  check_text_results ~relation:"Later_negated_assertion"
    [ ("1", (fun () -> [ nat 1 ]), "second") ];
  check_text_results ~relation:"Fuzzy_if"
    [ ("1 and 1", (fun () -> [ nat 1; nat 1 ]), "third") ];
  check_text_results ~relation:"Case_analyses_on_two_values"
    [ ("3 and 1", (fun () -> [ nat 3; nat 1 ]), "third") ];
  check_text_results ~relation:"Case_and_membership_on_two_values"
    [ ("3 and 1", (fun () -> [ nat 3; nat 1 ]), "third") ];
  check_text_results ~relation:"Case_and_subtype_on_two_values"
    [ ("B and D", (fun () -> [ letter "B"; letter "D" ]), "third") ];
  check_text_results ~relation:"Case_and_pattern_on_two_values"
    [ ("C and D", (fun () -> [ letter "C"; letter "D" ]), "third") ];
  check_text_results ~relation:"Case_and_negation_on_two_values"
    [ ("7 and 3", (fun () -> [ nat 7; nat 3 ]), "third") ];
  check_text_results ~relation:"Case_and_inequality_on_two_values"
    [ ("1 and 2", (fun () -> [ nat 1; nat 2 ]), "third") ];
  check_text_results ~relation:"Case_and_swapped_equality_on_two_values"
    [ ("3 and 1", (fun () -> [ nat 3; nat 1 ]), "third") ];
  check_text_results ~relation:"Case_and_swapped_inequality_on_two_values"
    [ ("1 and 2", (fun () -> [ nat 1; nat 2 ]), "third") ];
  check_text_results ~relation:"Assertions_on_two_values"
    [ ("0 and 1", (fun () -> [ nat 0; nat 1 ]), "second") ];
  check_text_results ~relation:"Later_if"
    [ ("2 and 0", (fun () -> [ nat 2; nat 0 ]), "first") ];
  check_text_results ~relation:"Two_case_analyses"
    [
      ("2 and 1", (fun () -> [ nat 2; nat 1 ]), "second");
      ("2 and 3", (fun () -> [ nat 2; nat 3 ]), "fourth");
    ];
  check_text_results ~relation:"Shared_let"
    [
      ("2", (fun () -> [ nat 2 ]), "second");
      ("3", (fun () -> [ nat 3 ]), "third");
    ];
  check_text_results ~relation:"Let_past_let"
    [ ("2", (fun () -> [ nat 2 ]), "second") ];
  check_text_results ~relation:"Shared_call"
    [
      ("2", (fun () -> [ nat 2 ]), "second");
      ("3", (fun () -> [ nat 3 ]), "third");
    ];
  H.check spec ~name:"later iterated let does not capture a merged let"
    ~relation:"Rebound_iterated_let"
    ~args:(fun () -> [ nats [ 3 ] ])
    (H.returns (fun () -> [ nats [ 6; 9 ] ]));
  H.check spec
    ~name:"later iterated relation call does not capture a merged let"
    ~relation:"Rebound_iterated_call"
    ~args:(fun () -> [ nats [ 3 ] ])
    (H.returns (fun () -> [ nats [ 6; 9 ] ]));
  H.check spec ~name:"fresh binder name avoids names the merged block uses"
    ~relation:"Rebound_primed"
    ~args:(fun () -> [ nat 3 ])
    (H.returns (fun () -> [ nat 16 ]));
  H.check spec ~name:"calls on different inputs" ~relation:"Different_inputs"
    ~args:(fun () -> [ nat 7; nat 6 ])
    (H.returns (fun () -> [ nat 12 ]));
  H.check spec ~name:"iterated name that both rules share"
    ~relation:"Iterated_shared_name"
    ~args:(fun () -> [ nat_pairs [ (1, 2) ] ])
    (H.returns (fun () -> [ nat 1 ]));
  List.iter
    (fun relation ->
      List.iter
        (fun (m, expected) ->
          H.check spec
            ~name:(relation ^ " on 5 and " ^ string_of_int m)
            ~relation
            ~args:(fun () -> [ nat 5; nat m ])
            (H.returns (fun () -> [ nat expected ])))
        [ (0, 5); (1, 4) ])
    [ "Crossed_function"; "Crossed_nested_function"; "Crossed_relation" ];
  H.check spec ~name:"crossed name inside an iteration"
    ~relation:"Crossed_iterated"
    ~args:(fun () ->
      [
        V.list
          (Typ.tuple [ nat_pair_type; nat_pair_type ] $ Location.Unknown)
          [ V.tuple [ V.tuple [ nat 1; nat 0 ]; V.tuple [ nat 3; nat 4 ] ] ];
      ])
    (H.returns (fun () -> [ nat 2 ]));
  H.check spec ~name:"crossed name at two iteration dimensions"
    ~relation:"Crossed_dimensions"
    ~args:(fun () ->
      [
        V.list
          (Typ.tuple
             [ nat_pair_type; Typ.list nat_pair_type $ Location.Unknown ]
          $ Location.Unknown)
          [ V.tuple [ V.tuple [ nat 1; nat 0 ]; nat_pairs [ (5, 6) ] ] ];
      ])
    (H.returns (fun () -> [ nat 1 ]));
  H.check spec ~name:"name at two iteration dimensions"
    ~relation:"Iterated_name_dimensions"
    ~args:(fun () ->
      let nats_typ = Typ.list nat_type $ Location.Unknown in
      [
        V.list
          (Typ.tuple [ nat_type; nats_typ ] $ Location.Unknown)
          [ V.tuple [ nat 1; nats [ 2 ] ] ];
      ])
    (H.returns (fun () -> [ nat 2 ]));
  check_text_results ~relation:"Iterated_alias"
    [ ("[1]", (fun () -> [ nats [ 1 ] ]), "first") ];
  check_text_results ~relation:"Assertion_order"
    [ ("4", (fun () -> [ nat 4 ]), "second") ]
