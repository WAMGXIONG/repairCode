#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import sys

KEY = "is the median"

def extract_int_between_gt_and_key(s: str):
    """
    从字符串中找到第一个 '>'，再找到其后第一个 'is the median'，
    取中间内容 strip 后必须是纯整数（可带 +/-），否则返回 None。
    """
    gt = s.rfind(">")
    if gt == -1:
        return None

    rest = s[gt + 1:]
    idx = rest.find(KEY)
    if idx == -1:
        return None

    mid = rest[:idx].strip()
    if not mid:
        return None

    # 只接受整数（允许 + / -）
    if mid[0] in "+-":
        if len(mid) == 1 or not mid[1:].isdigit():
            return None
    else:
        if not mid.isdigit():
            return None

    try:
        return int(mid)
    except ValueError:
        return None

def check(o1: str, o2: str) -> bool:
    n1 = extract_int_between_gt_and_key(o1)
    n2 = extract_int_between_gt_and_key(o2)
    print(f"n1={n1},n2={n2}")
    if n1 is None or n2 is None:
        return False
    return n2 == n1 + 5

def main(argv):
    # mediantools.py "$o1" "$o2"
    if len(argv) != 3:
        # 参数不对也视为 false
        print("false")
        return 1

    o1, o2 = argv[1], argv[2]
    ok = check(o1, o2)

    print("true" if ok else "false")
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main(sys.argv))

