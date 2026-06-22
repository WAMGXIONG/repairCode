#!/bin/bash

# $1 EXE
# $2 select
pathtools="../tests/syllablesMR1.py "

case $2 in
    1)
        o1=$(printf '%s\n' 'a' | "$1")
        o2=$(printf '%s\n' 'a' | "$1")
        o3=$(printf '%s\n' '' | "$1")
        python3 $pathtools "$o1" "$o2" "$o3" && exit 0 ;;
    2)
        o1=$(printf '%s\n' 'i o' | "$1")
        o2=$(printf '%s\n' 'i' | "$1")
        o3=$(printf '%s\n' ' o' | "$1")
        python3 $pathtools "$o1" "$o2" "$o3" && exit 0 ;;
    3)
        o1=$(printf '%s\n' 'mnhd' | "$1")
        o2=$(printf '%s\n' 'mhn' | "$1")
        o3=$(printf '%s\n' 'd' | "$1")
        python3 $pathtools "$o1" "$o2" "$o3" && exit 0 ;;
    4)
        o1=$(printf '%s\n' 'hello world' | "$1")
        o2=$(printf '%s\n' 'hello ' | "$1")
        o3=$(printf '%s\n' 'world' | "$1")
        python3 $pathtools "$o1" "$o2" "$o3" && exit 0 ;;
    5)
        o1=$(printf '%s\n' 'aeiou' | "$1")
        o2=$(printf '%s\n' 'ae' | "$1")
        o3=$(printf '%s\n' 'iou' | "$1")
        python3 $pathtools "$o1" "$o2" "$o3" && exit 0 ;;
    6)
        o1=$(printf '%s\n' 'seasons greetings!' | "$1")
        o2=$(printf '%s\n' 'seaso' | "$1")
        o3=$(printf '%s\n' 'ns greetings!' | "$1")
        python3 $pathtools "$o1" "$o2" "$o3" && exit 0 ;;
    7)
        o1=$(printf '%s\n' 'which witch is which?' | "$1")
        o2=$(printf '%s\n' 'which wit' | "$1")
        o3=$(printf '%s\n' 'ch is which?' | "$1")
        python3 $pathtools "$o1" "$o2" "$o3" && exit 0 ;;
    8)
        o1=$(printf '%s\n' '!@#$%^,' | "$1")
        o2=$(printf '%s\n' '!@#$' | "$1")
        o3=$(printf '%s\n' '%^,' | "$1")
        python3 $pathtools "$o1" "$o2" "$o3" && exit 0 ;;
    9)
        o1=$(printf '%s\n' '123zdh' | "$1")
        o2=$(printf '%s\n' '123' | "$1")
        o3=$(printf '%s\n' 'zdh' | "$1")
        python3 $pathtools "$o1" "$o2" "$o3" && exit 0 ;;
    10)
        o1=$(printf '%s\n' 'snow white 123 ><' | "$1")
        o2=$(printf '%s\n' 'snow wh' | "$1")
        o3=$(printf '%s\n' 'ite 123 ><' | "$1")
        python3 $pathtools "$o1" "$o2" "$o3" && exit 0 ;;
esac
exit 1