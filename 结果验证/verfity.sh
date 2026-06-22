#!/bin/bash

# $1:test.sh
# $2:programName

cd ./repairs
dirCount=$(find . -mindepth 1 -maxdepth 1 -type d | wc -l)
cd ../
echo $dirCount
totalCount=0
repairCount=0

for ((i=1; i<=dirCount; i++)); do
    
    if [ -f "./repairs/$i/$2.exe" ]; then
        ((totalCount++))
        chmod +x ./repairs/$i/$2.exe

        if [ "$($1 "./repairs/$i/$2.exe" all)" = "yes" ]; then
            ((repairCount++))
        fi
    fi

done

echo "$totalCount个$2程序中有$repairCount个被完全修复"

















