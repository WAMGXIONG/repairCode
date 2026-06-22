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



def check(o1: str, o2: str,n:int) -> bool:
    # print(f"o1={o1},o2={o2},n={n}")
    xs_ch = last_char_keep_space(o1)
    xf_ch = last_char_keep_space(o2)
    # print(f"xs_ch={xs_ch},xf_ch={xf_ch},n={n}")
    if xs_ch is None or xf_ch is None or n is None:
        return False
    xs = ord(xs_ch)
    xf = ord(xf_ch)
    n = int(n)

    if ( xs - 32 ) + n % 64 < 64:
        # print(555)
        return xf == xs + n % 64
    else:
        # print(6666)
        return xf == xs + n % 64 - 64

def main(argv):
    if len(argv) != 4:
        print("false")
        return 1
    
    o1, o2, n = argv[1], argv[2], argv[3]
    ok = check(o1, o2, n)
    print("true" if ok else "false")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))

