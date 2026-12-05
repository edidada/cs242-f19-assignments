open Core
open Slang
let main body = [{name="main";params=[];body}]
let () =
  let accepted p = Result.is_ok (typecheck p) in
  let x=Var "x" in
  assert (not (accepted (main [Assign("x",String "a");Return (Concat(x,x))])));
  assert (not (accepted (main [Assign("x",String "a");Return (String "b")])));
  assert (not (accepted (main [Assign("x",String "a");Assign("x",String "b");Return x])));
  assert (accepted (main [Assign("x",String "a");Assign("x",Concat(x,String "b"));Return x]));
  assert (not (accepted (main [Return (String "a");Return (String "b")])));
  assert (not (accepted [{name="f";params=["x";"x"];body=[Return x]}]));
  assert (not (accepted (main [Return(Call("missing",[]))])));
  assert (not (accepted [{name="f";params=["x"];body=[Return x]};
    {name="main";params=[];body=[Return(Call("f",[]))]}]));
  let rec balanced = function
    | 0 -> String ""
    | 1 -> String "a"
    | n -> Concat(balanced (n/2),balanced (n-n/2)) in
  for n=0 to 64 do
    let p=main [Assign("s",balanced n);Assign("slen",String "b");
      Return(Concat(Var "s",Var "slen"))] in
    assert (accepted p);
    Out_channel.write_all (Printf.sprintf "../../../results/assign6/nested-%d.wat" n)
      ~data:(Wasm.module_to_string (Translate.translate p))
  done;
  print_endline "PASS linear usage, rebinding, control and 65 nested concat modules"
