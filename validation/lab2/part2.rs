#[cfg(test)]
mod independent {
  use super::*;
  #[test]
  fn exhaustive_trie_sets() {
    let words=["", "a", "b", "aa", "ab", "ba", "bb", "é", "中文", "中", "🦀", "\0", "a\0"];
    let queries=["", "a", "b", "aa", "ab", "ba", "bb", "é", "中文", "中", "🦀", "\0", "a\0", "abc", "文", "e", "🦀a"];
    for mask in 0..(1usize<<words.len()) {
      let set: Vec<&str>=words.iter().enumerate().filter(|&(i,_)| mask&(1<<i)!=0).map(|(_,w)| *w).collect();
      let trie=Trie::new(set.clone());
      for query in &queries { assert_eq!(trie.contains(query),set.contains(query),"mask={} query={:?}",mask,query); }
    }
    let repeated=Trie::new(vec!["a","a","", "é", "é"]);
    assert!(repeated.contains("a") && repeated.contains("") && repeated.contains("é"));
    assert_eq!(repeated.children.len(),2);
  }
  #[test]
  fn event_dates() {
    let a=Event::new("a".into(),12,1,2017);
    for &(month,day,year) in &[(12,1,2017),(11,1,2017),(12,2,2017),(12,1,2018)] {
      let mut b=Event::new("b".into(),month,day,year);
      assert_eq!(a.has_conflict(&b),(month,day,year)==(12,1,2017));
      b.update_event();assert_eq!(b.day,day+1);assert_eq!((b.month,b.year),(month,year));assert_eq!(b.name,"b");
    }
  }
}
