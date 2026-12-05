open Core
open Core.Poly
open Option.Monad_infix

exception Unimplemented

(* Set this to true to print out intermediate state between Karel steps *)
let debug = false

type cell =
  | Empty
  | Wall
  | Beeper

type grid = cell list list

type dir =
  | North
  | West
  | South
  | East

type pos = int * int

type state = {
  karel_pos : pos;
  karel_dir : dir;
  grid : grid;
}

let get_cell (grid : grid) ((i, j) : pos) : cell option =
  if i < 0 || j < 0 then None
  else (List.nth grid j) >>= fun l -> List.nth l i
;;

let set_cell (grid : grid) ((i, j) : pos) (cell : cell) : grid =
  List.mapi grid ~f:(fun j' l ->
    if j = j' then List.mapi l ~f:(fun i' c -> if i = i' then cell else c)
    else l)
;;

let state_to_string (state : state) : string =
  String.concat ~sep:"\n" (List.mapi state.grid ~f:(fun j row ->
    String.concat ~sep:" " (List.mapi row ~f:(fun i cell ->
      if state.karel_pos = (i, j) then "K"
      else match cell with Empty -> "." | Wall -> "x" | Beeper -> "B"))))
;;

let empty_grid (m : int) (n : int) : grid =
  List.map (List.range 0 m) ~f:(fun _ ->
    List.map (List.range 0 n) ~f:(fun _ -> Empty))
;;

type predicate =
  | FrontIs of cell
  | NoBeepersPresent
  | Facing of dir
  | Not of predicate

type instruction =
  | Move
  | TurnLeft
  | PickBeeper
  | PutBeeper
  | While of predicate * instruction list
  | If of predicate * instruction list * instruction list

let rec predicate_to_string (pred : predicate) : string =
  match pred with
  | FrontIs c ->
    let cellstr = match c with
      | Empty -> "Empty" | Beeper -> "Beeper" | Wall -> "Wall"
    in
    Printf.sprintf "FrontIs(%s)" cellstr
  | NoBeepersPresent -> "NoBeepersPresent"
  | Facing dir ->
    let dirstr = match dir with
      | North -> "North" | South -> "South" | East -> "East" | West -> "West"
    in
    Printf.sprintf "Facing(%s)" dirstr
  | Not pred' -> Printf.sprintf "Not(%s)" (predicate_to_string pred')

let rec instruction_to_string (instr : instruction) : string =
  match instr with
  | Move -> "Move"
  | TurnLeft -> "TurnLeft"
  | PickBeeper -> "PickBeeper"
  | PutBeeper -> "PutBeeper"
  | While (pred, instrs) ->
    Printf.sprintf "While(%s, [%s])"
      (predicate_to_string pred)
      (instruction_list_to_string instrs)
  | If (pred, then_, else_) ->
    Printf.sprintf "If(%s, [%s], [%s])"
      (predicate_to_string pred)
      (instruction_list_to_string then_)
      (instruction_list_to_string else_)
and instruction_list_to_string (instrs: instruction list) : string =
  String.concat ~sep:", " (List.map ~f:instruction_to_string instrs)


let front_position (state : state) : pos =
  let x, y = state.karel_pos in
  match state.karel_dir with
  | North -> x, y - 1 | South -> x, y + 1
  | East -> x + 1, y | West -> x - 1, y

let rec eval_pred (state : state) (pred : predicate) : bool =
  match pred with
  | FrontIs cell -> Option.value (get_cell state.grid (front_position state)) ~default:Wall = cell
  | NoBeepersPresent -> get_cell state.grid state.karel_pos <> Some Beeper
  | Facing direction -> state.karel_dir = direction
  | Not p -> not (eval_pred state p)


let rec step (state : state) (code : instruction) : state =
  match code with
  | Move -> if eval_pred state (FrontIs Wall) then state
            else {state with karel_pos = front_position state}
  | TurnLeft -> {state with karel_dir = (match state.karel_dir with
      North -> West | West -> South | South -> East | East -> North)}
  | PickBeeper -> if get_cell state.grid state.karel_pos = Some Beeper
      then {state with grid = set_cell state.grid state.karel_pos Empty} else state
  | PutBeeper -> if get_cell state.grid state.karel_pos = Some Empty
      then {state with grid = set_cell state.grid state.karel_pos Beeper} else state
  | If (predicate, yes, no) -> step_list state (if eval_pred state predicate then yes else no)
  | While (predicate, body) ->
      if eval_pred state predicate then step (step_list state body) code else state

and step_list (state : state) (instrs : instruction list) : state =
  List.fold instrs ~init:state ~f:(fun state instr ->
    if debug then
       (Printf.printf "Executing instruction %s...\n"
          (instruction_to_string instr);
        let state' = step state instr in
        Printf.printf "Executed instruction %s. New state:\n%s\n"
          (instruction_to_string instr)
          (state_to_string state');
        state')
     else
       step state instr)

;;

let checkers_algo : instruction list =
  let right = [TurnLeft; TurnLeft; TurnLeft] in
  let shift_row place =
    let east_turn = right in
    let west_turn = [TurnLeft] in
    let shift turn = turn @ [If (Not (FrontIs Wall), [Move] @ place @ turn, [])] in
    [If (Facing East, shift east_turn, shift west_turn)] in
  [PutBeeper;
   While (Not (Facing South), [
     While (Not (FrontIs Wall), [If (NoBeepersPresent, [Move; PutBeeper], [Move])]);
     If (NoBeepersPresent, shift_row [PutBeeper], shift_row [])
   ])]
