open Core
open Core.Poly (* Preserve the original polymorphic assertion expressions. *)

exception Unimplemented

type weather_type = Sunny | Cloudy | Rainy of float
type forecast = {
  weather: weather_type;
  temperature: float;
  humidity: float;
}

let rec just_temp (l : forecast list) : float list =
  match l with [] -> [] | f :: rest -> f.temperature :: just_temp rest

let average_temp (l : forecast list) : float =
  if List.is_empty l then invalid_arg "average_temp: empty forecast"
  else List.fold l ~init:0. ~f:(fun total f -> total +. f.temperature)
       /. Float.of_int (List.length l)

let humid_rainy_days (l : forecast list) : forecast list =
  List.filter l ~f:(fun f -> match f.weather with
    | Rainy probability -> Float.(probability >= 0.7 && f.humidity >= 0.5)
    | _ -> false)

let weather_histogram (l : forecast list) : (weather_type * int) list =
  let counts = List.fold l ~init:[] ~f:(fun counts f ->
    let previous = List.Assoc.find counts ~equal:Poly.equal f.weather in
    List.Assoc.add counts ~equal:Poly.equal f.weather
      (1 + Option.value previous ~default:0)) in
  List.sort counts ~compare:(fun (a, _) (b, _) ->
    match a, b with
    | Rainy x, Rainy y -> Float.compare x y
    | Rainy _, _ -> -1 | _, Rainy _ -> 1
    | Cloudy, Sunny -> -1 | Sunny, Cloudy -> 1 | _ -> 0)

let main () =
  let example_forecasts = [
    {weather = Sunny; temperature = 70.; humidity = 0.0};
    {weather = Cloudy; temperature = 62.; humidity = 0.3};
    {weather = Rainy 0.7; temperature = 55.; humidity = 0.5};
    {weather = Cloudy; temperature = 68.; humidity = 0.1};
    {weather = Rainy 0.4; temperature = 52.; humidity = 0.8};
    {weather = Rainy 0.7; temperature = 59.; humidity = 0.2};
  ] in

  assert (just_temp example_forecasts = [70.; 62.; 55.; 68.; 52.; 59.]);

  assert (average_temp example_forecasts = 61.);

  assert (humid_rainy_days example_forecasts = [
    {weather = Rainy 0.7; temperature = 55.; humidity = 0.5}]);

  assert (weather_histogram example_forecasts = [
    (Rainy 0.4, 1);
    (Rainy 0.7, 2);
    (Cloudy, 2);
    (Sunny, 1);
  ])

let () = main ()
