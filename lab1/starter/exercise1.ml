open Core
open Core.Poly (* Preserve the original polymorphic assertion expressions. *)

let rec gcd (m : int) (n : int) : int =
  if n = 0 then abs m else gcd n (m mod n)

let fizz_buzz (n : int) : unit =
  let rec loop (i : int) : unit =
    if i < n then begin
      if i mod 15 = 0 then print_endline "fizzbuzz"
      else if i mod 3 = 0 then print_endline "fizz"
      else if i mod 5 = 0 then print_endline "buzz";
      loop (i + 1)
    end
  in loop 0

let read_line () : string =
  match In_channel.input_line In_channel.stdin with
  | Some s -> s
  | None -> raise End_of_file

let rec read_password (password : string) : unit =
  if not (String.equal (read_line ()) password) then read_password password

let substring_match (pattern : string) (source : string) : int option =
  let length = String.length pattern in
  let rec search (i : int) : int option =
    if i + length > String.length source then None
    else if String.equal (String.sub source ~pos:i ~len:length) pattern then Some i
    else search (i + 1)
  in search 0

let main () =
  assert (gcd 5 2 = 1);
  assert (gcd 10 2 = 2);
  assert (gcd 48 18 = 6);

  assert (substring_match "foo" "foobar" = Some 0);
  assert (substring_match "foo" "barfoo" = Some 3);
  assert (substring_match "z" "foobar" = None)

let () = main ()
