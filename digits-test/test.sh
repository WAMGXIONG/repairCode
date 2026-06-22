#!/bin/bash
# 开发人员: wangxiong
# 文件名称: test.sh
# 功能: Oracle-first + MT-as-diagnosis 自动化修复 Prompt 生成脚本（digits 程序）
#
# 用法 1：首次评估，全量 Oracle + 失败相关 MT
#   ./test.sh <待测试程序路径> all
#
# 用法 2：后续修复，首个 Oracle 失败 + 相关 MT
#   ./test.sh <待测试程序路径>
#
# 示例：
#   ./test.sh ./digits-test/1/digits.exe all
#   ./test.sh ./digits-test/1/digits.exe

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
# 提取 digits 程序的数字输出
# 与原 Oracle 脚本保持一致：
#   1. 将完整输出压成一行
#   2. 提取其中所有整数，包括负数
#   3. 用空格连接成序列
#
# 例如：
#   Enter an integer > 5 4 3 2 1 That is all!
# 提取：
#   5 4 3 2 1
# =====================================================================

extract_digits() {
    local raw_output="$1"
    local val

    val=$(printf '%s' "$raw_output" \
        | tr -d '\r' \
        | tr '\n' ' ' \
        | grep -oE -- '-?[0-9]+' \
        | xargs)

    if [ -z "$val" ]; then
        echo "null"
    else
        echo "$val"
    fi
}

# =====================================================================
# 注册 Oracle 测试用例
# 输入：一个整数
# 期望：从低位到高位依次输出各位数字
# =====================================================================

register_test_cases() {
    TC_INPUT["测试用例1"]="12345"
    TC_EXPECT["测试用例1"]="5 4 3 2 1"
    TC_HINT["测试用例1"]="常规正整数提取测试。期望程序从低位到高位依次输出每一位数字。请检查循环遍历次数、取模取位逻辑和输出顺序。"

    TC_INPUT["测试用例2"]="-12345"
    TC_EXPECT["测试用例2"]="5 4 3 2 -1"
    TC_HINT["测试用例2"]="负数处理测试。按照 Oracle，负数从低位到高位输出时，除最后输出的最高位外，其它低位数字不应携带负号。请检查负数取模、除法更新和符号处理逻辑。"

    TC_INPUT["测试用例3"]="103501"
    TC_EXPECT["测试用例3"]="1 0 5 3 0 1"
    TC_HINT["测试用例3"]="包含数字 0 的测试。期望程序保留中间的 0，不能因为取模或循环条件错误而漏掉 0。"

    TC_INPUT["测试用例4"]="1035015"
    TC_EXPECT["测试用例4"]="5 1 0 5 3 0 1"
    TC_HINT["测试用例4"]="十进制左移加一位后的测试。期望新增的最低位先输出，后续数字序列与原数保持一致。请检查循环终止条件和每一位的提取。"

    TC_INPUT["测试用例5"]="8921"
    TC_EXPECT["测试用例5"]="1 2 9 8"
    TC_HINT["测试用例5"]="偶数位常规数测试。期望程序从低位到高位依次输出每一位数字。请检查是否漏掉最高位或最低位。"

    TC_INPUT["测试用例6"]="892"
    TC_EXPECT["测试用例6"]="2 9 8"
    TC_HINT["测试用例6"]="截断后的常规数测试。期望程序仍能正确输出所有数字。请检查循环边界和整数除法更新逻辑。"

    TC_INPUT["测试用例7"]="159753"
    TC_EXPECT["测试用例7"]="3 5 7 9 5 1"
    TC_HINT["测试用例7"]="排列组合测试 A。期望输出为输入数字的低位到高位顺序。请检查程序是否错误地按高位到低位输出或遗漏某些位。"

    TC_INPUT["测试用例8"]="357951"
    TC_EXPECT["测试用例8"]="1 5 9 7 5 3"
    TC_HINT["测试用例8"]="排列组合测试 B。期望输出为输入数字的低位到高位顺序。请检查程序是否错误地反转、截断或跳过数字。"
}

# =====================================================================
# 运行指定 Oracle 测试用例
# 注意：
# - 同一个测试用例只运行一次，避免重复执行目标程序
# - 结果保存在 TC_RAW / TC_ACTUAL / TC_PASS 中
# - Oracle 判定方式保持原脚本语义：实际提取序列包含期望序列即视为通过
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
    actual=$(extract_digits "$raw_output")

    TC_RAW["$tc_id"]="$raw_output"
    TC_ACTUAL["$tc_id"]="$actual"
    TC_RAN["$tc_id"]="1"

    if [[ "$actual" == *"$expected"* ]]; then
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
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}[$tc_id]: 满足。输入='$input_data'，期望输出序列包含='$expected'，实际提取输出='$actual'。"$'\n'
    else
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}【$tc_id】: 失败！"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [测试输入]: $input_data"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [期望输出序列包含]: $expected"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [实际提取输出]: $actual"$'\n'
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
    local actual="$3"

    if [[ "$input_data" == -* ]]; then
        echo "失败输入为负数 $input_data。Oracle 期望输出序列为 '$expected'，实际提取输出为 '$actual'。请重点检查负数取模、除法更新、符号保留位置以及是否错误地给每一位都加上负号。"
    elif [[ "$input_data" == *0* ]]; then
        echo "失败输入 $input_data 中包含数字 0。Oracle 期望输出序列为 '$expected'，实际提取输出为 '$actual'。请重点检查程序是否漏掉中间的 0，或循环终止条件是否过早结束。"
    else
        echo "失败输入为 $input_data。Oracle 期望输出序列为 '$expected'，实际提取输出为 '$actual'。请重点检查取模得到最低位、整数除法去掉最低位以及循环边界是否正确。"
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
    if [ -f "$check_script" ]; then
        if python "$check_script" "$o1" "$o2" > /dev/null 2>&1; then
            mt_result="满足"
        else
            mt_result="违反"
        fi
    else
        mt_result="无法判定（未找到 MT 检查脚本：$check_script）"
    fi

    local failed_input="${TC_INPUT[$failed_tc]}"
    local failed_expected="${TC_EXPECT[$failed_tc]}"
    local failed_actual="${TC_ACTUAL[$failed_tc]}"
    local dynamic_hint
    dynamic_hint=$(describe_failed_input "$failed_input" "$failed_expected" "$failed_actual")

    RELATED_MT_REPORT="${RELATED_MT_REPORT}【相关 MT：$mr_name】"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [关联 Oracle 用例]: $source_tc 和 $follow_tc"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [源测试输入]: $ts"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [源 Oracle 期望输出序列]: $es"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [源实际提取输出]: $ns"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [衍生测试输入]: $tf"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [衍生 Oracle 期望输出序列]: $ef"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [衍生实际提取输出]: $nf"$'\n'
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
        "符号不变性" \
        "测试用例1" \
        "测试用例2" \
        "./digits-test/tests/digitsMR1.py" \
        "测试用例2 是测试用例1 的负数版本。提取数字时，原数的正负号不应破坏各位数字的数值关系；结合 Oracle，需要特别注意负数最高位的符号处理。" \
        "该信息说明 Oracle 失败可能与负数处理有关。程序可能直接对负数反复取模，导致多个低位都带负号；也可能错误地丢失最高位符号。"

    append_related_mr_if_match \
        "$failed_tc" \
        "十进制左移位加法" \
        "测试用例3" \
        "测试用例4" \
        "./digits-test/tests/digitsMR2.py" \
        "测试用例4 是在测试用例3 的十进制低位追加数字 5 得到的。按低位到高位输出时，衍生输出应先出现 5，随后保持源输入的输出序列。" \
        "该信息主要用于检查程序是否正确使用 n % 10 提取最低位，并使用 n / 10 去掉最低位，以及是否保留输入中的数字 0。"

    append_related_mr_if_match \
        "$failed_tc" \
        "截断等价性" \
        "测试用例5" \
        "测试用例6" \
        "./digits-test/tests/digitsMR3.py" \
        "测试用例6 可以看作测试用例5 去掉最低位 1 后得到。按低位到高位输出时，源输出去掉第一个数字后，应与衍生输出一致。" \
        "该信息主要用于检查循环是否多输出、少输出，或者在整数除法更新时没有正确去掉最低位。"

    append_related_mr_if_match \
        "$failed_tc" \
        "反转性" \
        "测试用例7" \
        "测试用例8" \
        "./digits-test/tests/digitsMR4.py" \
        "测试用例8 的数字排列与测试用例7 构成反向关系。若程序按低位到高位输出，则两者输出序列应呈相应的反向对应。" \
        "该信息主要用于检查程序是否把输出顺序写成了高位到低位，或在处理多位数时发生了顺序反转错误。"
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
该程序读取一个整数，并按照从最低有效位到最高有效位的顺序输出该整数的各位数字。

重要说明：
1. Oracle 测试是最高优先级，表示具体输入的正确输出。
2. MT 蜕变关系只用于解释当前 Oracle 失败背后的逻辑缺陷，不替代 Oracle 的期望输出。
3. 判断修复是否成功只看 Oracle 是否全部通过。
4. 请不要修改、删除或添加任何交互式 printf 提示语。
5. 请不要针对测试用例硬编码。
6. 请修复通用的整数各位数字提取逻辑。

================ 当前失败 Oracle ================
【$failed_tc】: 失败！

[测试输入]:
$input_data

[期望输出序列包含]:
$expected

[实际提取输出]:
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
请优先检查：
1. 是否使用 n % 10 正确提取最低位；
2. 是否使用 n / 10 正确去掉最低位；
3. 循环终止条件是否会漏掉最高位或中间的 0；
4. 负数输入时符号是否按照 Oracle 期望处理。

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
该程序读取一个整数，并按照从最低有效位到最高有效位的顺序输出该整数的各位数字。

重要说明：
1. Oracle 测试是最高优先级，表示具体输入的正确输出。
2. MT 蜕变关系只用于解释失败 Oracle 用例背后的逻辑缺陷，不替代 Oracle 的期望输出。
3. 判断修复是否成功只看 Oracle 是否全部通过。
4. 请不要修改、删除或添加任何交互式 printf 提示语。
5. 请不要针对测试用例硬编码。
6. 请修复通用的整数各位数字提取逻辑。

================ Oracle 全量测试结果 ================
下面列出所有 Oracle 测试用例的结果，用于提供全局测试表现。

$ORACLE_ALL_REPORT

================ 失败 Oracle 相关的 MT 诊断解释 ================
下面只列出与失败 Oracle 用例直接相关的 MT 信息。
这些信息用于辅助定位逻辑缺陷，不作为独立修复目标。

$RELATED_MT_REPORT

================ 修复要求 ================
请综合 Oracle 全量测试结果和相关 MT 诊断解释，定位程序中的根本逻辑缺陷。
请优先检查：
1. 是否使用 n % 10 正确提取最低位；
2. 是否使用 n / 10 正确去掉最低位；
3. 循环终止条件是否会漏掉最高位或中间的 0；
4. 负数输入时符号是否按照 Oracle 期望处理。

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
