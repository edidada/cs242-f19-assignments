use assign6::BinaryTree::{self,Leaf,Node};
fn height(t:&BinaryTree<i32>)->usize {match t {Leaf=>0,Node(_,l,r)=>1+height(l).max(height(r))}}
#[test]
fn exhaustive_insert_search_rotate() {
  for mask in 0..1024 {
    let mut t=Leaf;
    let expected:Vec<_>=(0..10).filter(|n|mask&(1<<n)!=0).collect();
    for x in expected.iter().rev() {t.insert(*x);t.insert(*x)}
    assert_eq!(t.len(),expected.len());assert!(t.sorted());
    for q in -1..12 {assert_eq!(t.search(&q),expected.iter().find(|x|**x>=q))}
    let before=t.to_vec().into_iter().copied().collect::<Vec<_>>();
    let h=height(&t);t.rebalance();
    assert!(t.sorted());assert!(height(&t)<=h);
    assert_eq!(before,t.to_vec().into_iter().copied().collect::<Vec<_>>());
  }
}
#[test]
fn deep_invariant_and_unordered() {
  let bad=Node(5,Box::new(Node(3,Box::new(Leaf),Box::new(Node(8,Box::new(Leaf),Box::new(Leaf))))),Box::new(Leaf));
  assert!(!bad.sorted());
  let nan=Node(f64::NAN,Box::new(Node(1.,Box::new(Leaf),Box::new(Leaf))),Box::new(Leaf));
  assert!(!nan.sorted());
}
