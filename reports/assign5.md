# Assignment5：非安全部分

实现原x86函数的WASM翻译，保持先计数再判断、signed除法/余数与i32回绕。官方5案例不改，远程使用实际原始汇编对照1..10000输入。零、负数和所有整数的终止性不作承诺。

solution.tex给出if、for和try/catch的类型规则与逐步行政语义，涵盖动态跨函数异常、内外层handler、branch/return传播与局部变量/内存保留；for按官方允许选项不新增branch label。控制流完整性/攻击模型整个第3部分按用户要求跳过，不标为完整作业评分。

独立分支、仅远程Actions编译运行；私有grader和浏览器UI仍未验收。PDF应在远程生成后逐页检查归档。
