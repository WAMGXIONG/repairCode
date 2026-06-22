#!/bin/bash
# 开发人员: wangxiong
# 文件名称: test.sh
# 功能: Oracle-first + 轻量 MT 定位线索 Prompt 生成脚本
# 程序对象: checksum 程序
#
# 用法 1：首次评估，全量 Oracle + 失败用例相关 MT 线索
#   ./test.sh <待测试程序路径> all
#
# 用法 2：后续修复，首个失败 Oracle + 相关 MT 线索
#   ./test.sh <待测试程序路径>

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
declare -A MT_ADDED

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
RELATED_MT_REPORT=""
ANY_FAILED_ORACLE=0
FAILED_TC_LIST=()

# =====================================================================
# 从完整输出中提取 checksum 结果
#
# 例如完整输出：
#   Enter an abitrarily long string, ending with carriage return > Check sum is <
#
# 提取结果：
#   <
#
# 如果没有匹配到，返回 null
# =====================================================================

extract_checksum() {
    local raw_output="$1"
    local val

    val=$(printf '%s' "$raw_output" \
        | tr -d '\r' \
        | tr '\n' ' ' \
        | sed -nE 's/.*Check sum is[[:space:]]*([^[:space:]]+).*/\1/p')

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
    TC_INPUT["测试用例1"]="hello world"
    TC_EXPECT["测试用例1"]="<"
    TC_HINT["测试用例1"]="常规字符串测试。期望程序输出 <。请检查 checksum 的字符读取、ASCII 累加和取模逻辑。"

    TC_INPUT["测试用例2"]="world hello"
    TC_EXPECT["测试用例2"]="<"
    TC_HINT["测试用例2"]="常规字符串测试。期望程序输出 <。该输入与测试用例1只是字符排列不同，若结果不同，可能说明程序错误依赖字符顺序。"

    TC_INPUT["测试用例3"]="hello"
    TC_EXPECT["测试用例3"]="4"
    TC_HINT["测试用例3"]="常规字符串测试。期望程序输出 4。请检查 checksum 的 ASCII 累加和对 64 取模逻辑。"

    TC_INPUT["测试用例4"]="he@llo"
    TC_EXPECT["测试用例4"]="4"
    TC_HINT["测试用例4"]="常规字符串测试。期望程序输出 4。插入 ASCII 为 64 的 @ 后，sum % 64 应保持不变。"

    TC_INPUT["测试用例5"]="affffffffc"
    TC_EXPECT["测试用例5"]="T"
    TC_HINT["测试用例5"]="常规字符串测试。期望程序输出 T。请检查是否正确累加了所有字符的 ASCII 值。"

    TC_INPUT["测试用例6"]="bffffffffb"
    TC_EXPECT["测试用例6"]="T"
    TC_HINT["测试用例6"]="常规字符串测试。期望程序输出 T。该输入与测试用例5的字符总和相同，请检查累加逻辑。"

    TC_INPUT["测试用例7"]="wang xiong"
    TC_EXPECT["测试用例7"]="R"
    TC_HINT["测试用例7"]="常规字符串测试。期望程序输出 R。请检查程序是否正确处理空格字符。"

    TC_INPUT["测试用例8"]="wang\`xiong"
    TC_EXPECT["测试用例8"]="R"
    TC_HINT["测试用例8"]="常规字符串测试。期望程序输出 R。空格与反引号 ASCII 相差 64，取模后应保持一致，请检查特殊字符处理逻辑。"
}

# =====================================================================
# 运行单个 Oracle 测试用例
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

    raw_output=$(printf '%s\n' "$input_data" | "$TARGET_PROGRAM" | tr -d '\r' | tr '\n' ' ')
    actual=$(extract_checksum "$raw_output")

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
# 生成完整期望输出
# =====================================================================

expected_full_output() {
    local checksum="$1"
    echo "Enter an abitrarily long string, ending with carriage return > Check sum is $checksum"
}

# =====================================================================
# all 模式下追加 Oracle 全量报告
# 保留 Oracle-only 风格，避免 MT 信息喧宾夺主
# =====================================================================

append_oracle_all_report() {
    local tc_id="$1"

    local input_data="${TC_INPUT[$tc_id]}"
    local expected="${TC_EXPECT[$tc_id]}"
    local actual="${TC_ACTUAL[$tc_id]}"
    local raw_output="${TC_RAW[$tc_id]}"
    local hint="${TC_HINT[$tc_id]}"
    local expected_full

    expected_full=$(expected_full_output "$expected")

    if [ "${TC_PASS[$tc_id]}" = "1" ]; then
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}[$tc_id]: 满足。输入='$input_data', 正确输出了期望结果 '$expected_full'。"$'\n'
    else
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}【$tc_id】: 失败！"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [测试输入]: $input_data"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [期望输出]: $expected_full"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [实际完整输出]: $raw_output"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [实际提取输出]: $actual"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [修复提示]: $hint"$'\n\n'
    fi
}

# =====================================================================
# 轻量 MT 线索：字符排列不变性
# 关联测试用例1 和 测试用例2
# =====================================================================

add_mt_permutation_hint() {
    local failed_tc="$1"
    local key="字符排列不变性"

    if [ "${MT_ADDED[$key]}" = "1" ]; then
        return
    fi

    run_tc_by_id "测试用例1"
    run_tc_by_id "测试用例2"

    RELATED_MT_REPORT="${RELATED_MT_REPORT}- $failed_tc 与相关用例存在字符排列不变性。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  测试用例1: 输入 '${TC_INPUT["测试用例1"]}', 期望 checksum '${TC_EXPECT["测试用例1"]}', 实际 checksum '${TC_ACTUAL["测试用例1"]}'。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  测试用例2: 输入 '${TC_INPUT["测试用例2"]}', 期望 checksum '${TC_EXPECT["测试用例2"]}', 实际 checksum '${TC_ACTUAL["测试用例2"]}'。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  定位线索：checksum 是字符 ASCII 码求和后对 64 取模，字符排列顺序不应影响结果。若该组失败，程序可能错误依赖字符顺序，或没有正确累加所有字符。"$'\n'

    MT_ADDED[$key]="1"
}

# =====================================================================
# 轻量 MT 线索：插入 @ 不变性
# 关联测试用例3 和 测试用例4
# =====================================================================

add_mt_at_insert_hint() {
    local failed_tc="$1"
    local key="字符无感插入"

    if [ "${MT_ADDED[$key]}" = "1" ]; then
        return
    fi

    run_tc_by_id "测试用例3"
    run_tc_by_id "测试用例4"

    RELATED_MT_REPORT="${RELATED_MT_REPORT}- $failed_tc 与相关用例存在字符无感插入关系。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  测试用例3: 输入 '${TC_INPUT["测试用例3"]}', 期望 checksum '${TC_EXPECT["测试用例3"]}', 实际 checksum '${TC_ACTUAL["测试用例3"]}'。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  测试用例4: 输入 '${TC_INPUT["测试用例4"]}', 期望 checksum '${TC_EXPECT["测试用例4"]}', 实际 checksum '${TC_ACTUAL["测试用例4"]}'。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  定位线索：字符 @ 的 ASCII 值为 64，加入 @ 后，sum % 64 应保持不变。若该组失败，程序可能没有正确执行 ASCII 累加或对 64 取模。"$'\n'

    MT_ADDED[$key]="1"
}

# =====================================================================
# 轻量 MT 线索：内部常量抵消
# 关联测试用例5 和 测试用例6
# =====================================================================

add_mt_internal_cancel_hint() {
    local failed_tc="$1"
    local key="内部常量抵消"

    if [ "${MT_ADDED[$key]}" = "1" ]; then
        return
    fi

    run_tc_by_id "测试用例5"
    run_tc_by_id "测试用例6"

    RELATED_MT_REPORT="${RELATED_MT_REPORT}- $failed_tc 与相关用例存在内部常量抵消关系。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  测试用例5: 输入 '${TC_INPUT["测试用例5"]}', 期望 checksum '${TC_EXPECT["测试用例5"]}', 实际 checksum '${TC_ACTUAL["测试用例5"]}'。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  测试用例6: 输入 '${TC_INPUT["测试用例6"]}', 期望 checksum '${TC_EXPECT["测试用例6"]}', 实际 checksum '${TC_ACTUAL["测试用例6"]}'。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  定位线索：两个输入长度相同，且一个字符 ASCII 增加 1、另一个字符 ASCII 减少 1，总 ASCII 和不变。若该组失败，程序可能没有正确累加每个字符，或者错误跳过了某些字符。"$'\n'

    MT_ADDED[$key]="1"
}

# =====================================================================
# 轻量 MT 线索：等距字符替换
# 关联测试用例7 和 测试用例8
# =====================================================================

add_mt_equal_distance_hint() {
    local failed_tc="$1"
    local key="等距字符替换"

    if [ "${MT_ADDED[$key]}" = "1" ]; then
        return
    fi

    run_tc_by_id "测试用例7"
    run_tc_by_id "测试用例8"

    RELATED_MT_REPORT="${RELATED_MT_REPORT}- $failed_tc 与相关用例存在等距字符替换关系。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  测试用例7: 输入 '${TC_INPUT["测试用例7"]}', 期望 checksum '${TC_EXPECT["测试用例7"]}', 实际 checksum '${TC_ACTUAL["测试用例7"]}'。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  测试用例8: 输入 '${TC_INPUT["测试用例8"]}', 期望 checksum '${TC_EXPECT["测试用例8"]}', 实际 checksum '${TC_ACTUAL["测试用例8"]}'。"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  定位线索：空格字符 ASCII 为 32，反引号字符 ASCII 为 96，二者相差 64，因此替换后 sum % 64 应保持不变。若该组失败，程序可能错误过滤空格或特殊字符。"$'\n'

    MT_ADDED[$key]="1"
}

# =====================================================================
# 根据失败 Oracle 用例添加相关 MT 线索
# 注意：
# - 只添加失败用例相关的 MT
# - 不输出无关 MT
# - 不输出“MT 判定结果”
# - 不把 MT 作为独立修复目标
# =====================================================================

build_related_mt_for_tc() {
    local failed_tc="$1"

    case "$failed_tc" in
        "测试用例1"|"测试用例2")
            add_mt_permutation_hint "$failed_tc"
            ;;
        "测试用例3"|"测试用例4")
            add_mt_at_insert_hint "$failed_tc"
            ;;
        "测试用例5"|"测试用例6")
            add_mt_internal_cancel_hint "$failed_tc"
            ;;
        "测试用例7"|"测试用例8")
            add_mt_equal_distance_hint "$failed_tc"
            ;;
    esac
}

# =====================================================================
# 输出 first_fail 模式 Prompt
# =====================================================================

emit_first_fail_prompt() {
    local failed_tc="$1"

    RELATED_MT_REPORT=""
    unset MT_ADDED
    declare -g -A MT_ADDED

    build_related_mt_for_tc "$failed_tc"

    local input_data="${TC_INPUT[$failed_tc]}"
    local expected="${TC_EXPECT[$failed_tc]}"
    local actual="${TC_ACTUAL[$failed_tc]}"
    local raw_output="${TC_RAW[$failed_tc]}"
    local hint="${TC_HINT[$failed_tc]}"
    local expected_full

    expected_full=$(expected_full_output "$expected")

    cat <<EOF
请帮我修复代码中的 Bug。程序没有通过下面的 Oracle 测试用例：

【$failed_tc】: 失败！
  [测试输入]: $input_data
  [期望输出]: $expected_full
  [实际完整输出]: $raw_output
  [实际提取输出]: $actual
  [修复提示]: $hint

附加定位线索：
以下信息仅用于解释失败原因，不构成新的修复目标；如果与 Oracle 期望冲突，请以 Oracle 为准。
$RELATED_MT_REPORT

请不要修改交互式提示语，不要硬编码测试用例。
请修复通用的 checksum 逻辑：读取完整输入字符串，累加所有字符的 ASCII 值，对 64 取模，并输出对应的 checksum 字符。
请返回修复后的完整 C 代码。
EOF
}

# =====================================================================
# 输出 all 模式 Prompt
# =====================================================================

emit_all_prompt() {
    RELATED_MT_REPORT=""
    unset MT_ADDED
    declare -g -A MT_ADDED

    local tc
    for tc in "${FAILED_TC_LIST[@]}"; do
        build_related_mt_for_tc "$tc"
    done

    cat <<EOF
请帮我修复代码中的 Bug。这是待修复程序在所有测试用例上的首次全量测试报告，包含了所有通过和失败的详细情况：

该程序的功能是实现 checksum 校验和：
读取一行任意长度字符串，累加所有输入字符的 ASCII 值，对 64 取模，并输出对应的 checksum 字符。

请注意：
下面提供的实际输出已由测试脚本提取和整理。
请假定程序中的交互式 printf 提示语是正确的，不要尝试修改、删除或添加提示语。

================ Oracle 全量测试结果 ================
$ORACLE_ALL_REPORT
附加定位线索：
以下信息仅用于解释失败原因，不构成新的修复目标；如果与 Oracle 期望冲突，请以 Oracle 为准。
$RELATED_MT_REPORT

请根据上述 Oracle 测试结果修复代码中的逻辑漏洞。
请不要修改交互式提示语，不要硬编码测试用例。
请修复通用的 checksum 逻辑，并返回修复后的完整 C 代码。
EOF
}

# =====================================================================
# 主流程
# =====================================================================

register_test_cases

if [ "$RUN_MODE" = "all" ]; then
    # 首次评估：运行所有 Oracle，用全量 Oracle 保留全局视角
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
    # 后续修复：首个 Oracle 失败即退出，只输出该失败和相关 MT 线索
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