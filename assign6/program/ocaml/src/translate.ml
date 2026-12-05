open Core

exception Unimplemented

let runtime_locals = ["s"; "s1"; "n1"; "s2"; "n2"; "s3"]

let rec translate_expr (e : Slang.expr) : Wasm.instr list =
  let open Wasm in
  match e with
  | Slang.String s ->
    let n : int = String.length s in
    let stores : instr list =
      String.to_list s
      |> List.mapi ~f:(fun (i : int) (c : char) ->
        [GetLocal "s"; Const i; Binop `Add;
         Const (Char.to_int c);
         Store])
      |> List.concat
    in
    [Const n; Call "alloc"; SetLocal "s"]
    @ stores @
    [GetLocal "s"; Const n]

  | Slang.Concat (e1, e2) ->
    translate_expr e1 @ translate_expr e2 @
    [SetLocal "n2"; SetLocal "s2"; SetLocal "n1"; SetLocal "s1";
     GetLocal "n1"; GetLocal "n2"; Binop `Add; Call "alloc"; SetLocal "s3";
     GetLocal "s1"; GetLocal "s3"; GetLocal "n1"; Call "memcpy";
     GetLocal "s2"; GetLocal "s3"; GetLocal "n1"; Binop `Add;
     GetLocal "n2"; Call "memcpy";
     GetLocal "s1"; Call "dealloc"; GetLocal "s2"; Call "dealloc";
     GetLocal "s3"; GetLocal "n1"; GetLocal "n2"; Binop `Add]

  | Slang.Call (x, es) ->
    (List.concat (List.map ~f:translate_expr es))
    @ [Call x; GetGlobal "length"]

  | Slang.Var x ->
    [GetLocal ("user_" ^ x); GetLocal ("length_" ^ x)]

let translate_stmt
      ((gen, locals) : (Wasm.instr list) * (string list))
      (stmt : Slang.stmt)
  : (Wasm.instr list) * (string list)
  =
  let open Slang in
  match stmt with
  | Assign (x, e) ->
    (gen @ (translate_expr e) @ [SetLocal ("length_" ^ x); SetLocal ("user_" ^ x)],
     ["user_" ^ x; "length_" ^ x] @ locals)
  | Return e ->
    (gen @ (translate_expr e) @ [SetGlobal "length"; Wasm.Return], locals)

let translate_func (f : Slang.func) : Wasm.func =
  let (body, locals) =
    List.fold ~init:([], runtime_locals) ~f:translate_stmt f.body
  in
  {name = f.name;
   params = List.map f.params ~f:(fun x -> ["user_" ^ x; "length_" ^ x]) |> List.concat;
   body; locals = List.dedup_and_sort ~compare:String.compare
     (List.filter locals ~f:(fun x -> not (List.mem
       (List.concat_map f.params ~f:(fun x -> ["user_" ^ x; "length_" ^ x])) x ~equal:String.equal)))}

let translate (p : Slang.prog) : Wasm.module_ =
  List.map ~f:translate_func p
