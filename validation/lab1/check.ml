open Core
open Exercise1
open Exercise2
let () =
  for a = 0 to 100 do
    for b = 0 to 100 do
      let expected = ref 0 in
      for d = 1 to max a b do
        if a mod d = 0 && b mod d = 0 then expected := d
      done;
      assert (gcd a b = !expected)
    done
  done;
  let words = [""; "a"; "b"; "aa"; "ab"; "ba"; "bb"; "aaa"; "aab"; "aba"; "abb"; "baa"; "bab"; "bba"; "bbb"] in
  List.iter words ~f:(fun source -> List.iter words ~f:(fun pattern ->
    let expected = ref None in
    for i = String.length source downto 0 do
      if i + String.length pattern <= String.length source
         && String.equal (String.sub source ~pos:i ~len:(String.length pattern)) pattern
      then expected := Some i
    done;
    assert (Poly.equal (substring_match pattern source) !expected)));
  assert (Poly.equal (just_temp []) []);
  assert (Poly.equal (weather_histogram []) []);
  assert (Float.equal (average_temp [{weather=Sunny;temperature=(-10.);humidity=0.}]) (-10.));
  let rejected = try ignore (average_temp []); false with Invalid_argument _ -> true in
  assert rejected;
  let forecasts = List.init 101 ~f:(fun i ->
    {weather=(if i mod 3 = 0 then Sunny else if i mod 3 = 1 then Cloudy else Rainy 0.7);
     temperature=Float.of_int (i-50);humidity=0.5}) in
  assert (Float.equal (average_temp forecasts) 0.);
  assert (List.length (just_temp forecasts) = 101);
  assert (List.length (humid_rainy_days forecasts) = 33);
  assert (List.fold (weather_histogram forecasts) ~init:0 ~f:(fun sum (_, n) -> sum+n) = 101);
  print_endline "PASS 10201 GCD pairs, 225 substring cases, forecast boundaries"
