open Core
open Core.Poly

exception Unimplemented

type ngram = string list
type ngram_map = (ngram, string list) Map.Poly.t
type word_distribution = float String.Map.t

let rec remove_last_impl1 (l : string list) : string list =
  match l with [] | [_] -> [] | head :: tail -> head :: remove_last_impl1 tail
;;

assert (remove_last_impl1 ["a"; "b"] = ["a"]);
;;

let remove_last_impl2 (l : string list) : string list =
  let length = List.length l in
  List.filteri l ~f:(fun i _ -> i < length - 1)
;;

assert (remove_last_impl2 ["a"; "b"] = ["a"])
;;

let compute_ngrams (l : string list) (n : int) : string list list =
  if n <= 0 then invalid_arg "compute_ngrams: nonpositive order";
  let _, windows = List.fold l ~init:([], []) ~f:(fun (window, windows) word ->
    let window = window @ [word] in
    let window = if List.length window > n then List.tl_exn window else window in
    (window, if List.length window = n then window :: windows else windows)) in
  List.rev windows
;;

assert (compute_ngrams ["a"; "b"; "c"] 2 = [["a"; "b"]; ["b"; "c"]]);
;;

let ngram_to_string ng =
  Printf.sprintf "[%s]" (String.concat ~sep:", " ng)
;;

let ngram_map_new () : ngram_map =
  Map.Poly.empty
;;

let ngram_map_add (map : ngram_map) (ngram : ngram) : ngram_map =
  match List.rev ngram with
  | [] -> invalid_arg "ngram_map_add: empty ngram"
  | suffix :: reversed_prefix ->
    let prefix = List.rev reversed_prefix in
    let previous = Option.value (Map.Poly.find map prefix) ~default:[] in
    Map.Poly.set map ~key:prefix ~data:(previous @ [suffix])
;;

let () =
  let map = ngram_map_new () in
  let map = ngram_map_add map ["a"; "b"] in
  (* Add your own tests here! *)
  ()
;;

let ngram_map_distribution (map : ngram_map) (ngram : ngram)
  : word_distribution option =
  Option.map (Map.Poly.find map ngram) ~f:(fun words ->
    let total = Float.of_int (List.length words) in
    let counts = List.fold words ~init:String.Map.empty ~f:(fun counts word ->
      Map.update counts word ~f:(fun old -> 1 + Option.value old ~default:0)) in
    Map.map counts ~f:(fun count -> Float.of_int count /. total))
;;

let distribution_to_string (dist : word_distribution) : string =
  Sexp.to_string_hum (String.Map.sexp_of_t Float.sexp_of_t dist)
;;

let sample_distribution (dist : word_distribution) : string =
  let choices = Map.to_alist dist in
  if List.is_empty choices then invalid_arg "sample_distribution: empty";
  let total = List.fold choices ~init:0. ~f:(fun total (_, weight) -> total +. weight) in
  if Float.(total <= 0.) then invalid_arg "sample_distribution: zero mass";
  let rec choose draw = function
    | [] -> failwith "sample_distribution: invalid weights"
    | [(word, _)] -> word
    | (word, weight) :: rest ->
      if Float.(draw < weight) then word else choose (draw -. weight) rest
  in choose (Random.float total) choices
;;

let rec sample_n (map : ngram_map) (ng : ngram) (n : int) : string list =
  if n <= 0 then []
  else if n <= List.length ng then List.take ng n
  else match ngram_map_distribution map ng with
    | None -> ng
    | Some distribution ->
      let word = sample_distribution distribution in
      let next = match ng with [] -> [] | _ :: rest -> rest @ [word] in
      match ng with
      | [] -> word :: sample_n map next (n - 1)
      | first :: _ -> first :: sample_n map next (n - 1)
;;
