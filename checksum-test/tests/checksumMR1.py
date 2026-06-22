#!/usr/bin/env python3

import sys
import re
from typing import Optional

KEY = "is the checksum"

def last_char_keep_space(s: str) -> str:
    if s is None:
        return ""
    s = s.rstrip("\r\n")  # 只去掉行结束符，不去空格/制表符
    return s[-1] if s else ""



def check(o1: str, o2: str) -> bool:
    xs_ch = last_char_keep_space(o1)
    xf_ch = last_char_keep_space(o2)
    print(f"xs_ch={xs_ch},xf_ch={xf_ch}")
    if xs_ch is None or xf_ch is None:
        return False
    xs = ord(xs_ch)
    xf = ord(xf_ch)

    return xf == xs

def main(argv):
    if len(argv) != 3:
        print("false")
        return 1

    o1, o2 = argv[1], argv[2]
    ok = check(o1, o2)

    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))

