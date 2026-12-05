open Core
open Result.Monad_infix

type expr =
  | String of string
  | Concat of expr * expr
  | Var of string
  | Call of string * expr list

type stmt =
  | Assign of string * expr
  | Return of expr

type func = {name: string; params: string list; body: stmt list}

type prog = func list

let rec typecheck_expr fn_map var_set e =
  let tc = typecheck_expr fn_map in
  match e with
  | String _ -> Ok var_set
  | Var x -> if Set.mem var_set x then Ok (Set.remove var_set x)
    else Error ("Variable is undefined or moved: " ^ x)
  | Concat (a,b) -> tc var_set a >>= fun remaining -> tc remaining b
  | Call (name,args) ->
    (match Map.find fn_map name with
     | None -> Error ("Undefined function: " ^ name)
     | Some params when List.length params <> List.length args -> Error "Wrong arity"
     | Some _ -> List.fold args ~init:(Ok var_set)
       ~f:(fun acc arg -> acc >>= fun remaining -> tc remaining arg))

let typecheck_func fn_map f =
  if Set.length (String.Set.of_list f.params) <> List.length f.params
  then Error "Duplicate parameter" else
  let rec statements remaining = function
    | [] -> Error "Missing return"
    | Return e :: [] -> typecheck_expr fn_map remaining e >>= fun unused ->
      if Set.is_empty unused then Ok () else Error "Unused linear variable"
    | Return _ :: _ -> Error "Unreachable statement after return"
    | Assign (x,e) :: rest -> typecheck_expr fn_map remaining e >>= fun unused ->
      if Set.mem unused x then Error "Assignment overwrites an unconsumed value"
      else statements (Set.add unused x) rest
  in statements (String.Set.of_list f.params) f.body

let typecheck p =
  match String.Map.of_alist (List.map p ~f:(fun f -> f.name,f.params)) with
  | `Duplicate_key _ -> Error "Duplicate function"
  | `Ok fn_map -> List.fold p ~init:(Ok ())
    ~f:(fun acc f -> acc >>= fun () -> typecheck_func fn_map f)
