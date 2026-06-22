#!/usr/bin/env python3

import sys
from typing import List, Optional


KEY = "That's all, have a nice day!"

def extract_ints_after_prompt_until_key(s: str, key: str = None) -> List[int]:

    lines = s.splitlines()

    # 找到最后一个包含 '>' 的行
    start_idx = -1
    for i in range(len(lines) - 1, -1, -1):
        if ">" in lines[i]:
            start_idx = i
            break
    if start_idx == -1:
        return []

    def parse_int_line(text: str) -> Optional[int]:
        t = text.strip()
        if not t:
            return None
        if t[0] in "+-":
            if len(t) == 1 or not t[1:].isdigit():
                return None
        else:
            if not t.isdigit():
                return None
        try:
            return int(t)
        except ValueError:
            return None

    out: List[int] = []

    after_gt = lines[start_idx].rsplit(">", 1)[1].strip()
    v = parse_int_line(after_gt)
    if v is not None:
        out.append(v)

    for j in range(start_idx + 1, len(lines)):
        line = lines[j]
        if key and (key in line):
            break
        v = parse_int_line(line)
        if v is not None:
            out.append(v)

    return out


def check(s1: str, s2: str) -> bool:
    # print(f"s1={s1},s2={s2},n={n}")
    n1 = extract_ints_after_prompt_until_key(s1)
    n2 = extract_ints_after_prompt_until_key(s2)
    len1 = len(n1)
    len2 = len(n2)

    if n1 is None or n2 is None or len1 != len2:
        return False

    for i in range(len1-1):
        if n1[i]!=n2[i]:
            return False
    if n1[len1-1] != -n2[len1-1]:
        return False

    return True

def main(argv):
    if len(argv) != 3:
        print("false")
        return 1

    s1, s2 = argv[1], argv[2]
    ok = check(s1, s2)

    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))

