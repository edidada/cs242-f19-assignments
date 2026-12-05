extern crate assign8;
use assign8::cart::*;
fn main(){let c:Cart<Empty>=Cart::login("a".into(),"b".into()).unwrap().additem(1.);}
