let () =
  match Sys.argv.(1) with
  | "fizz" -> Exercise1.fizz_buzz (int_of_string Sys.argv.(2))
  | "password" -> Exercise1.read_password "password"; print_endline "accepted"
  | _ -> failwith "unknown mode"
