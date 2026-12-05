use std::ops::{Deref,DerefMut};
use std::sync::atomic::{AtomicUsize,Ordering};
pub struct UseCounter<T> {value:T,uses:AtomicUsize}
impl<T> UseCounter<T> {
  pub fn new(value:T)->Self {Self {value,uses:AtomicUsize::new(0)}}
  pub fn count(&self)->usize {self.uses.load(Ordering::Relaxed)}
}
impl<T> Deref for UseCounter<T> {
  type Target=T;
  fn deref(&self)->&T {self.uses.fetch_add(1,Ordering::Relaxed);&self.value}
}
impl<T> DerefMut for UseCounter<T> {
  fn deref_mut(&mut self)->&mut T {self.uses.fetch_add(1,Ordering::Relaxed);&mut self.value}
}
