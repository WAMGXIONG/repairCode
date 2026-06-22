#!/bin/bash

# $1 program
# $2 i

if [ -f "./repairs/$2/$1.c" ]; then
    rm "./repairs/$2/$1.c"
fi

if [ -f "./repairs/$2/$1.exe" ]; then
    rm "./repairs/$2/$1.exe"
fi
