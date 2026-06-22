#!/bin/bash
# 开发人员: wangxiong
# 创建时间: 2026/5/19 下午14:54
# 文件名称: test.sh
ulimit -t 10
# =====================================================================
# Oracle 自动化验证脚本 
# 用法 1 (首次评估，全量运行): ./test.sh <待测试程序的路径> all
# 用法 2 (后续修复，首错即退): ./test.sh <待测试程序的路径>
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

    # 使用 Bash 的内置正则模式匹配，判断实际输出中是否包含了期望的输出字符串
    if [[ "$actual_output" == *"$expected_output"* ]]; then
        # 测试通过
        if [ "$RUN_MODE" = "all" ]; then
            ALL_REPORT="${ALL_REPORT}[$tc_name]: 满足。输入='$input_data', 正确输出了期望结果 '$expected_output'。"$'\n'
        fi
    else
        # 测试失败
        if [ "$RUN_MODE" = "all" ]; then
            # 模式：all -> 记录到总报告，不退出，继续测下一个
            ALL_REPORT="${ALL_REPORT}【$tc_name】: 失败！"$'\n'"  [测试输入]: $input_data"$'\n'"  [期望输出]: $expected_output"$'\n'"  [实际完整输出]: $actual_output"$'\n'"  [修复提示]: $fix_hint"$'\n\n'
            ANY_FAILED=1
        else
            # 模式：first_fail -> 打印单一 Prompt 并立刻退出
            cat <<EOF
请帮我修复这段代码中的 Bug。程序在进行基于 Oracle 的功能测试时发生了逻辑错误。当前程序未能通过测试用例【$tc_name】。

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
# 元音包含：a, e, i, o, u, y
# =====================================================================

# TC 1: 来源于原 MG2 (插入字符) 的源测试用例 (ts)
check_test_case "测试用例1" "wang xiong" "Please enter a string > The number of syllables is 3." "基本的元音字母的统计出现错误，请根据程序整体逻辑进行修复，不要硬编码该测试用例"

# TC 2: 来源于原 MG2 的衍生测试用例 (tf: 插入空格)
check_test_case "测试用例2" "w ang xiong" "Please enter a string > The number of syllables is 3." "基本的元音字母的统计出现错误，请根据程序整体逻辑进行修复，不要硬编码该测试用例"

# TC 3: 来源于原 MG1 (字符替换) 的源测试用例 (ts)
check_test_case "测试用例3" "wang xiong" "Please enter a string > The number of syllables is 3." "基本的元音字母的统计出现错误，请根据程序整体逻辑进行修复，不要硬编码该测试用例"

# TC 4: 来源于原 MG1 的衍生测试用例 (tf: x替换为a)
check_test_case "测试用例4" "wang aiong" "Please enter a string > The number of syllables is 4." "基本的元音字母的统计出现错误，请根据程序整体逻辑进行修复，不要硬编码该测试用例"

# TC 5: 来源于原 MG3 (顺序调换) 的源测试用例 (ts)
check_test_case "测试用例5" "wang xiong" "Please enter a string > The number of syllables is 3." "基本的元音字母的统计出现错误，请根据程序整体逻辑进行修复，不要硬编码该测试用例"

# TC 6: 来源于原 MG3 的衍生测试用例 (tf: 顺序调换)
check_test_case "测试用例6" "xiong wang" "Please enter a string > The number of syllables is 3." "基本的元音字母的统计出现错误，请根据程序整体逻辑进行修复，不要硬编码该测试用例"

# TC 7: 来源于原 MG4 (元音字母转换) 的源测试用例 (ts)
check_test_case "测试用例7" "aeiouy" "Please enter a string > The number of syllables is 6." "该用例用于检查程序对连续元音字符的统计能力，请根据程序整体逻辑进行修复，不要硬编码该测试用例。"

# TC 8: 来源于原 MG4 的衍生测试用例 (tf: 元音字母转换)
check_test_case "测试用例8" "ayiouy" "Please enter a string > The number of syllables is 6." "该用例用于检查程序对连续元音字符的统计能力，请根据程序整体逻辑进行修复，不要硬编码该测试用例。"

# =====================================================================

# 结束处理 (针对 'all' 模式)
if [ "$RUN_MODE" = "all" ]; then
    if [ $ANY_FAILED -eq 1 ]; then
        echo "请帮我修复代码中的 Bug。这是待修复程序在所有测试用例上的首次全量测试报告，包含了所有通过和失败的详细情况："
        echo -e "$ALL_REPORT"
        echo "请根据上述全面评估结果，分析程序的漏洞并提供修复后的完整 C 代码。"
        exit 1
    fi
fi

# 如果走到这里，说明要么全量跑完没报错，要么单步跑完没报错
echo "yes"
exit 0