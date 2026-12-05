extern crate rand;

use session::*;
use std::collections::{HashSet, HashMap};

pub struct Syn;
pub struct SynAck;
pub struct Ack;
pub struct Fin;

pub type TCPHandshake<TCPRecv> =
  Recv<Syn, Send<SynAck, Recv<Ack, TCPRecv>>>;

pub type TCPRecv<TCPClose> =
  Rec<Recv<Vec<Packet>, Send<Vec<usize>, Offer<Var<Z>, TCPClose>>>>;

pub type TCPClose =
  Send<Ack, Send<Fin, Recv<Ack, Close>>>;

pub type TCPServer =
  TCPHandshake<TCPRecv<TCPClose>>;

pub type TCPClient = <TCPServer as HasDual>::Dual;

pub fn tcp_server(c: Chan<(), TCPServer>) -> Vec<Buffer> {
  let (c,_)=c.recv();let c=c.send(SynAck);let (c,_)=c.recv();
  let mut c=c.rec_push();let mut received=HashMap::new();
  loop {
    let (next,packets)=c.recv();
    for packet in packets {received.entry(packet.seqno).or_insert(packet.buf);}
    let mut ids:Vec<_>=received.keys().copied().collect();ids.sort_unstable();
    let next=next.send(ids);
    match next.offer() {
      Branch::Left(next)=>c=next.rec_pop(),
      Branch::Right(next)=>{
        let next=next.send(Ack).send(Fin);let (next,_)=next.recv();next.close();
        let mut data:Vec<_>=received.into_iter().collect();data.sort_by_key(|x|x.0);
        return data.into_iter().map(|x|x.1).collect()
      }
    }
  }
}

pub fn tcp_client(c: Chan<(), TCPClient>, bufs: Vec<Buffer>) {
  let c=c.send(Syn);let (c,_)=c.recv();let c=c.send(Ack);
  let mut c=c.rec_push();let mut pending:HashSet<_>=(0..bufs.len()).collect();
  loop {
    let mut ids:Vec<_>=pending.iter().copied().collect();ids.sort_unstable();
    let packets=ids.into_iter().map(|seqno|Packet {seqno,buf:bufs[seqno].clone()}).collect();
    let (next,acknowledged)=c.send(packets).recv();
    for id in acknowledged {pending.remove(&id);}
    if pending.is_empty() {
      let next=next.right();let (next,_)=next.recv();let (next,_)=next.recv();
      next.send(Ack).close();return
    }
    c=next.left().rec_pop();
  }
}

#[cfg(test)]
mod test {
  use session::*;
  use session::NOISY;
  use std::sync::atomic::Ordering;
  use rand;
  use rand::Rng;
  use tcp::*;
  use std::thread;

  fn gen_bufs() -> Vec<Buffer> {
    let mut bufs: Vec<Buffer> = Vec::new();
    let mut rng = rand::thread_rng();
    for _ in 0usize..20 {
      let buf: Buffer = vec![0; rng.gen_range(1, 10)];
      let buf: Buffer = buf.into_iter().map(|_| rng.gen()).collect();
      bufs.push(buf);
    }
    bufs
  }

  #[test]
  fn test_basic() {
    let bufs = gen_bufs();
    let bufs_copy = bufs.clone();
    let (s, c): ((Chan<(), TCPServer>), (Chan<(), TCPClient>)) = Chan::new();
    let thread = thread::spawn(move || { tcp_client(c, bufs); });

    let recvd = tcp_server(s);
    thread.join().unwrap();

    assert_eq!(recvd, bufs_copy);
  }

  #[test]
  fn test_lossy() {
    let bufs = gen_bufs();
    let bufs_copy = bufs.clone();

    NOISY.with(|noisy| {
      noisy.store(true, Ordering::SeqCst);
    });

    let (s, c): ((Chan<(), TCPServer>), (Chan<(), TCPClient>)) = Chan::new();
    let thread = thread::spawn(move || { tcp_client(c, bufs); });

    let recvd = tcp_server(s);
    thread.join().unwrap();

    assert_eq!(recvd, bufs_copy);
  }
}
