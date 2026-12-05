use std::marker::PhantomData;
use std::sync::mpsc::{channel, Sender, Receiver};
use std::marker;
use std::any::Any;
use std::sync::atomic::{AtomicBool, Ordering};
use std::cell::RefCell;
use rand::{thread_rng, prelude::ThreadRng, Rng};
use std::any::TypeId;

thread_local!(static RNG: RefCell<ThreadRng> = RefCell::new(thread_rng()));
thread_local!(pub static NOISY: AtomicBool = AtomicBool::new(false));
const DROP_PROB: f32 = 0.4;

pub type Buffer = Vec<u8>;

#[derive(Debug, Clone)]
pub struct Packet {
  pub buf: Buffer,
  pub seqno: usize
}

pub struct Send<T, S>(PhantomData<(T, S)>);
pub struct Recv<T, S>(PhantomData<(T, S)>);
pub struct Offer<Left, Right>(PhantomData<(Left, Right)>);
pub struct Choose<Left, Right>(PhantomData<(Left, Right)>);
pub struct Close;
pub struct Rec<S>(PhantomData<S>);
pub struct Z;
pub struct S<N>(PhantomData<N>);
pub struct Var<N>(PhantomData<N>);

pub trait HasDual {
  type Dual;
}

impl HasDual for Close {
  type Dual = Close;
}

impl<T, S> HasDual for Send<T, S> where S: HasDual {
  type Dual = Recv<T, S::Dual>;
}

impl<T, S> HasDual for Recv<T, S> where S: HasDual {
  type Dual = Send<T, S::Dual>;
}

impl<Left, Right> HasDual for Choose<Left, Right>
where Left: HasDual, Right: HasDual {
  type Dual = Offer<Left::Dual, Right::Dual>;
}

impl<Left, Right> HasDual for Offer<Left, Right>
where Left: HasDual, Right: HasDual {
  type Dual = Choose<Left::Dual, Right::Dual>;
}

impl<N> HasDual for Var<N> {
  type Dual = Var<N>;
}

impl<N> HasDual for S<N> {
  type Dual = S<N>;
}

impl HasDual for Z {
  type Dual = Z;
}

impl<S> HasDual for Rec<S> where S: HasDual {
  type Dual = Rec<S::Dual>;
}

pub struct Chan<Env, S> {
  sender: Sender<Box<dyn Any + marker::Send>>,
  receiver: Receiver<Box<dyn Any + marker::Send>>,
  _data: PhantomData<(Env, S)>,
}

impl<Env, S> Chan<Env, S> {
  fn cast<NextEnv,Next>(self)->Chan<NextEnv,Next> {
    Chan {sender:self.sender,receiver:self.receiver,_data:PhantomData}
  }

  unsafe fn write<T>(&self, x: T)
  where
    T: marker::Send + 'static,
  {
    self.sender.send(Box::new(x)).unwrap();
  }

  unsafe fn read<T>(&self) -> T
  where
    T: marker::Send + 'static,
  {
    *self.receiver.recv().unwrap().downcast::<T>().expect("session payload mismatch")
  }
}

impl<Env> Chan<Env, Close> {
  pub fn close(self) {}
}

impl<Env, T, S> Chan<Env, Send<T, S>>
where
  T: marker::Send + 'static,
{
  pub fn send(self, x: T) -> Chan<Env, S> {
    unsafe {
      self.write(x);
      self.cast()
    }
  }
}

impl<Env, T, S> Chan<Env, Recv<T, S>>
where
  T: marker::Send + 'static,
{
  pub fn recv(self) -> (Chan<Env, S>, T) {
    NOISY.with(|noisy| {
      unsafe {
        let mut x = self.read();
        if noisy.load(Ordering::SeqCst) &&
          TypeId::of::<T>() == TypeId::of::<Vec<Packet>>()
        {
          let xmut = &mut x;
          let xmut = (xmut as &mut dyn Any).downcast_mut::<Vec<Packet>>().unwrap();

          let mut rng = RNG.with(|gen| gen.borrow().clone());
          let mut idx = (0..xmut.len())
            .filter(|_| rng.gen_bool(DROP_PROB.into()))
            .collect::<Vec<_>>();
          idx.reverse();

          for i in idx {
            xmut.remove(i);
          }
        }

        (self.cast(), x)
      }
    })
  }
}

impl<Env, Left, Right> Chan<Env, Choose<Left, Right>> {
  pub fn left(self) -> Chan<Env, Left> {
    unsafe {
      self.write(true);
      self.cast()
    }
  }

  pub fn right(self) -> Chan<Env, Right> {
    unsafe {
      self.write(false);
      self.cast()
    }
  }
}

pub enum Branch<L, R> {
  Left(L),
  Right(R),
}

impl<Env, Left, Right> Chan<Env, Offer<Left, Right>> {
  pub fn offer(self) -> Branch<Chan<Env, Left>, Chan<Env, Right>> {
    unsafe {
      if self.read() {
        Branch::Left(self.cast())
      } else {
        Branch::Right(self.cast())
      }
    }
  }
}

impl<S> Chan<(), S> where S: HasDual {
  pub fn new() -> (Chan<(), S>, Chan<(), S::Dual>) {
    let (sender1, receiver1) = channel();
    let (sender2, receiver2) = channel();
    let c1 = Chan {
      sender: sender1,
      receiver: receiver2,
      _data: PhantomData,
    };
    let c2 = Chan {
      sender: sender2,
      receiver: receiver1,
      _data: PhantomData,
    };
    (c1, c2)
  }
}

impl<Env, S> Chan<Env, Rec<S>> {
  pub fn rec_push(self) -> Chan<(S, Env), S> {
    unsafe { self.cast() }
  }
}

impl<Env, S> Chan<(S, Env), Var<Z>> {
  pub fn rec_pop(self) -> Chan<(S, Env), S> {
    unsafe { self.cast() }
  }
}

impl<Env, Sigma, N> Chan<(Sigma, Env), Var<S<N>>> {
  pub fn rec_pop(self) -> Chan<Env, Var<N>> {
    unsafe { self.cast() }
  }
}
