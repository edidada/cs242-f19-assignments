open Core
open Core.Poly
open Ngram_impl
let () =
  for length = 1 to 30 do
    let words = List.init length ~f:(fun i -> Int.to_string (i mod 4)) in
    assert (remove_last_impl1 words = List.take words (length-1));
    assert (remove_last_impl2 words = List.take words (length-1));
    for n = 1 to length do
      let expected = List.init (length-n+1) ~f:(fun i -> List.take (List.drop words i) n) in
      assert (compute_ngrams words n = expected);
      let map = List.fold expected ~init:(ngram_map_new ()) ~f:ngram_map_add in
      Map.iteri map ~f:(fun ~key ~data ->
        let expected_words = List.filter_map expected ~f:(fun window ->
          if List.take window (n-1) = key then List.last window else None) in
        assert (data = expected_words);
        let distribution = Option.value_exn (ngram_map_distribution map key) in
        Map.iteri distribution ~f:(fun ~key:word ~data:probability ->
          let count = List.count data ~f:(String.equal word) in
          assert (Float.(abs (probability -. Float.of_int count /. Float.of_int (List.length data)) < 1e-12))));
    done
  done;
  assert (remove_last_impl1 [] = [] && remove_last_impl2 [] = []);
  assert (ngram_map_distribution (ngram_map_new ()) ["missing"] = None);
  Random.init 242;
  let distribution = String.Map.of_alist_exn ["a",0.25;"b",0.75] in
  let count = ref 0 in
  for _ = 1 to 20000 do if String.equal (sample_distribution distribution) "a" then incr count done;
  assert (!count > 4500 && !count < 5500);
  let map = List.fold [["a";"b"];["b";"a"]] ~init:(ngram_map_new ()) ~f:ngram_map_add in
  assert (sample_n map ["a"] 10 = ["a";"b";"a";"b";"a";"b";"a";"b";"a";"b"]);
  assert (sample_n map ["a"] 0 = []);
  assert (sample_n map ["x"] 10 = ["x"]);
  let map = ngram_map_add (ngram_map_new ()) ["a";"b"] in
  assert (sample_n map ["a"] 10 = ["a";"b"]);
  let unigram = ngram_map_add (ngram_map_new ()) ["a"] in
  assert (sample_n unigram [] 3 = ["a";"a";"a"]);
  print_endline "PASS 465 rolling-window cases, map frequencies, 20000 seeded samples and sequence bounds"

open Karel_impl
let () =
  for height = 2 to 25 do
    for width = 2 to 25 do
      let original = {karel_pos=(0,0);karel_dir=East;grid=empty_grid height width} in
      let final = step_list original checkers_algo in
      List.iteri final.grid ~f:(fun y row -> List.iteri row ~f:(fun x cell ->
        assert (cell = if (x+y) mod 2 = 0 then Beeper else Empty)));
      assert (get_cell original.grid (0,0) = Some Empty);
      let x,y = final.karel_pos in assert (x>=0 && y>=0 && x<width && y<height)
    done
  done;
  let sample={karel_pos=(0,1);karel_dir=North;grid=[[Empty;Empty;Wall];[Empty;Wall;Wall];[Empty;Beeper;Empty]]} in
  assert (String.equal (state_to_string sample) ". . x\nK x x\n. B .");
  assert (get_cell sample.grid (-1,0) = None);
  assert (get_cell sample.grid (0,-1) = None);
  let edge={sample with karel_pos=(0,0)} in
  assert (eval_pred edge (FrontIs Wall)); assert (step edge Move = edge);
  let left=step edge TurnLeft in assert (left.karel_dir=West && step left Move=left);
  let put=step edge PutBeeper in assert (get_cell put.grid (0,0)=Some Beeper);
  assert (step put PutBeeper=put && step put PickBeeper=edge && step edge PickBeeper=edge);
  assert (not (eval_pred put NoBeepersPresent));
  assert (step edge (If(Facing North,[TurnLeft],[Move]))=left);
  let turned=step edge (While(Not(Facing East),[TurnLeft])) in assert (turned.karel_dir=East);
  print_endline "PASS 576 checkerboards, movement/wall/boundary/predicate/beeper/control-flow and rendering"
