extern crate lib;
use lib::future::*;
use lib::executor::*;
use lib::asyncio::FileReader;
use lib::usecount::UseCounter;
use std::sync::{Arc,Mutex,Barrier};
struct Delay {left:usize,polls:Arc<Mutex<usize>>,value:Option<String>}
impl Future for Delay {
 type Item=String;
 fn poll(&mut self)->Poll<String> {
  assert!(self.value.is_some(),"completed future polled again");
  *self.polls.lock().unwrap()+=1;
  if self.left>0 {self.left-=1;Poll::NotReady} else {Poll::Ready(self.value.take().unwrap())}
 }
}
fn delay(n:usize)->(Delay,Arc<Mutex<usize>>) {
 let polls=Arc::new(Mutex::new(0));
 (Delay {left:n,polls:polls.clone(),value:Some(n.to_string())},polls)
}
#[test]
fn all_join_completion_orders() {
 for a in 0..16 {for b in 0..16 {
  let (fa,ca)=delay(a);let (fb,cb)=delay(b);let mut f=join(fa,fb);
  for round in 0..=a.max(b) {
   match f.poll() {
    Poll::Ready((x,y))=>{assert_eq!(round,a.max(b));assert_eq!((x,y),(a.to_string(),b.to_string()))},
    Poll::NotReady=>assert!(round<a.max(b))
   }
  }
  assert_eq!(*ca.lock().unwrap(),a+1);assert_eq!(*cb.lock().unwrap(),b+1);
 }}
}
#[test]
fn chained_closure_once() {
 for a in 0..8 {for b in 0..8 {
  let (first,_)=delay(a);let (second,count)=delay(b);
  let calls=Arc::new(Mutex::new(0));let c=calls.clone();
  let mut f=and_then(first,move |_|{*c.lock().unwrap()+=1;second});
  let mut done=false;
  for _ in 0..=a+b {if let Poll::Ready(v)=f.poll(){assert_eq!(v,b.to_string());done=true;break}}
  assert!(done);assert_eq!(*calls.lock().unwrap(),1);assert_eq!(*count.lock().unwrap(),b+1);
 }}
}
struct Gate {open:Arc<Mutex<bool>>,setter:bool}
impl Future for Gate {
 type Item=();
 fn poll(&mut self)->Poll<()> {
  let mut open=self.open.lock().unwrap();
  if self.setter {*open=true;Poll::Ready(())} else if *open {Poll::Ready(())} else {Poll::NotReady}
 }
}
#[test]
fn cooperative_fairness_and_spawn_poll() {
 let open=Arc::new(Mutex::new(false));let mut e=SingleThreadExecutor::new();
 e.spawn(Gate {open:open.clone(),setter:false});
 e.spawn(Gate {open:open.clone(),setter:true});assert!(*open.lock().unwrap());e.wait();e.wait();
 for workers in 1..5 {
  let open=Arc::new(Mutex::new(false));let mut e=MultiThreadExecutor::new(workers);
  e.spawn(Gate {open:open.clone(),setter:false});e.spawn(Gate {open:open.clone(),setter:true});e.wait();e.wait();
 }
}
struct Rendezvous(Arc<Barrier>);
impl Future for Rendezvous {type Item=();fn poll(&mut self)->Poll<()> {self.0.wait();Poll::Ready(())}}
#[test]
fn worker_pool_parallelism() {
 let barrier=Arc::new(Barrier::new(4));let mut e=MultiThreadExecutor::new(4);
 for _ in 0..4 {e.spawn(Rendezvous(barrier.clone()))} e.wait();
}
#[test]
fn file_error_and_counter_threads() {
 let mut f=FileReader::new(std::path::PathBuf::from("/nonexistent-cs242-file"));
 assert!(matches!(f.poll(),Poll::NotReady));
 loop {if let Poll::Ready(result)=f.poll(){assert!(result.is_err());break}std::thread::yield_now()}
 let c=Arc::new(UseCounter::new(7));let mut handles=Vec::new();
 for _ in 0..8 {let c=c.clone();handles.push(std::thread::spawn(move||{for _ in 0..1000 {assert_eq!(**c,7)}}))}
 for h in handles {h.join().unwrap()}assert_eq!(c.count(),8000);
}
