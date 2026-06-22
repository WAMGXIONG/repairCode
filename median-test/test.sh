#!/bin/bash
# 开发人员: wangxiong
# 文件名称: test.sh
# 功能: Oracle-first + MT-as-diagnosis 自动化修复 Prompt 生成脚本
#
# 用法 1：首次评估，全量 Oracle + 失败相关 MT
#   ./test.sh <待测试程序路径> all
#
# 用法 2：后续修复，首个 Oracle 失败 + 相关 MT
#   ./test.sh <待测试程序路径>
#
# 示例：
#   ./test.sh ./median-test/11/median.exe all
#   ./test.sh ./median-test/11/median.exe

ulimit -t 10

TARGET_PROGRAM="$1"
RUN_MODE="${2:-first_fail}"

if [ -z "$TARGET_PROGRAM" ]; then
    echo "ERROR: 未提供待测试程序。"
    exit 1
fi

if [ ! -x "$TARGET_PROGRAM" ]; then
    echo "ERROR: 待测试程序不存在或不可执行：$TARGET_PROGRAM"
    exit 1
fi

# =====================================================================
# 全局数据结构
# =====================================================================

declare -A TC_INPUT
declare -A TC_EXPECT
declare -A TC_HINT
declare -A TC_RAW
declare -A TC_ACTUAL
declare -A TC_PASS
declare -A TC_RAN

TC_ORDER=(
    "测试用例1"
    "测试用例2"
    "测试用例3"
    "测试用例4"
    "测试用例5"
    "测试用例6"
    "测试用例7"
    "测试用例8"
)

ORACLE_ALL_REPORT=""
FAILED_TC_LIST=()
ANY_FAILED_ORACLE=0

RELATED_MT_REPORT=""

# =====================================================================
# 提取中位数
# 从如下输出：
#   Please enter 3 numbers separated by spaces > 6 is the median
# 提取：
#   6
# 如果没有匹配到，返回 null
# =====================================================================

extract_median() {
    local raw_output="$1"
    local val

    val=$(printf '%s' "$raw_output" \
        | tr -d '\r' \
        | tr '\n' ' ' \
        | sed -nE 's/.*>[[:space:]]*([-+]?[0-9]+)[[:space:]]+is the median.*/\1/p')

    if [ -z "$val" ]; then
        echo "null"
    else
        echo "$val"
    fi
}

# =====================================================================
# 注册 Oracle 测试用例
# =====================================================================

register_test_cases() {
    TC_INPUT["测试用例1"]="2 6 8"
    TC_EXPECT["测试用例1"]="6"
    TC_HINT["测试用例1"]="中位数输出错误，请检查三数比较和赋值逻辑。"

    TC_INPUT["测试用例2"]="8 2 6"
    TC_EXPECT["测试用例2"]="6"
    TC_HINT["测试用例2"]="中位数输出错误。该输入对应 a=8, b=2, c=6，此时 c 是中位数，程序可能漏掉了某个排列分支。"

    TC_INPUT["测试用例3"]="6 8 2"
    TC_EXPECT["测试用例3"]="6"
    TC_HINT["测试用例3"]="中位数输出错误，请检查三数比较和赋值逻辑。"

    TC_INPUT["测试用例4"]="11 13 7"
    TC_EXPECT["测试用例4"]="11"
    TC_HINT["测试用例4"]="中位数输出错误，请检查平移后数值大小关系是否被正确处理。"

    TC_INPUT["测试用例5"]="3 3 -4"
    TC_EXPECT["测试用例5"]="3"
    TC_HINT["测试用例5"]="中位数输出错误，请检查重复值和负数的处理逻辑。"

    TC_INPUT["测试用例6"]="-3 -3 4"
    TC_EXPECT["测试用例6"]="-3"
    TC_HINT["测试用例6"]="中位数输出错误，请检查重复值和负数的处理逻辑。"

    TC_INPUT["测试用例7"]="0 1 -1"
    TC_EXPECT["测试用例7"]="0"
    TC_HINT["测试用例7"]="中位数输出错误，请检查正数、负数和零混合时的比较逻辑。"

    TC_INPUT["测试用例8"]="0 5 -5"
    TC_EXPECT["测试用例8"]="0"
    TC_HINT["测试用例8"]="中位数输出错误，请检查程序是否误选了最大值或最小值。"
}

# =====================================================================
# 运行指定 Oracle 测试用例
# 注意：
# - 同一个测试用例只运行一次，避免重复执行目标程序
# - 结果保存在 TC_RAW / TC_ACTUAL / TC_PASS 中
# =====================================================================

run_tc_by_id() {
    local tc_id="$1"

    if [ "${TC_RAN[$tc_id]}" = "1" ]; then
        return
    fi

    local input_data="${TC_INPUT[$tc_id]}"
    local expected="${TC_EXPECT[$tc_id]}"
    local raw_output
    local actual

    raw_output=$(printf '%s\n' "$input_data" | "$TARGET_PROGRAM" | tr -d '\r')
    actual=$(extract_median "$raw_output")

    TC_RAW["$tc_id"]="$raw_output"
    TC_ACTUAL["$tc_id"]="$actual"
    TC_RAN["$tc_id"]="1"

    if [ "$actual" = "$expected" ]; then
        TC_PASS["$tc_id"]="1"
    else
        TC_PASS["$tc_id"]="0"
    fi
}

# =====================================================================
# 生成 Oracle 全量报告中的一行
# =====================================================================

append_oracle_all_report() {
    local tc_id="$1"

    local input_data="${TC_INPUT[$tc_id]}"
    local expected="${TC_EXPECT[$tc_id]}"
    local actual="${TC_ACTUAL[$tc_id]}"
    local raw_output="${TC_RAW[$tc_id]}"
    local hint="${TC_HINT[$tc_id]}"

    if [ "${TC_PASS[$tc_id]}" = "1" ]; then
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}[$tc_id]: 满足。输入='$input_data'，期望中位数='$expected'，实际中位数='$actual'。"$'\n'
    else
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}【$tc_id】: 失败！"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [测试输入]: $input_data"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [期望中位数]: $expected"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [实际中位数]: $actual"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [实际完整输出]: $raw_output"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [修复提示]: $hint"$'\n\n'
    fi
}

# =====================================================================
# 根据失败输入和 Oracle 期望，生成更具体的定位提示
# =====================================================================

describe_failed_input() {
    local input_data="$1"
    local expected="$2"

    local a b c
    read -r a b c <<< "$input_data"

    local pos=""

    if [ "$a" = "$expected" ]; then
        pos="${pos}a "
    fi

    if [ "$b" = "$expected" ]; then
        pos="${pos}b "
    fi

    if [ "$c" = "$expected" ]; then
        pos="${pos}c "
    fi

    if [ -z "$pos" ]; then
        echo "失败输入可记为 a=$a, b=$b, c=$c。Oracle 期望中位数为 $expected。请检查该数值应作为中位数时的判断分支。"
    else
        echo "失败输入可记为 a=$a, b=$b, c=$c。Oracle 期望中位数为 $expected，对应变量位置为：$pos。请重点检查这些变量作为中位数时的条件分支。"
    fi
}

# =====================================================================
# 添加一个“与失败 Oracle 用例相关”的 MT 解释
# 只有当 failed_tc 等于 source_tc 或 follow_tc 时，才加入报告。
# =====================================================================

append_related_mr_if_match() {
    local failed_tc="$1"
    local mr_name="$2"
    local source_tc="$3"
    local follow_tc="$4"
    local check_script="$5"
    local mr_explain="$6"
    local diagnosis="$7"

    if [ "$failed_tc" != "$source_tc" ] && [ "$failed_tc" != "$follow_tc" ]; then
        return
    fi

    # 为了生成相关 MT 信息，需要保证相关两个 Oracle 用例都已经运行
    run_tc_by_id "$source_tc"
    run_tc_by_id "$follow_tc"

    local ts="${TC_INPUT[$source_tc]}"
    local tf="${TC_INPUT[$follow_tc]}"

    local es="${TC_EXPECT[$source_tc]}"
    local ef="${TC_EXPECT[$follow_tc]}"

    local ns="${TC_ACTUAL[$source_tc]}"
    local nf="${TC_ACTUAL[$follow_tc]}"

    local o1="${TC_RAW[$source_tc]}"
    local o2="${TC_RAW[$follow_tc]}"

    local mt_result="未知"
    if python "$check_script" "$o1" "$o2" > /dev/null 2>&1; then
        mt_result="满足"
    else
        mt_result="违反"
    fi

    local failed_input="${TC_INPUT[$failed_tc]}"
    local failed_expected="${TC_EXPECT[$failed_tc]}"
    local dynamic_hint
    dynamic_hint=$(describe_failed_input "$failed_input" "$failed_expected")

    RELATED_MT_REPORT="${RELATED_MT_REPORT}【相关 MT：$mr_name】"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [关联 Oracle 用例]: $source_tc 和 $follow_tc"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [源测试输入]: $ts"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [源 Oracle 期望中位数]: $es"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [源实际中位数]: $ns"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [衍生测试输入]: $tf"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [衍生 Oracle 期望中位数]: $ef"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [衍生实际中位数]: $nf"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [MT 判定结果]: $mt_result"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [MT 关系说明]: $mr_explain"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [Oracle 失败定位]: $dynamic_hint"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [诊断含义]: $diagnosis"$'\n\n'
}

# =====================================================================
# 为指定失败 Oracle 用例构造相关 MT 解释
# =====================================================================

build_related_mt_for_tc() {
    local failed_tc="$1"

    append_related_mr_if_match \
        "$failed_tc" \
        "排列不变性" \
        "测试用例1" \
        "测试用例2" \
        "./median-test/tests/medianMR1.py" \
        "测试用例2 是测试用例1 的排列变换。三个数的中位数与输入顺序无关，因此二者的正确中位数应保持一致。根据 Oracle，两个用例的正确中位数都应为 6。" \
        "该信息说明 Oracle 失败很可能与输入顺序有关。程序可能遗漏了某个排列分支，或某个 if/else 条件写错，导致特定排列下 median 没有被正确赋值。"

    append_related_mr_if_match \
        "$failed_tc" \
        "平移等价性" \
        "测试用例3" \
        "测试用例4" \
        "./median-test/tests/medianMR2.py" \
        "测试用例4 是在测试用例3 的每个输入数字上同时加 5 得到的。三数中位数也应该相应加 5。" \
        "该信息主要用于检查程序是否真正依据数值大小关系计算中位数，而不是依赖固定位置、错误偏移或不完整条件。"

    append_related_mr_if_match \
        "$failed_tc" \
        "取反等价性" \
        "测试用例5" \
        "测试用例6" \
        "./median-test/tests/medianMR3.py" \
        "测试用例6 是测试用例5 的每个输入数字取相反数得到的。输出中位数也应变成原中位数的相反数。" \
        "该信息主要用于检查程序对负数、重复值以及大小关系反转的处理是否正确。"

    append_related_mr_if_match \
        "$failed_tc" \
        "极值拉伸等价性" \
        "测试用例7" \
        "测试用例8" \
        "./median-test/tests/medianMR1.py" \
        "测试用例8 是将测试用例7 的最大值变得更大、最小值变得更小，而中间值保持不变得到的。中位数应保持不变。" \
        "该信息主要用于检查程序是否错误选择了最大值或最小值，而不是选择中间值。"
}

# =====================================================================
# first_fail 模式：输出当前失败 Oracle + 相关 MT
# =====================================================================

emit_first_fail_prompt() {
    local failed_tc="$1"

    RELATED_MT_REPORT=""
    build_related_mt_for_tc "$failed_tc"

    local input_data="${TC_INPUT[$failed_tc]}"
    local expected="${TC_EXPECT[$failed_tc]}"
    local actual="${TC_ACTUAL[$failed_tc]}"
    local raw_output="${TC_RAW[$failed_tc]}"
    local hint="${TC_HINT[$failed_tc]}"

    cat <<EOF
请帮我修复代码中的 Bug。

程序功能：
该程序读取 3 个整数，并输出其中的中位数。

重要说明：
1. Oracle 测试是最高优先级，表示具体输入的正确输出。
2. MT 蜕变关系只用于解释当前 Oracle 失败背后的逻辑缺陷，不替代 Oracle 的期望输出。
3. 请不要修改、删除或添加任何交互式 printf 提示语。
4. 请不要针对测试用例硬编码。
5. 请修复通用的三数中位数计算逻辑。

================ 当前失败 Oracle ================
【$failed_tc】: 失败！

[测试输入]:
$input_data

[期望中位数]:
$expected

[实际中位数]:
$actual

[实际完整输出]:
$raw_output

[修复提示]:
$hint

================ 相关 MT 诊断解释 ================
下面的 MT 信息只用于解释当前 Oracle 失败为什么发生，以及它指向哪类逻辑缺陷。

$RELATED_MT_REPORT

================ 修复要求 ================
请根据当前 Oracle 失败和相关 MT 解释，定位程序中的根本逻辑缺陷。
请优先考虑使用清晰、完整、通用的三数中位数算法，例如：
1. 对三个数排序后输出中间值；
2. 或使用完整可靠的条件判断，覆盖所有排列情况和相等情况。

请返回修复后的完整 C 代码。
EOF
}

# =====================================================================
# all 模式：输出全部 Oracle + 失败 Oracle 相关 MT
# =====================================================================

emit_all_prompt() {
    RELATED_MT_REPORT=""

    local tc
    for tc in "${FAILED_TC_LIST[@]}"; do
        build_related_mt_for_tc "$tc"
    done

    cat <<EOF
请帮我修复代码中的 Bug。

程序功能：
该程序读取 3 个整数，并输出其中的中位数。

重要说明：
1. Oracle 测试是最高优先级，表示具体输入的正确输出。
2. MT 蜕变关系只用于解释失败 Oracle 用例背后的逻辑缺陷，不替代 Oracle 的期望输出。
3. 请不要修改、删除或添加任何交互式 printf 提示语。
4. 请不要针对测试用例硬编码。
5. 请修复通用的三数中位数计算逻辑。

================ Oracle 全量测试结果 ================
下面列出所有 Oracle 测试用例的结果，用于提供全局测试表现。

$ORACLE_ALL_REPORT

================ 失败 Oracle 相关的 MT 诊断解释 ================
下面只列出与失败 Oracle 用例直接相关的 MT 信息。
这些信息用于辅助定位逻辑缺陷，不作为独立修复目标。

$RELATED_MT_REPORT

================ 修复要求 ================
请综合 Oracle 全量测试结果和相关 MT 诊断解释，定位程序中的根本逻辑缺陷。
请优先考虑使用清晰、完整、通用的三数中位数算法，例如：
1. 对三个数排序后输出中间值；
2. 或使用完整可靠的条件判断，覆盖所有排列情况和相等情况。

请返回修复后的完整 C 代码。
EOF
}

# =====================================================================
# 主流程
# =====================================================================

register_test_cases

if [ "$RUN_MODE" = "all" ]; then
    # 首次评估：运行所有 Oracle，用全量 Oracle 报告保留全局视角
    for tc in "${TC_ORDER[@]}"; do
        run_tc_by_id "$tc"
        append_oracle_all_report "$tc"

        if [ "${TC_PASS[$tc]}" = "0" ]; then
            ANY_FAILED_ORACLE=1
            FAILED_TC_LIST+=("$tc")
        fi
    done

    if [ "$ANY_FAILED_ORACLE" -eq 1 ]; then
        emit_all_prompt
        exit 1
    fi

else
    # 后续修复：首个 Oracle 失败即退出，只输出该失败及相关 MT
    for tc in "${TC_ORDER[@]}"; do
        run_tc_by_id "$tc"

        if [ "${TC_PASS[$tc]}" = "0" ]; then
            emit_first_fail_prompt "$tc"
            exit 1
        fi
    done
fi

echo "yes"
exit 0