open Runtime_flags
open Core
open Core.Poly
open Ast

type outcome =
  | Step of Expr.t
  | Val

exception RuntimeError of string

let rec trystep (e : Expr.t) : outcome =
  match e with
  | (Expr.Lam _ | Expr.Num _ | Expr.True | Expr.False | Expr.Pair _ | Expr.Unit
    | Expr.Inject _ | Expr.TyLam _ | Expr.Export _ | Expr.Fold_ _) -> Val

  | Expr.Binop {binop; left; right} ->
    (left, fun left' -> Expr.Binop {left = left'; binop; right;}) |-> fun () ->
    (right, (fun right' -> Expr.Binop {right = right'; binop; left})) |-> fun () ->
    let (Expr.Num n1, Expr.Num n2) = (left, right) in
    let f = match binop with
      | Expr.Add -> (+)
      | Expr.Sub -> (-)
      | Expr.Mul -> ( * )
      | Expr.Div -> (/)
    in
    Step (Expr.Num (f n1 n2) )

  | Expr.If {cond;then_;else_} ->
      (cond,fun cond -> Expr.If {cond;then_;else_}) |-> fun () ->
      Step (match cond with Expr.True -> then_ | Expr.False -> else_ | _ -> raise (RuntimeError "nonboolean condition"))
  | Expr.Relop {relop;left;right} ->
      (left,fun left -> Expr.Relop {relop;left;right}) |-> fun () ->
      (right,fun right -> Expr.Relop {relop;left;right}) |-> fun () ->
      let Expr.Num a,Expr.Num b=left,right in
      let result=match relop with Expr.Lt -> a<b | Expr.Gt -> a>b | Expr.Eq -> a=b in
      Step (if result then Expr.True else Expr.False)
  | Expr.And {left;right} ->
      (left,fun left -> Expr.And {left;right}) |-> fun () ->
      (right,fun right -> Expr.And {left;right}) |-> fun () ->
      Step (if left=Expr.True && right=Expr.True then Expr.True else Expr.False)
  | Expr.Or {left;right} ->
      (left,fun left -> Expr.Or {left;right}) |-> fun () ->
      (right,fun right -> Expr.Or {left;right}) |-> fun () ->
      Step (if left=Expr.True || right=Expr.True then Expr.True else Expr.False)
  | Expr.App {lam;arg} ->
      (lam,fun lam -> Expr.App {lam;arg}) |-> fun () ->
      let Expr.Lam {x;e;_}=lam in Step (Ast_util.Expr.substitute x arg e)
  | Expr.Project {e;d} ->
      (e,fun e -> Expr.Project {e;d}) |-> fun () ->
      let Expr.Pair {left;right}=e in Step (match d with Expr.Left -> left | Expr.Right -> right)
  | Expr.Case {e;xleft;eleft;xright;eright} ->
      (e,fun e -> Expr.Case {e;xleft;eleft;xright;eright}) |-> fun () ->
      let Expr.Inject {e=argument;d;_}=e in
      Step (match d with Expr.Left -> Ast_util.Expr.substitute xleft argument eleft
        | Expr.Right -> Ast_util.Expr.substitute xright argument eright)
  | Expr.Fix {x;e=body;_} -> Step (Ast_util.Expr.substitute x e body)
  | Expr.TyApp {e;tau} ->
      (e,fun e -> Expr.TyApp {e;tau}) |-> fun () ->
      let Expr.TyLam {e=body;_}=e in Step body
  | Expr.Unfold e ->
      (e,fun e -> Expr.Unfold e) |-> fun () ->
      let Expr.Fold_ {e=body;_}=e in Step body
  | Expr.Import {x;a;e_mod;e_body} ->
      (e_mod,fun e_mod -> Expr.Import {x;a;e_mod;e_body}) |-> fun () ->
      let Expr.Export {e=body;_}=e_mod in Step (Ast_util.Expr.substitute x body e_body)


  | _ -> raise (RuntimeError (
    Printf.sprintf "Reached a stuck state at expression: %s" (Expr.to_string e)))

and (|->) ((e, hole) : Expr.t * (Expr.t -> Expr.t)) (next : unit -> outcome)
  : outcome =
  match trystep e with Step e' -> Step (hole e') | Val -> next ()

let rec eval e =
  match trystep e with
  | Step e' ->
    (if extra_verbose () then
       Printf.printf "Stepped:\n%s\n|->\n%s\n\n"
         (Expr.to_string e) (Expr.to_string e'));
    eval e'
  | Val -> Ok e

let inline_tests () =
  let p = Parser.parse_expr_exn in
  let e1 = p "2 + 3" in
  assert (trystep e1 = Step(Expr.Num 5));

  let e2 = p "(fun (x : num) -> x) 3" in
  assert (trystep e2 = Step(Expr.Num 3))

(* Uncomment the line below when you want to run the inline tests. *)
let () = inline_tests ()
