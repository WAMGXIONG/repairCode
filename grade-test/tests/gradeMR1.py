import re
import sys
from typing import Optional

ORDER = {
    "F": 0,
    "D": 1,
    "C": 2,
    "B": 3,
    "A": 4,
}

def extract_grade(out: str) -> Optional[str]:
    """
    从程序输出字符串中提取成绩等级。
    支持：
    - Student has an A grade
    - Student has a B grade
    - Student has failed the course
    """
    if not isinstance(out, str):
        return None

    text = " ".join(out.split())

    # 先判断 fail
    if re.search(r"failed\s+the\s+course", text, flags=re.I):
        return "F"

    # 再提取 A/B/C/D grade
    m = re.search(r"\b([ABCD])\s+grade\b", text, flags=re.I)
    if m:
        return m.group(1).upper()

    return None


def mr1_check(o_s: str, o_f: str) -> int:
    """
    判断两个输出字符串中的等级是否满足关系。

    当前关系：两个等级必须相同。
    返回：
    - 0：满足关系
    - 1：不满足关系或无法提取等级
    """
    grade_s = extract_grade(o_s)
    grade_f = extract_grade(o_f)

    if grade_s is None or grade_f is None:
        return 1

    score_s = ORDER[grade_s]
    score_f = ORDER[grade_f]

    return 0 if score_s <= score_f else 1


if __name__ == "__main__":
    o1, o2 = sys.argv[1], sys.argv[2]
    sys.exit(mr1_check(o1, o2))