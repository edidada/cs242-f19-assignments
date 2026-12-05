use future::*;
use std::path::PathBuf;
use std::thread;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::fs;
use std::io;

pub struct FileReader {
  path: PathBuf,
  thread: Option<thread::JoinHandle<io::Result<String>>>,
  done_flag: Arc<AtomicBool>,
}

impl FileReader {
  pub fn new(path: PathBuf) -> FileReader {
    FileReader {path,thread:None,done_flag:Arc::new(AtomicBool::new(false))}
  }
}

impl Future for FileReader {
  type Item = io::Result<String>;

  fn poll(&mut self) -> Poll<Self::Item> {
    if self.thread.is_none() {
      let path=self.path.clone();let done=self.done_flag.clone();
      self.thread=Some(thread::spawn(move || {
        let result=fs::read_to_string(path);
        done.store(true,Ordering::Release);result
      }));
      return Poll::NotReady
    }
    if self.done_flag.load(Ordering::Acquire) {
      Poll::Ready(self.thread.take().unwrap().join().expect("file reader panicked"))
    } else {Poll::NotReady}
  }
}
