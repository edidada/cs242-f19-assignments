use backend::{UserId, order, login};
use std::marker::PhantomData;

pub struct Empty;
pub struct Nonempty;
pub struct Checkout;
pub struct Cart<State=Empty> {
  user: UserId,
  total: f64,
  state: PhantomData<State>,
}
impl<State> Cart<State> {
  fn transition<Next>(self)->Cart<Next> {
    Cart {user:self.user,total:self.total,state:PhantomData}
  }
}
impl Cart<Empty> {
  pub fn login(username:String,password:String)->Result<Self,String> {
    login(username,password).map(|user|Cart {user,total:0.,state:PhantomData})
  }
  pub fn additem(mut self,cost:f64)->Cart<Nonempty> {
    self.total+=cost;self.transition()
  }
}
impl Cart<Nonempty> {
  pub fn additem(mut self,cost:f64)->Self {self.total+=cost;self}
  pub fn checkout(self)->Cart<Checkout> {self.transition()}
}
impl Cart<Checkout> {
  pub fn cancel(self)->Cart<Nonempty> {self.transition()}
  pub fn order(mut self)->Result<Cart<Empty>,(Self,String)> {
    match order(&self.user,self.total) {
      Ok(())=>{self.total=0.;Ok(self.transition())},
      Err(error)=>Err((self,error))
    }
  }
}

