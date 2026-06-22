#!/bin/bash
# 开发人员: wangxiong
# 创建时间: 2026/5/26 晚上20：26
# 文件名称: test.sh
# 功能: Oracle 自动化验证 + Oracle 场景修复 Prompt 生成脚本

ulimit -t 10

# =====================================================================
# Oracle 自动化验证脚本
# 用法 1：首次评估，全量运行
#   ./test.sh <待测试程序的路径> all
#
# 用法 2：后续修复，首错即退
#   ./test.sh <待测试程序的路径>
# =====================================================================

TARGET_PROGRAM="$1"
RUN_MODE="${2:-first_fail}"

if [ -z "$TARGET_PROGRAM" ]; then
    echo "ERROR: 未提供待测试程序。"
    exit 1
fi

ALL_REPORT=""
ANY_FAILED=0

# =====================================================================
# 根据期望最小值构造两种可接受的完整输出
# 注意：
# - 这两个期望输出只用于 Oracle 判定；
# - 生成给模型看的 Prompt 中只展示 expected_output1；
# - 不让模型把 number/numbers 这种提示语差异当作修复目标。
# =====================================================================

build_expected_output1() {
    local expected_min="$1"
    echo "Please enter 4 number separated by spaces > $expected_min is the smallest"
}

build_expected_output2() {
    local expected_min="$1"
    echo "Please enter 4 numbers separated by spaces > $expected_min is the smallest"
}

# =====================================================================
# first_fail 模式：生成单个失败 Oracle 的修复 Prompt
# =====================================================================

emit_first_fail_prompt() {
    local tc_name="$1"
    local input_data="$2"
    local expected="$3"
    local expected_display="$4"
    local raw_output="$5"
    local hint="$6"

cat <<EOF
请帮我修复代码中的 Bug。

程序功能：
该程序读取 4 个整数，并输出其中的最小值。

重要说明：
1. Oracle 测试是最高优先级，表示具体输入的正确输出。
2. 本脚本内部为了兼容原程序提示语，Oracle 判定时接受两种提示语形式；但这只是测试脚本的兼容处理，不是修复目标。
3. 请不要修改、删除或添加任何交互式 printf 提示语。
4. 提示语中的 number / numbers 等细微字符差异不是本次修复目标。
5. 请不要针对测试用例硬编码。
6. 请修复通用的 4 个整数最小值计算逻辑。

================ 当前失败 Oracle ================
【$tc_name】: 失败！

[测试输入]:
$input_data

[期望最小值]:
$expected

[期望完整输出示例]:
$expected_display

[实际完整输出]:
$raw_output

[修复提示]:
$hint

================ 修复要求 ================
请根据当前 Oracle 失败信息，定位程序中的根本逻辑缺陷。

请重点检查：
1. 最小值变量是否正确初始化；
2. 是否比较了全部 4 个输入变量；
3. 比较条件是否正确；
4. 是否能正确处理负数、重复值和最小值出现在任意位置的情况。

请不要修改 printf 提示语，提示语格式不是本次修复重点。
请返回修复后的完整 C 代码。
EOF
}

# =====================================================================
# all 模式：生成全量 Oracle 测试结果 Prompt
# =====================================================================

emit_all_prompt() {
cat <<EOF
请帮我修复代码中的 Bug。

程序功能：
该程序读取 4 个整数，并输出其中的最小值。

重要说明：
1. Oracle 测试是最高优先级，表示具体输入的正确输出。
2. 本脚本内部为了兼容原程序提示语，Oracle 判定时接受两种提示语形式；但这只是测试脚本的兼容处理，不是修复目标。
3. 请不要修改、删除或添加任何交互式 printf 提示语。
4. 提示语中的 number / numbers 等细微字符差异不是本次修复目标。
5. 请不要针对测试用例硬编码。
6. 请修复通用的 4 个整数最小值计算逻辑。

================ Oracle 全量测试结果 ================
下面列出所有 Oracle 测试用例的结果，用于提供全局测试表现。

$ALL_REPORT

================ 修复要求 ================
请综合上述 Oracle 全量测试结果，定位程序中的根本逻辑缺陷。

请重点检查：
1. 最小值变量是否正确初始化；
2. 是否比较了全部 4 个输入变量；
3. 比较条件是否正确；
4. 是否能正确处理负数、重复值和最小值出现在任意位置的情况。

请不要修改 printf 提示语，提示语格式不是本次修复重点。
请返回修复后的完整 C 代码。
EOF
}

# =====================================================================
# 核心测试函数：处理单个 Oracle 测试用例
# =====================================================================

check_test_case() {
    local tc_name="$1"
    local input_data="$2"
    local expected="$3"
    local fix_hint="$4"

    local expected_output1
    local expected_output2
    local actual_output

    expected_output1=$(build_expected_output1 "$expected")
    expected_output2=$(build_expected_output2 "$expected")

    # 运行目标程序，获取实际输出
    actual_output=$(printf '%s\n' "$input_data" | "$TARGET_PROGRAM" | tr -d '\r')

    # =================================================================
    # 判断逻辑保持原脚本不变：
    # 只要实际完整输出等于两种期望输出之一，就认为 Oracle 通过。
    # =================================================================
    if [ "$actual_output" == "$expected_output1" ] || [ "$actual_output" == "$expected_output2" ]; then
        # 测试通过
        if [ "$RUN_MODE" = "all" ]; then
            ALL_REPORT="${ALL_REPORT}[$tc_name]: 满足。输入='$input_data'，期望最小值='$expected'，实际完整输出='$actual_output'。"$'\n'
        fi
    else
        # 测试失败
        if [ "$RUN_MODE" = "all" ]; then
            ALL_REPORT="${ALL_REPORT}【$tc_name】: 失败！"$'\n'
            ALL_REPORT="${ALL_REPORT}  [测试输入]: $input_data"$'\n'
            ALL_REPORT="${ALL_REPORT}  [期望最小值]: $expected"$'\n'
            ALL_REPORT="${ALL_REPORT}  [期望完整输出示例]: $expected_output1"$'\n'
            ALL_REPORT="${ALL_REPORT}  [实际完整输出]: $actual_output"$'\n'
            ALL_REPORT="${ALL_REPORT}  [修复提示]: $fix_hint"$'\n\n'
            ANY_FAILED=1
        else
            emit_first_fail_prompt \
                "$tc_name" \
                "$input_data" \
                "$expected" \
                "$expected_output1" \
                "$actual_output" \
                "$fix_hint"
            exit 1
        fi
    fi
}

# =====================================================================
# 以下 8 个测试用例来源于之前的蜕变组 MG1 - MG4 的 ts 和 tf
# 已转为 Oracle 验证
# 输入格式：4 个整数
# 输出要求：输出 4 个整数中的最小值
# =====================================================================

check_test_case \
    "测试用例2" \
    "4 3 1 2" \
    "1" \
    "输出 4 个数中的最小值，请检查程序是否错误依赖输入位置或比较顺序。"

check_test_case \
    "测试用例4" \
    "7 6 9 8" \
    "6" \
    "输出 4 个数中的最小值，请检查基础比较逻辑。"

check_test_case \
    "测试用例6" \
    "8 2 4 6" \
    "2" \
    "输出 4 个数中的最小值，请检查输入整体倍增后最小值是否仍能被正确更新。"

check_test_case \
    "测试用例8" \
    "1 3 2 1" \
    "1" \
    "输出 4 个数中的最小值，请检查重复最小值以及更新条件是否严谨。"

# =====================================================================
# 结束处理：all 模式
# =====================================================================

if [ "$RUN_MODE" = "all" ]; then
    if [ "$ANY_FAILED" -eq 1 ]; then
        emit_all_prompt
        exit 1
    fi
fi

# 如果走到这里，说明 Oracle 全部通过。
echo "yes"
exit 0