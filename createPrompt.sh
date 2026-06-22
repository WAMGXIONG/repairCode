#!/bin/bash

# $1 index of repair program
# $2 testcase infomation

cd ./repairs/$1
gcc repair.c -o repair.exe
chmod +x repair.exe

# 把每一个违反的MR转换成prompt信息
promptList = (
  "违反大小写转换后输出结果不变的蜕变关系",
  "当前程序存在一个 Bug，违反了以下蜕变关系：原始字符串 t_s = "{t_s}"（其中包含至少一个元音），当前输出 n_s = {n_s}。我删除了 t_s 中的倒数第一个元音字符，构造了后续字符串 t_f = "{t_f}"。根据逻辑，删除了一个目标字符，期望的输出应该是 $n_f = n_s - 1$ （即期望输出 {n_s - 1}）。但程序的实际输出是 n_f = {n_f}。请检查代码中对于元音匹配、删除处理或计数逻辑的错误，并给出修复方案。",
  "当前程序存在一个 Bug，违反了以下蜕变关系：原始字符串 t_s = "{t_s}"，当前输出 n_s = {n_s}。我将 t_s 进行了整体字符串反转，构造了后续字符串 t_f = "{t_f}"。根据逻辑，仅仅改变字符顺序不应影响统计结果，期望的输出应该是 n_f = n_s （即期望输出保持 {n_s}）。但程序的实际输出却变成了 n_f = {n_f}。这说明现有的统计算法与字符的位置顺序强耦合，请修复这个位置依赖的 Bug。",
  "当前程序存在一个 Bug，违反了以下蜕变关系：原始字符串 t_s = "{t_s}"，当前输出 n_s = {n_s}。我对 t_s 进行了大小写转换，构造了后续字符串 t_f = "{t_f}"。根据逻辑，该统计应该对大小写不敏感，期望的输出应该是 n_f = n_s。但程序的实际输出是 n_f = {n_f}。这说明程序遗漏了对大小写边界的处理，请在代码中补充大小写兼容逻辑并修复。"
  )

for i in {1..5}; do
  # check program
  ../../test.sh ./repairs/$1/repair.exe $i
  if [ $? -eq 1 ]; then
cat > prompt.txt << EOF
  ${test_LIST[$i]}
EOF
    break
  fi
done

cd ../../