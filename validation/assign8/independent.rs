extern crate assign8;
use assign8::{session::*,tcp::*};
use std::thread;
use std::sync::atomic::Ordering;
#[test]
fn many_payloads() {
 for count in 0..64 {
  for noisy in [false,true] {
   let buffers:Vec<_>=(0..count).map(|i|(0..i%17).map(|n|(n+i) as u8).collect()).collect();
   let expected=buffers.clone();let (s,c):(_,Chan<(),TCPClient>)=Chan::new();
   let client=thread::spawn(move||tcp_client(c,buffers));
   NOISY.with(|n|n.store(noisy,Ordering::SeqCst));
   let actual=tcp_server(s);client.join().unwrap();assert_eq!(actual,expected);
  }
 }
}
