#include <stdio.h>
extern int _mystery(int);
int main(void) {
  for (int n=1;n<=10000;n++) printf("%d\n", _mystery(n));
  return 0;
}
