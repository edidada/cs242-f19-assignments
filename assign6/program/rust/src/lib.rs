use std::{mem, fmt};
use std::fmt::{Display, Debug};

#[derive(PartialEq, Eq, Clone)]
pub enum BinaryTree<T> {
  Leaf,
  Node(T, Box<BinaryTree<T>>, Box<BinaryTree<T>>)
}

impl<T: Debug + Display + PartialOrd> BinaryTree<T> {
  pub fn len(&self) -> usize {
    match self { Self::Leaf => 0, Self::Node(_,l,r) => 1+l.len()+r.len() }
  }

  pub fn to_vec(&self) -> Vec<&T> {
    fn visit<'a,T>(t: &'a BinaryTree<T>, v: &mut Vec<&'a T>) {
      if let BinaryTree::Node(x,l,r)=t { visit(l,v);v.push(x);visit(r,v); }
    }
    let mut v=Vec::new();visit(self,&mut v);v
  }

  pub fn sorted(&self) -> bool {
    self.to_vec().windows(2).all(|w| w[0] < w[1])
  }

  pub fn insert(&mut self, t: T) {
    match self {
      Self::Leaf => *self=Self::Node(t,Box::new(Self::Leaf),Box::new(Self::Leaf)),
      Self::Node(x,l,r) => {
        if t < *x {l.insert(t)} else if t > *x {r.insert(t)}
      }
    }
  }

  pub fn search(&self, query: &T) -> Option<&T> {
    match self {
      Self::Leaf => None,
      Self::Node(x,l,r) => {
        if query <= x { l.search(query).or(Some(x)) } else { r.search(query) }
      }
    }
  }

  pub fn rebalance(&mut self) {
    fn take_min<T>(t: &mut BinaryTree<T>) -> T {
      let old=mem::replace(t,BinaryTree::Leaf);
      match old {
        BinaryTree::Node(x,mut l,r) => {
          if matches!(*l,BinaryTree::Leaf) {*t=*r;x}
          else {let out=take_min(&mut l);*t=BinaryTree::Node(x,l,r);out}
        }, BinaryTree::Leaf => unreachable!()
      }
    }
    fn take_max<T>(t: &mut BinaryTree<T>) -> T {
      let old=mem::replace(t,BinaryTree::Leaf);
      match old {
        BinaryTree::Node(x,l,mut r) => {
          if matches!(*r,BinaryTree::Leaf) {*t=*l;x}
          else {let out=take_max(&mut r);*t=BinaryTree::Node(x,l,r);out}
        }, BinaryTree::Leaf => unreachable!()
      }
    }
    let direction=match self {
      Self::Leaf => return,
      Self::Node(_,l,r) => if l.len() >= r.len()+2 {-1}
        else if r.len() >= l.len()+2 {1} else {0}
    };
    if direction==0 {return}
    if let Self::Node(x,mut l,mut r)=mem::replace(self,Self::Leaf) {
      *self=if direction<0 {
        let root=take_max(&mut l);
        Self::Node(root,l,Box::new(Self::Node(x,Box::new(Self::Leaf),r)))
      } else {
        let root=take_min(&mut r);
        Self::Node(root,Box::new(Self::Node(x,l,Box::new(Self::Leaf))),r)
      };
    }
  }


  // Adapted from https://github.com/bpressure/ascii_tree
  fn fmt_levels(&self, f: &mut fmt::Formatter<'_>, level: Vec<usize>) -> fmt::Result {
    use BinaryTree::*;
    const EMPTY: &str = "   ";
    const EDGE: &str = " └─";
    const PIPE: &str = " │ ";
    const BRANCH: &str = " ├─";

    let maxpos = level.len();
    let mut second_line = String::new();
    for (pos, l) in level.iter().enumerate() {
      let last_row = pos == maxpos - 1;
      if *l == 1 {
        if !last_row { write!(f, "{}", EMPTY)? } else { write!(f, "{}", EDGE)? }
        second_line.push_str(EMPTY);
      } else {
        if !last_row { write!(f, "{}", PIPE)? } else { write!(f, "{}", BRANCH)? }
        second_line.push_str(PIPE);
      }
    }

    match self {
      Node(s, l, r) => {
        let mut d = 2;
        write!(f, " {}\n", s)?;
        for t in &[l, r] {
          let mut lnext = level.clone();
          lnext.push(d);
          d -= 1;
          t.fmt_levels(f, lnext)?;
        }
      }
      Leaf => {write!(f, "\n")?}
    }
    Ok(())
  }
}

impl<T: Debug + Display + PartialOrd> fmt::Debug for BinaryTree<T> {
  fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
    self.fmt_levels(f, vec![])
  }
}

#[cfg(test)]
mod test {
  use lazy_static::lazy_static;
  use super::BinaryTree::*;
  use crate::BinaryTree;

  lazy_static! {
    static ref TEST_TREE: BinaryTree<&'static str> = {
      Node(
        "B",
        Box::new(Node("A", Box::new(Leaf), Box::new(Leaf))),
        Box::new(Node("C", Box::new(Leaf), Box::new(Leaf))))
    };
  }

  #[test]
  fn len_test() {
    assert_eq!(TEST_TREE.len(), 3);
  }

  #[test]
  fn to_vec_test() {
    assert_eq!(TEST_TREE.to_vec(), vec![&"A", &"B", &"C"]);
  }

  #[test]
  fn sorted_test() {
    let mut t = TEST_TREE.clone();
    assert!(t.sorted());

    t = Node("D", Box::new(Leaf), Box::new(t));
    assert!(!t.sorted());
  }

  #[test]
  fn insertion_test() {
    let mut t = TEST_TREE.clone();
    t.insert("E");
    assert!(t.sorted());
  }

  #[test]
  fn search_test() {
    let mut t= TEST_TREE.clone();
    t.insert("E");
    assert!(t.search(&"D") == Some(&"E"));
    assert!(t.search(&"C") == Some(&"C"));
    assert!(t.search(&"F") == None);
  }

  #[test]
  fn rebalance1_test() {
    let mut t = Node(
      "D",
      Box::new(Node(
        "B",
        Box::new(Node(
          "A", Box::new(Leaf), Box::new(Leaf))),
        Box::new(Node(
          "C", Box::new(Leaf), Box::new(Leaf))))),
      Box::new(Node(
        "E", Box::new(Leaf), Box::new(Leaf))));

    let t2 = Node(
      "C",
      Box::new(Node(
        "B",
        Box::new(Node(
          "A", Box::new(Leaf), Box::new(Leaf))),
        Box::new(Leaf))),
      Box::new(Node(
        "D",
        Box::new(Leaf),
        Box::new(Node(
          "E", Box::new(Leaf), Box::new(Leaf)))
      )));

    t.rebalance();
    assert_eq!(t, t2);
  }

  #[test]
  fn rebalance2_test() {
    let mut t = Node(
      "A",
      Box::new(Leaf),
      Box::new(Node(
        "B",
        Box::new(Leaf),
        Box::new(Node(
          "C",
          Box::new(Leaf),
          Box::new(Node(
            "D",
            Box::new(Leaf),
            Box::new(Leaf))))))));

    let t2 = Node(
      "B",
      Box::new(Node("A", Box::new(Leaf), Box::new(Leaf))),
        Box::new(Node(
          "C",
          Box::new(Leaf),
          Box::new(Node(
            "D",
            Box::new(Leaf),
            Box::new(Leaf))))));

    t.rebalance();
    assert_eq!(t, t2);
  }

  #[test]
  fn rebalance3_test() {
    let mut t = Node(
      "E",
      Box::new(Node(
        "B",
        Box::new(Leaf),
        Box::new(Node(
          "D",
          Box::new(Node(
            "C", Box::new(Leaf), Box::new(Leaf))),
          Box::new(Leaf))))),
      Box::new(Node(
        "F", Box::new(Leaf), Box::new(Leaf))));

    let t2 = Node(
      "D",
      Box::new(Node(
        "B",
        Box::new(Leaf),
        Box::new(Node("C", Box::new(Leaf), Box::new(Leaf))))),
      Box::new(Node(
        "E",
        Box::new(Leaf),
        Box::new(Node("F", Box::new(Leaf), Box::new(Leaf))))));

    t.rebalance();
    assert_eq!(t, t2);
  }
}
