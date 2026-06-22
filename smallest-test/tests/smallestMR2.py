#!/usr/bin/env python3

import sys

KEY = "is the smallest"


def extract_int_between_last_gt_and_key(s: str):
    gt = s.rfind(">")
    if gt == -1:
        return None

    rest = s[gt + 1:]
    idx = rest.find(KEY)
    if idx == -1:
        return None

    small = rest[:idx].strip()
    if not small:
        return None

    if small[0] in "+-":
        if len(small) == 1 or not small[1:].isdigit():
            return None
    else:
        if not small.isdigit():
            return None

    try:
        return int(small)
    except ValueError:
        return None


def check(o1: str, o2: str) -> bool:
    print(f"o1={o1},o2={o2}")
    n1 = extract_int_between_last_gt_and_key(o1)
    n2 = extract_int_between_last_gt_and_key(o2)
    print(f"n1={n1},n2={n2}")
    if n1 is None or n2 is None:
        return False
    return n2 == n1 + 10


def main(argv):
    if len(argv) != 3:
        print("false")
        return 1

    o1, o2 = argv[1], argv[2]
    ok = check(o1, o2)

    print("true" if ok else "false")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))

