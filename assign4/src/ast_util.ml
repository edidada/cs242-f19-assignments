open Core
open Core.Poly

(* Freshness is checked against all names in the input and replacement terms. *)
let unused used name =
  let rec search candidate =
    if Set.mem !used candidate then search (candidate ^ "'")
    else (used := Set.add !used candidate; candidate)
  in search (name ^ "'")

let enter depth name = Map.set (Map.map depth ~f:((+) 1)) ~key:name ~data:0
let index depth name = Option.value_map (Map.find depth name) ~default:name ~f:Int.to_string

module Type = struct
  open Ast.Type

  let rec names tau =
    match tau with
    | Num | Bool | Unit -> String.Set.empty
    | Var x -> String.Set.singleton x
    | Fn {arg;ret} -> Set.union (names arg) (names ret)
    | Product {left;right} | Sum {left;right} -> Set.union (names left) (names right)
    | Rec {a;tau} | Forall {a;tau} | Exists {a;tau} -> Set.add (names tau) a

  let map_children recurse binder tau =
    match tau with
    | Num | Bool | Unit | Var _ -> tau
    | Fn {arg;ret} -> Fn {arg=recurse arg;ret=recurse ret}
    | Product {left;right} -> Product {left=recurse left;right=recurse right}
    | Sum {left;right} -> Sum {left=recurse left;right=recurse right}
    | Rec {a;tau} -> let a,tau=binder a tau in Rec {a;tau}
    | Forall {a;tau} -> let a,tau=binder a tau in Forall {a;tau}
    | Exists {a;tau} -> let a,tau=binder a tau in Exists {a;tau}

  let substitute_map rename tau =
    let used = ref (Map.fold rename ~init:(names tau) ~f:(fun ~key ~data set ->
      Set.add (Set.union set (names data)) key)) in
    let rec walk rename tau =
      match tau with
      | Var x -> Option.value (Map.find rename x) ~default:tau
      | _ -> map_children (walk rename) (fun a body ->
          let fresh=unused used a in fresh, walk (Map.set rename ~key:a ~data:(Var fresh)) body) tau
    in walk rename tau

  let substitute x replacement tau = substitute_map (String.Map.singleton x replacement) tau

  let to_debruijn tau =
    let rec walk depth tau =
      match tau with
      | Var x -> Var (index depth x)
      | _ -> map_children (walk depth) (fun a body -> "_", walk (enter depth a) body) tau
    in walk String.Map.empty tau

  let rec aequiv (tau1 : t) (tau2 : t) : bool =
    let rec aux (tau1 : t) (tau2 : t) : bool =
      match (tau1, tau2) with
      | (Num, Num) -> true
      | (Bool, Bool) | (Unit, Unit) -> true
      | (Var x, Var y) -> x = y
      | (Fn x, Fn y) -> aux x.arg y.arg && aux x.ret y.ret
      | (Sum x, Sum y) -> aux x.left y.left && aux x.right y.right
      | (Product x, Product y) -> aux x.left y.left && aux x.right y.right
      | (Rec x, Rec y) -> aux x.tau y.tau
      | (Forall x, Forall y) -> aux x.tau y.tau
      | (Exists x, Exists y) -> aux x.tau y.tau
      | _ -> false
    in
    aux (to_debruijn tau1) (to_debruijn tau2)

  let inline_tests () =
    let p = Parser.parse_type_exn in

    assert (
      aequiv
        (substitute "a" (p "num") (p "forall b . a"))
        (p "forall a . num"));
    assert (
      aequiv
        (substitute "a" (p "b") (p "forall b . a"))
        (p "forall c . b"));
    assert (
      not (aequiv
        (substitute "a" (p "b") (p "forall b . a"))
        (p "forall b . b")));
    assert (
      aequiv
        (substitute "a" (p "b") (p "forall b . forall b . a"))
        (p "forall q . forall c . b"));
    assert (
      not (aequiv
        (substitute "a" (p "b") (p "forall b . forall b . a"))
        (p "forall a . forall b . a")));

    assert (aequiv (p "forall a . a") (p "forall b . b"));
    assert (not (aequiv (p "forall a . a") (p "forall b . num")));
    assert (aequiv
              (p "forall a . forall b . a -> b")
              (p "forall x . forall y . x -> y"))

  (* Uncomment the line below when you want to run the inline tests. *)
  let () = inline_tests ()
end

module Expr = struct
  open Ast.Expr

  let rec names e =
    match e with
    | Var x -> String.Set.singleton x
    | Num _ | True | False | Unit -> String.Set.empty
    | Binop {left;right;_} | Relop {left;right;_} | And {left;right} | Or {left;right}
    | Pair {left;right} -> Set.union (names left) (names right)
    | App {lam;arg} -> Set.union (names lam) (names arg)
    | If {cond;then_;else_} -> Set.union (names cond) (Set.union (names then_) (names else_))
    | Lam {x;e;_} | Fix {x;e;_} -> Set.add (names e) x
    | Case {e;xleft;eleft;xright;eright} ->
      Set.union (names e) (Set.union (Set.add (names eleft) xleft) (Set.add (names eright) xright))
    | Import {x;e_mod;e_body;_} -> Set.union (names e_mod) (Set.add (names e_body) x)
    | Project {e;_} | Inject {e;_} | TyLam {e;_} | TyApp {e;_} | Fold_ {e;_} | Export {e;_}
    | Unfold e -> names e

  let map_children recurse binder e =
    match e with
    | Num _ | True | False | Unit | Var _ -> e
    | Binop {binop;left;right} -> Binop {binop;left=recurse left;right=recurse right}
    | Relop {relop;left;right} -> Relop {relop;left=recurse left;right=recurse right}
    | And {left;right} -> And {left=recurse left;right=recurse right}
    | Or {left;right} -> Or {left=recurse left;right=recurse right}
    | Pair {left;right} -> Pair {left=recurse left;right=recurse right}
    | App {lam;arg} -> App {lam=recurse lam;arg=recurse arg}
    | If {cond;then_;else_} -> If {cond=recurse cond;then_=recurse then_;else_=recurse else_}
    | Lam {x;tau;e} -> let x,e=binder x e in Lam {x;tau;e}
    | Fix {x;tau;e} -> let x,e=binder x e in Fix {x;tau;e}
    | Case {e;xleft;eleft;xright;eright} ->
      let xleft,eleft=binder xleft eleft in let xright,eright=binder xright eright in
      Case {e=recurse e;xleft;eleft;xright;eright}
    | Import {x;a;e_mod;e_body} -> let x,e_body=binder x e_body in
      Import {x;a;e_mod=recurse e_mod;e_body}
    | Project {e;d} -> Project {e=recurse e;d}
    | Inject {e;d;tau} -> Inject {e=recurse e;d;tau}
    | TyLam {a;e} -> TyLam {a;e=recurse e}
    | TyApp {e;tau} -> TyApp {e=recurse e;tau}
    | Fold_ {e;tau} -> Fold_ {e=recurse e;tau}
    | Unfold e -> Unfold (recurse e)
    | Export {e;tau_adt;tau_mod} -> Export {e=recurse e;tau_adt;tau_mod}

  let substitute_map rename e =
    let used=ref (Map.fold rename ~init:(names e) ~f:(fun ~key ~data set ->
      Set.add (Set.union set (names data)) key)) in
    let rec walk rename e =
      match e with
      | Var x -> Option.value (Map.find rename x) ~default:e
      | _ -> map_children (walk rename) (fun x body ->
        let fresh=unused used x in fresh,walk (Map.set rename ~key:x ~data:(Var fresh)) body) e
    in walk rename e

  let substitute x replacement e = substitute_map (String.Map.singleton x replacement) e

  let to_debruijn e =
    let erased=Ast.Type.Var "_" in
    let rec walk depth e =
      match e with
      | Var x -> Var (index depth x)
      | _ ->
        let mapped=map_children (walk depth) (fun x body -> "_",walk (enter depth x) body) e in
        match mapped with
        | Lam {x;e;_} -> Lam {x;e;tau=erased}
        | Fix {x;e;_} -> Fix {x;e;tau=erased}
        | Inject {e;d;_} -> Inject {e;d;tau=erased}
        | TyLam {e;_} -> TyLam {a="_";e}
        | TyApp {e;_} -> TyApp {e;tau=erased}
        | Fold_ {e;_} -> Fold_ {e;tau=erased}
        | Export {e;_} -> Export {e;tau_adt=erased;tau_mod=erased}
        | Import {x;e_mod;e_body;_} -> Import {x;a="_";e_mod;e_body}
        | _ -> mapped
    in walk String.Map.empty e

  let aequiv (e1 : t) (e2 : t) : bool =
    let rec aux (e1 : t) (e2 : t) : bool =
      match (e1, e2) with
      | (Num n1, Num n2) -> n1 = n2
      | (Var x, Var y) -> x = y
      | (Binop l, Binop r) ->
        l.binop = r.binop && aux l.left r.left && aux l.right r.right
      | (True, True) | (False, False) -> true
      | (If l, If r) ->
        aux l.cond r.cond && aux l.then_ r.then_ && aux l.else_ r.else_
      | (Relop l, Relop r) ->
        l.relop = r.relop && aux l.left r.left && aux l.right r.right
      | (And l, And r) ->
        aux l.left r.left && aux l.right r.right
      | (Or l, Or r) ->
        aux l.left r.left && aux l.right r.right
      | (Lam l, Lam r) ->
        aux l.e r.e
      | (App l, App r) ->
        aux l.lam r.lam && aux l.arg r.arg
      | (Unit, Unit) -> true
      | (Pair l, Pair r) ->
        aux l.left r.left && aux l.right r.right
      | (Project l, Project r) ->
        aux l.e r.e && l.d = r.d
      | (Inject l, Inject r) ->
        aux l.e r.e && l.d = r.d
      | (Case l, Case r) ->
        aux l.e r.e && aux l.eleft r.eleft && aux l.eright r.eright
      | (Fix l, Fix r) -> aux l.e r.e
      | (TyLam l, TyLam r) ->
        aux l.e r.e
      | (TyApp l, TyApp r) -> aux l.e r.e
      | (Fold_ l, Fold_ r) -> aux l.e r.e
      | (Unfold l, Unfold r) -> aux l r
      | (Export l, Export r) -> aux l.e r.e
      | (Import l, Import r) -> aux l.e_mod r.e_mod && aux l.e_body r.e_body
      | _ -> false
    in
    aux (to_debruijn e1) (to_debruijn e2)

  let inline_tests () =
    let p = Parser.parse_expr_exn in
    let t1 = p "(fun (x : num) -> x) y" in
    assert (aequiv (substitute "x" (Num 0) t1) t1);
    assert (aequiv (substitute "y" (Num 0) t1)
              (p "(fun (x : num) -> x) 0"));

    let t2 = p "x + (fun (x : num) -> y)" in
    assert (aequiv
              (substitute "x" (Num 0) t2)
              (p "0 + (fun (x : num) -> y)"));
    assert (aequiv (substitute "y" (Num 0) t2)
              (p "x + (fun (x : num) -> 0)"));

    assert (aequiv (p "fun (x : num) -> x") (p "fun (y : num) -> y"));

    assert (not (aequiv (p "fun (x : num) -> fun (x : num) -> x + x")
                   (p "fun (x : num) -> fun (y : num) -> y + x")));

    assert (
      aequiv
        (p "tyfun a -> fun (x : a) -> x")
        (p "tyfun b -> fun (x : b) -> x"));

    ()

  (* Uncomment the line below when you want to run the inline tests. *)
  let () = inline_tests ()
end
