# CS242 Final Lean

实现官方必做的值反演、progress、左右求值闭包与totality，保留题目语言和定理签名。证明按表达式/求值推导归纳；自然数除法包括零使用Lean原有总函数语义，不修改题目定义。仅远程Lean3内核检查，无本地编译。没有引入axiom、sorry、admit。

变量扩展arith_var.lean为官方extra credit，当前未做；不会将其占位证明纳入必做验收。其余三个可选final尚未实现，不能据此声称所有项目或整个清单完成。远程内核结果待核对。
