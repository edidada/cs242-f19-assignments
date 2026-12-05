mod part1 {
  include!("../../lab2/starter/src/part1.rs");
  pub fn run() { password_checker(String::from("Password1")); }
}
fn main() { part1::run(); }
