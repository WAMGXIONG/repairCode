#!/usr/bin/env python3

import sys
import re
from typing import Optional

KEY = "is the syllables"

def extract_syllable_number(s: str) -> Optional[int]:
    m = re.search(r'\bThe number of syllables is\b\s*([+-]?\d+)\b', s)
    return int(m.group(1)) if m else None


def check(o1: str, o2: str) -> bool:
    print(f"o1={o1},o2={o2}")
    n1 = extract_syllable_number(o1)
    n2 = extract_syllable_number(o2)
    print(f"n1={n1},n2={n2}")
    if n1 is None or n2 is None:
        return False
    return n1 + 1 == n2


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

