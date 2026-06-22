#!/bin/bash
# 开发人员: wangxiong
# 创建时间: 2026/5/19 下午14:54
# 文件名称: test.sh
ulimit -t 10
# =====================================================================
# Oracle 自动化验证脚本   median
# =====================================================================

TARGET_PROGRAM="$1"
RUN_MODE="${2:-first_fail}"

if [ -z "$TARGET_PROGRAM" ]; then
    echo "ERROR: 未提供待测试程序。"
    exit 1
fi

ALL_REPORT=""
ANY_FAILED=0

# 核心测试函数：处理单个测试用例
check_test_case() {
    local tc_name="$1"
    local input_data="$2"
    local expected_output="$3"
    local fix_hint="$4"

    # 运行目标程序，获取实际输出
    local actual_output=$(printf '%s\n' "$input_data" | "$TARGET_PROGRAM" | tr -d '\r')

    actual_output=$(printf '%s' "$actual_output" \
        | tr -d '\r' \
        | tr '\n' ' ' \
        | sed -nE 's/.*>[[:space:]]*([-+]?[0-9]+)[[:space:]]+is the median.*/\1/p')

    # 使用 Bash 的内置正则模式匹配，判断实际输出中是否包含了期望的输出字符串
    if [[ "$actual_output" == "$expected_output" ]]; then
        # 测试通过
        if [ "$RUN_MODE" = "all" ]; then
            ALL_REPORT="${ALL_REPORT}[$tc_name]: 满足。输入：'$input_data', 输出：'$expected_output'。"$'\n'
        fi
    else
        # 测试失败
        if [ "$RUN_MODE" = "all" ]; then
            # all
            ALL_REPORT="${ALL_REPORT}【$tc_name】: 失败！"$'\n'"  [测试输入]: $input_data"$'\n'"  [期望输出]: $expected_output"$'\n'"  [实际完整输出]: $actual_output"$'\n'"  [修复提示]: $fix_hint"$'\n\n'
            ANY_FAILED=1
        else
            # first_fail
            cat <<EOF
请帮我修复这段代码中的 Bug。程序在进行基于 Oracle 的功能测试时发生了逻辑错误。当前程序未能通过测试用例【$tc_name】。
为了帮助你聚焦于核心逻辑缺陷，下面提供的"实际输出"已由系统自动去除了所有交互式引导语（如 "Please enter 3 numbers separated by spaces \>..." 等）。请假定程序的 printf 提示语是完全正确的，不要尝试去修改或添加任何交互式字符串。

============= 测试详情 =============
【测试输入】:
$input_data
【期望输出 (应包含)】:
$expected_output
【程序的实际完整控制台输出】:
$actual_output
====================================
【修复提示】:
$fix_hint

请分析上述完整的控制台输出，检查相关逻辑，并返回完全修复后的完整 C 代码。
EOF
            exit 1
        fi
    fi
}

# =====================================================================
# 以下8个测试用例来源于之前的蜕变组 (MG1 - MG4) 的 ts 和 tf，已转为 Oracle 验证
# =====================================================================

# TC 1: 来源于原 MG2
check_test_case "测试用例1" "2 6 8" "6" "中位数输出错误，请检查代码逻辑。"

# TC 2: 来源于原 MG2
check_test_case "测试用例2" "8 2 6" "6" "中位数输出错误，请检查代码逻辑。"

# TC 3: 来源于原 MG1
check_test_case "测试用例3" "6 8 2" "6" "中位数输出错误，请检查代码逻辑。"

# TC 4: 来源于原 MG1
check_test_case "测试用例4" "11 13 7" "11" "中位数输出错误，请检查代码逻辑。"

# TC 5: 来源于原 MG3
check_test_case "测试用例5" "3 3 -4" "3" "中位数输出错误，请检查代码逻辑。"

# TC 6: 来源于原 MG3
check_test_case "测试用例6" "-3 -3 4" "-3" "中位数输出错误，请检查代码逻辑。"

# TC 7: 来源于原 MG4
check_test_case "测试用例7" "0 1 -1" "0" "中位数输出错误，请检查代码逻辑。"

# TC 8: 来源于原 MG4
check_test_case "测试用例8" "0 5 -5" "0" "中位数输出错误，请检查代码逻辑。"

# =====================================================================

# 结束处理 (针对 'all' 模式)
if [ "$RUN_MODE" = "all" ]; then
    if [ $ANY_FAILED -eq 1 ]; then
        echo "请帮我修复代码中的 Bug。这是待修复程序在所有测试用例上的首次全量测试报告，包含了所有通过和失败的详细情况："
        echo "为了帮助你聚焦于核心逻辑缺陷，下面提供的"实际输出"已由系统自动去除了所有交互式引导语（如 "Please enter 3 numbers separated by spaces \>..." 等）。请假定程序的 printf 提示语是完全正确的，不要尝试去修改或添加任何交互式字符串。"
        echo -e "$ALL_REPORT"
        echo "请根据上述全面评估结果，分析程序的漏洞并提供修复后的完整 C 代码。"
        exit 1
    fi
fi

# 如果走到这里，说明要么全量跑完没报错，要么单步跑完没报错
echo "yes"
exit 0