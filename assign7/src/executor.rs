use std::mem;
use std::sync::{mpsc, Mutex, Arc};
use std::thread;
use future::{Future, Poll};

/*
 * Core executor interface.
 */

pub trait Executor {
  fn spawn<F>(&mut self, f: F)
  where
    F: Future<Item = ()> + 'static;
  fn wait(&mut self);
}


/*
 * Example implementation of a naive executor that executes futures
 * in sequence.
 */

pub struct BlockingExecutor;

impl BlockingExecutor {
  pub fn new() -> BlockingExecutor {
    BlockingExecutor
  }
}

impl Executor for BlockingExecutor {
  fn spawn<F>(&mut self, mut f: F)
  where
    F: Future<Item = ()>,
  {
    loop {
      if let Poll::Ready(()) = f.poll() {
        break;
      }
    }
  }

  fn wait(&mut self) {}
}

/*
 * Part 2a - Single threaded executor
 */

pub struct SingleThreadExecutor {
  futures: Vec<Box<dyn Future<Item = ()>>>,
}

impl SingleThreadExecutor {
  pub fn new() -> SingleThreadExecutor {
    SingleThreadExecutor { futures: vec![] }
  }
}

impl Executor for SingleThreadExecutor {
  fn spawn<F>(&mut self, mut f: F)
  where
    F: Future<Item = ()> + 'static,
  {
    if let Poll::NotReady=f.poll() {self.futures.push(Box::new(f))}
  }

  fn wait(&mut self) {
    while !self.futures.is_empty() {
      self.futures.retain_mut(|f| matches!(f.poll(),Poll::NotReady));
      thread::yield_now();
    }
  }
}

pub struct MultiThreadExecutor {
  sender: mpsc::Sender<Option<Box<dyn Future<Item = ()>>>>,
  threads: Vec<thread::JoinHandle<()>>,
}

impl MultiThreadExecutor {
  pub fn new(num_threads: i32) -> MultiThreadExecutor {
    assert!(num_threads>0,"executor requires at least one worker");
    let (sender,receiver)=mpsc::channel::<Option<Box<dyn Future<Item=()>>>>();
    let receiver=Arc::new(Mutex::new(receiver));
    let threads=(0..num_threads).map(|_| {
      let receiver=receiver.clone();
      thread::spawn(move || {
        let mut exec=SingleThreadExecutor::new();
        loop {
          let task=receiver.lock().unwrap().recv();
          match task {
            Ok(Some(f))=>exec.spawn(f),
            Ok(None)|Err(_)=>{exec.wait();break}
          }
        }
      })
    }).collect();
    MultiThreadExecutor {sender,threads}
  }
}

impl Executor for MultiThreadExecutor {
  fn spawn<F>(&mut self, f: F)
  where
    F: Future<Item = ()> + 'static,
  {
    assert!(!self.threads.is_empty(),"spawn after executor shutdown");
    self.sender.send(Some(Box::new(f))).expect("worker channel closed");
  }

  fn wait(&mut self) {
    for _ in &self.threads {self.sender.send(None).expect("worker channel closed")}
    for handle in mem::take(&mut self.threads) {handle.join().expect("worker panicked")}

  }
}

impl Drop for MultiThreadExecutor {
  fn drop(&mut self) { if !self.threads.is_empty() {self.wait()} }
}
