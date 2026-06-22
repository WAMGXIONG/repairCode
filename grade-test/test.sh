#!/bin/bash
# 开发人员: wangxiong
# 文件名称: test.sh
# 功能: Oracle-first + MT-as-diagnosis 自动化修复 Prompt 生成脚本（Grade 版本）
#
# 用法 1：首次评估，全量 Oracle + 失败相关 MT
#   ./test.sh <待测试程序路径> all
#
# 用法 2：后续修复，首个 Oracle 失败 + 相关 MT
#   ./test.sh <待测试程序路径>
#
# 示例：
#   ./test.sh ./grade-test/1/grade.exe all
#   ./test.sh ./grade-test/1/grade.exe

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
# 提取 Grade 等级
#
# 支持如下输出：
#   Student has an A grade
#   Student has a B grade
#   Student has failed the course
#
# 提取：
#   A / B / C / D / F
# 如果没有匹配到，返回 null
# =====================================================================

extract_grade() {
    local raw_output="$1"
    local text
    local val

    text=$(printf '%s' "$raw_output" | tr -d '\r' | tr '\n' ' ')

    # 与原 Oracle 脚本保持一致：只要输出中出现“等级字母 + grade”，
    # 就提取该等级，不强制要求前面必须是固定的 Student has a/an 格式。
    val=$(printf '%s' "$text" | grep -oP '[A-D](?=[[:space:]]+grade)' | head -n 1)

    if [ -n "$val" ]; then
        echo "$val"
    elif printf '%s' "$text" | grep -qiE 'failed[[:space:]]+the[[:space:]]+course'; then
        echo "F"
    else
        echo "null"
    fi
}

# =====================================================================
# 注册 Oracle 测试用例
# 输入格式：A线 B线 C线 D线 学生成绩
# =====================================================================

register_test_cases() {
    TC_INPUT["测试用例1"]="85 75 65 55 70"
    TC_EXPECT["测试用例1"]="C"
    TC_HINT["测试用例1"]="成绩 70 达到 C 线 65，但未达到 B 线 75，应输出 C 级。请检查条件分支顺序、比较符号以及 C 级分支是否正确。"

    TC_INPUT["测试用例2"]="75 65 55 45 60"
    TC_EXPECT["测试用例2"]="C"
    TC_HINT["测试用例2"]="成绩 60 达到 C 线 55，但未达到 B 线 65，应输出 C 级。该用例与测试用例1为整体平移关系，请检查程序是否只依据相对大小判断等级。"

    TC_INPUT["测试用例3"]="90 80 70 60 75"
    TC_EXPECT["测试用例3"]="C"
    TC_HINT["测试用例3"]="成绩 75 达到 C 线 70，但未达到 B 线 80，应输出 C 级。请检查 C 级区间判断是否被 B 级或 D 级分支错误覆盖。"

    TC_INPUT["测试用例4"]="72 64 56 48 60"
    TC_EXPECT["测试用例4"]="C"
    TC_HINT["测试用例4"]="成绩 60 达到 C 线 56，但未达到 B 线 64，应输出 C 级。该用例与测试用例3为整体缩放关系，请检查代码是否依赖固定阈值或错误偏移。"

    TC_INPUT["测试用例5"]="90 80 70 60 65"
    TC_EXPECT["测试用例5"]="D"
    TC_HINT["测试用例5"]="成绩 65 达到 D 线 60，但未达到 C 线 70，应输出 D 级。请检查 D 级分支和 failed 分支的边界。"

    TC_INPUT["测试用例6"]="90 80 70 60 85"
    TC_EXPECT["测试用例6"]="B"
    TC_HINT["测试用例6"]="成绩 85 达到 B 线 80，但未达到 A 线 90，应输出 B 级。该用例与测试用例5构成分数单调递增关系，请检查成绩提高后等级是否可能被错误降低。"

    TC_INPUT["测试用例7"]="85 75 65 55 78"
    TC_EXPECT["测试用例7"]="B"
    TC_HINT["测试用例7"]="成绩 78 达到 B 线 75，但未达到 A 线 85，应输出 B 级。请检查 B 级分支判断。"

    TC_INPUT["测试用例8"]="98 75 65 55 78"
    TC_EXPECT["测试用例8"]="B"
    TC_HINT["测试用例8"]="成绩 78 达到 B 线 75，但未达到 A 线 98，应输出 B 级。该用例只是拉高未达到的 A 线，正确等级不应改变。"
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
    actual=$(extract_grade "$raw_output")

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
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}[$tc_id]: 满足。输入='$input_data'，期望等级='$expected'，实际等级='$actual'。"$'\n'
    else
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}【$tc_id】: 失败！"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [测试输入]: $input_data"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [期望等级]: $expected"$'\n'
        ORACLE_ALL_REPORT="${ORACLE_ALL_REPORT}  [实际等级]: $actual"$'\n'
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

    local a_line b_line c_line d_line score
    read -r a_line b_line c_line d_line score <<< "$input_data"

    local expected_rule=""

    case "$expected" in
        "A")
            expected_rule="成绩应满足 score >= A线，因此应该进入 A 级分支。"
            ;;
        "B")
            expected_rule="成绩应满足 B线 <= score < A线，因此应该进入 B 级分支。"
            ;;
        "C")
            expected_rule="成绩应满足 C线 <= score < B线，因此应该进入 C 级分支。"
            ;;
        "D")
            expected_rule="成绩应满足 D线 <= score < C线，因此应该进入 D 级分支。"
            ;;
        "F")
            expected_rule="成绩应满足 score < D线，因此应该进入 failed 分支。"
            ;;
        *)
            expected_rule="Oracle 给出的期望等级为 $expected，请检查对应分支。"
            ;;
    esac

    echo "失败输入可记为 A线=$a_line, B线=$b_line, C线=$c_line, D线=$d_line, 成绩=$score。Oracle 期望等级为 $expected。$expected_rule 请重点检查 if/else-if 的判断顺序、边界等号以及比较对象是否写错。"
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

    local gs="${TC_ACTUAL[$source_tc]}"
    local gf="${TC_ACTUAL[$follow_tc]}"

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
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [源 Oracle 期望等级]: $es"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [源实际等级]: $gs"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [衍生测试输入]: $tf"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [衍生 Oracle 期望等级]: $ef"$'\n'
    RELATED_MT_REPORT="${RELATED_MT_REPORT}  [衍生实际等级]: $gf"$'\n'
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
        "整体平移" \
        "测试用例1" \
        "测试用例2" \
        "./grade-test/tests/gradeMR2.py" \
        "测试用例2 是在测试用例1 的 A、B、C、D 四个分数线和学生成绩上同时减 10 得到的。所有相对大小关系保持不变，因此正确等级应保持一致。根据 Oracle，两个用例的正确等级都应为 C。" \
        "该信息说明 Oracle 失败可能与程序错误依赖绝对分数值、固定阈值或错误边界有关。正确逻辑应比较 score 与输入的 A/B/C/D 分数线，而不是依赖写死的数值。"

    append_related_mr_if_match \
        "$failed_tc" \
        "整体缩放" \
        "测试用例3" \
        "测试用例4" \
        "./grade-test/tests/gradeMR2.py" \
        "测试用例4 是将测试用例3 的 A、B、C、D 四个分数线和学生成绩同时乘以 0.8 得到的。相对大小关系不变，因此正确等级应保持一致。根据 Oracle，两个用例的正确等级都应为 C。" \
        "该信息主要用于检查程序是否真正依据输入阈值之间的相对关系判断等级，而不是使用固定分数段、错误偏移或不完整条件。"

    append_related_mr_if_match \
        "$failed_tc" \
        "分数单调递增" \
        "测试用例5" \
        "测试用例6" \
        "./grade-test/tests/gradeMR1.py" \
        "测试用例5 和测试用例6 使用相同的 A、B、C、D 分数线，仅学生成绩从 65 提高到 85。成绩提高后，等级不应下降。根据 Oracle，测试用例5 应为 D，测试用例6 应为 B。" \
        "该信息主要用于检查 if/else-if 分支顺序是否从高等级到低等级依次判断，以及比较符号是否导致高分被错误归入低等级。"

    append_related_mr_if_match \
        "$failed_tc" \
        "无关高位阈值拉伸" \
        "测试用例7" \
        "测试用例8" \
        "./grade-test/tests/gradeMR2.py" \
        "测试用例8 是在测试用例7 的基础上仅将 A 线从 85 拉高到 98，学生成绩仍为 78，仍然达到 B 线且未达到 A 线。因此正确等级应保持为 B。" \
        "该信息主要用于检查程序是否只在必要区间内判断等级。若拉高未达到的 A 线影响了 B 级判断，说明代码可能存在条件嵌套错误、比较对象错误或分支顺序错误。"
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
该程序读取 A、B、C、D 四个递减分数线，以及一个学生成绩，并输出该学生的成绩等级。
通常判断逻辑应为：
1. score >= A线，输出 A；
2. score >= B线 且 score < A线，输出 B；
3. score >= C线 且 score < B线，输出 C；
4. score >= D线 且 score < C线，输出 D；
5. score < D线，输出 failed。

重要说明：
1. Oracle 测试是最高优先级，表示具体输入的正确输出。
2. MT 蜕变关系只用于解释当前 Oracle 失败背后的逻辑缺陷，不替代 Oracle 的期望输出。
3. 请不要修改、删除或添加任何交互式 printf 提示语。
4. 请不要针对测试用例硬编码。
5. 请修复通用的成绩等级判断逻辑。

================ 当前失败 Oracle ================
【$failed_tc】: 失败！

[测试输入：A线 B线 C线 D线 学生成绩]:
$input_data

[期望等级]:
$expected

[实际等级]:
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
请优先考虑使用清晰、完整、通用的等级判断逻辑，例如：
1. 按 A、B、C、D 从高到低依次判断；
2. 使用 >= 保留边界等号；
3. 最后的 else 分支处理 failed；
4. 不要修改原程序的交互式 printf 提示语。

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
该程序读取 A、B、C、D 四个递减分数线，以及一个学生成绩，并输出该学生的成绩等级。
通常判断逻辑应为：
1. score >= A线，输出 A；
2. score >= B线 且 score < A线，输出 B；
3. score >= C线 且 score < B线，输出 C；
4. score >= D线 且 score < C线，输出 D；
5. score < D线，输出 failed。

重要说明：
1. Oracle 测试是最高优先级，表示具体输入的正确输出。
2. MT 蜕变关系只用于解释失败 Oracle 用例背后的逻辑缺陷，不替代 Oracle 的期望输出。
3. 请不要修改、删除或添加任何交互式 printf 提示语。
4. 请不要针对测试用例硬编码。
5. 请修复通用的成绩等级判断逻辑。

================ Oracle 全量测试结果 ================
下面列出所有 Oracle 测试用例的结果，用于提供全局测试表现。

$ORACLE_ALL_REPORT

================ 失败 Oracle 相关的 MT 诊断解释 ================
下面只列出与失败 Oracle 用例直接相关的 MT 信息。
这些信息用于辅助定位逻辑缺陷，不作为独立修复目标。

$RELATED_MT_REPORT

================ 修复要求 ================
请综合 Oracle 全量测试结果和相关 MT 诊断解释，定位程序中的根本逻辑缺陷。
请优先考虑使用清晰、完整、通用的等级判断逻辑，例如：
1. 按 A、B、C、D 从高到低依次判断；
2. 使用 >= 保留边界等号；
3. 最后的 else 分支处理 failed；
4. 不要修改原程序的交互式 printf 提示语。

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
