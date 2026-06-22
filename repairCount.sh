#!/bin/bash
# 开发人员: wangxiong
# 创建时间: 2026/6/4 下午15:25
# 文件名称: repairCount.sh

# $1 program name

count=0

for i in {1..268};do
    
    if [ -f "./repairs/$i/$1.c" ]; then
        ((count++))
    fi
done

echo $count