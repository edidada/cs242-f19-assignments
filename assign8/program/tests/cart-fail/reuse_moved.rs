extern crate assign8;
use assign8::cart::*;
fn main(){let c=Cart::login("a".into(),"b".into()).unwrap().additem(1.);let _d=c.checkout();c.additem(2.);}
