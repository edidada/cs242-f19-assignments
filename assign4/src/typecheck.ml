open Runtime_flags
open Core
open Core.Poly
open Result.Monad_infix
open Ast

exception Unimplemented

let rec typecheck_expr (ctx : Type.t String.Map.t) (e : Expr.t)
  : (Type.t, string) Result.t =
  match e with
  | Expr.Num _ -> Ok Type.Num

  | Expr.Binop {left; right; _} ->
    typecheck_expr ctx left >>= fun tau_left ->
    typecheck_expr ctx right >>= fun tau_right ->
    (match (tau_left, tau_right) with
     | (Type.Num, Type.Num) -> Ok Type.Num
     | _ -> Error (
       Printf.sprintf
         "Binary operands have incompatible types: (%s : %s) and (%s : %s)"
         (Expr.to_string left) (Type.to_string tau_left)
         (Expr.to_string right) (Type.to_string tau_right)))

  | Expr.True | Expr.False -> Ok Type.Bool
  | Expr.Unit -> Ok Type.Unit
  | Expr.Var name -> (match Map.find ctx name with
      Some tau -> Ok tau | None -> Error ("Unbound variable: " ^ name))
  | Expr.Relop {left;right;_} ->
      check ctx left Type.Num >>= fun () -> check ctx right Type.Num >>= fun () -> Ok Type.Bool
  | Expr.And {left;right} | Expr.Or {left;right} ->
      check ctx left Type.Bool >>= fun () -> check ctx right Type.Bool >>= fun () -> Ok Type.Bool
  | Expr.If {cond;then_;else_} ->
      check ctx cond Type.Bool >>= fun () ->
      typecheck_expr ctx then_ >>= fun tau -> check ctx else_ tau >>= fun () -> Ok tau
  | Expr.Lam {x;tau;e} ->
      typecheck_expr (Map.set ctx ~key:x ~data:tau) e >>= fun ret -> Ok (Type.Fn {arg=tau;ret})
  | Expr.App {lam;arg} ->
      typecheck_expr ctx lam >>= (function
        | Type.Fn {arg=expected;ret} -> check ctx arg expected >>= fun () -> Ok ret
        | tau -> Error ("Expected function, got " ^ Type.to_string tau))
  | Expr.Pair {left;right} ->
      typecheck_expr ctx left >>= fun left -> typecheck_expr ctx right >>= fun right ->
      Ok (Type.Product {left;right})
  | Expr.Project {e;d} ->
      typecheck_expr ctx e >>= (function
        | Type.Product {left;right} -> Ok (match d with Expr.Left -> left | Expr.Right -> right)
        | tau -> Error ("Expected product, got " ^ Type.to_string tau))
  | Expr.Inject {e;d;tau} -> (match tau with
      | Type.Sum {left;right} ->
          check ctx e (match d with Expr.Left -> left | Expr.Right -> right) >>= fun () -> Ok tau
      | _ -> Error "Injection annotation must be a sum type")
  | Expr.Case {e;xleft;eleft;xright;eright} ->
      typecheck_expr ctx e >>= (function
        | Type.Sum {left;right} ->
            typecheck_expr (Map.set ctx ~key:xleft ~data:left) eleft >>= fun tau ->
            check (Map.set ctx ~key:xright ~data:right) eright tau >>= fun () -> Ok tau
        | tau -> Error ("Expected sum, got " ^ Type.to_string tau))
  | Expr.Fix {x;tau;e} -> check (Map.set ctx ~key:x ~data:tau) e tau >>= fun () -> Ok tau
  | Expr.TyLam {a;e} -> typecheck_expr ctx e >>= fun tau -> Ok (Type.Forall {a;tau})
  | Expr.TyApp {e;tau} ->
      typecheck_expr ctx e >>= (function
        | Type.Forall {a;tau=body} -> Ok (Ast_util.Type.substitute a tau body)
        | tau -> Error ("Expected universal type, got " ^ Type.to_string tau))
  | Expr.Fold_ {e;tau} -> (match tau with
      | Type.Rec {a;tau=body} -> check ctx e (Ast_util.Type.substitute a tau body) >>= fun () -> Ok tau
      | _ -> Error "Fold annotation must be a recursive type")
  | Expr.Unfold e -> typecheck_expr ctx e >>= (function
      | Type.Rec {a;tau=body} as recursive -> Ok (Ast_util.Type.substitute a recursive body)
      | tau -> Error ("Expected recursive type, got " ^ Type.to_string tau))
  | Expr.Export {e;tau_adt;tau_mod} -> (match tau_mod with
      | Type.Exists {a;tau=body} -> check ctx e (Ast_util.Type.substitute a tau_adt body) >>= fun () -> Ok tau_mod
      | _ -> Error "Export annotation must be an existential type")
  | Expr.Import {x;a;e_mod;e_body} -> typecheck_expr ctx e_mod >>= (function
      | Type.Exists {a=bound;tau=body} ->
          let tau=Ast_util.Type.substitute bound (Type.Var a) body in
          typecheck_expr (Map.set ctx ~key:x ~data:tau) e_body
      | tau -> Error ("Expected existential type, got " ^ Type.to_string tau))

and check ctx e expected =
  typecheck_expr ctx e >>= fun actual ->
  if Ast_util.Type.aequiv actual expected then Ok ()
  else Error (Printf.sprintf "Type mismatch: expected %s, got %s"
    (Type.to_string expected) (Type.to_string actual))


let typecheck t = typecheck_expr String.Map.empty t

let inline_tests () =
  let p_ex = Parser.parse_expr_exn in
  let p_ty = Parser.parse_type_exn in
  let e1 = p_ex "fun (x : num) -> x" in
  assert (typecheck e1 = Ok(p_ty "num -> num"));

  let e2 = p_ex "fun (x : num) -> y" in
  assert (Result.is_error (typecheck e2));

  let t3 = p_ex "(fun (x : num) -> x) 3"in
  assert (typecheck t3 = Ok(p_ty "num"));

  let t4 = p_ex "((fun (x : num) -> x) 3) 3" in
  assert (Result.is_error (typecheck t4));

  let t5 = p_ex "0 + (fun (x : num) -> x)" in
  assert (Result.is_error (typecheck t5))

(* Uncomment the line below when you want to run the inline tests. *)
let () = inline_tests ()
