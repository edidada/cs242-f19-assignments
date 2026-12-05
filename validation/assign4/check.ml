open Core
open Core.Poly
open Ast
let () =
  let ty=Parser.parse_type_exn and ex=Parser.parse_expr_exn in
  let equiv=Ast_util.Type.aequiv and eequiv=Ast_util.Expr.aequiv in
  assert (equiv (ty "forall a. a -> a") (ty "forall b. b -> b"));
  assert (not (equiv (ty "forall a. forall b. a") (ty "forall a. forall b. b")));
  let collision=Ast_util.Type.substitute "x" (Type.Var "a'") (ty "forall a. x") in
  assert (equiv collision (Type.Forall {a="b";tau=Type.Var "a'"}));
  assert (not (equiv collision (ty "forall a. a")));
  let capture=Ast_util.Expr.substitute "y" (Expr.Var "x'") (ex "fun (x : num) -> y") in
  assert (eequiv capture (Expr.Lam {x="z";tau=Type.Num;e=Expr.Var "x'"}));
  assert (not (eequiv capture (ex "fun (z : num) -> z")));
  let nested=ex "fun (x : num) -> fun (x : num) -> x" in
  assert (eequiv nested (ex "fun (a : num) -> fun (b : num) -> b"));
  assert (not (eequiv nested (ex "fun (a : num) -> fun (b : num) -> a")));
  let rejects=["true + 1";"1 2";"if 1 then 2 else 3";"if true then 1 else false";
    "1.L";"inj true = L as num + bool";"unfold 1";"1[num]";
    "fold 1 as num";"export 1 without num as num";"free";
    "letrec f : num = true in f"] in
  List.iter rejects ~f:(fun source -> assert (Result.is_error (Typecheck.typecheck (ex source))));
  let lazy_cases=["(fun (x : num) -> 7) (1 / 0)",7;
    "(3, 1 / 0).L",3;
    "case (inj (1 / 0) = L as num + num) { L(x) -> 4 | R(y) -> 5 }",4] in
  List.iter lazy_cases ~f:(fun (source,expected) ->
    let e=ex source in assert (Result.is_ok (Typecheck.typecheck e));
    match Interpreter.eval e with Ok (Expr.Num n) -> assert (n=expected) | _ -> assert false);
  for a = 0 to 12 do
    for b = 0 to 12 do
      let source=Printf.sprintf "(fun (x : num) -> x + %d) %d" b a in
      match Interpreter.eval (ex source) with Ok (Expr.Num n) -> assert (n=a+b) | _ -> assert false
    done
  done;
  (* Both boolean operands are strict under the published small-step rules. *)
  let strict=ex "false && (1 / 0 = 0)" in
  let raised=try ignore (Interpreter.eval strict);false with Division_by_zero -> true in
  assert raised;
  print_endline "PASS capture avoidance, shadowing, alpha equivalence, 12 type rejections, lazy constructors, strict booleans and 169 arithmetic cases"
