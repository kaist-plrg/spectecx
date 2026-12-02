include Types

let as_premise_opt (instr : instr) =
  match instr.note with
  | Premise prem -> Some prem
  | Sidecondition _ | Input_sidecondition -> None

let is_synthesized instr = Option.is_none (as_premise_opt instr)

module Free = Free
module Print = Print
