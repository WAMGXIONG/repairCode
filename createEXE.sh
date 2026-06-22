#!/bin/bash

# $1 i
# $2 syllables-test or repairs
# $3 program name(syllables)

cd ./$2/$1
gcc $3.c -o $3.exe
if [ -f "$3.exe" ]; then
    chmod +x $3.exe
fi
cd ../../