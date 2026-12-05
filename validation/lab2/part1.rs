#[cfg(test)]
mod independent {
  use super::*;
  #[test]
  fn exhaustive_vectors() {
    for len in 0..=7 {
      for code in 0usize..3usize.pow(len) {
        let mut value=code;
        let input: Vec<i32>=(0..len).map(|_| {let x=(value%3) as i32-1; value/=3; x}).collect();
        let expected: Vec<i32>=input.iter().enumerate()
          .filter(|&(i,x)| !input[..i].contains(x)).map(|(_,x)| *x).collect();
        let mut actual=input.clone(); dedup(&mut actual); assert_eq!(actual,expected);
        for n in -2..=2 {
          let expected: Vec<i32>=input.iter().map(|x| x+n).collect();
          assert_eq!(add_n(input.clone(),n),expected);
          let mut inplace=input.clone(); add_n_inplace(&mut inplace,n); assert_eq!(inplace,expected);
        }
      }
    }
  }
}
