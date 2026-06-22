#!/bin/bash
# 开发人员: wangxiong
# 创建时间: 2026/5/20 下午16:18
# 文件名称: test.sh
ulimit -t 10
# =====================================================================
# FAILTIM自动化验证脚本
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
# 核心测试函数：处理单个 MG
check_mg() {
    local mg_name="$1"
    local ts="$2"
    local tf="$3"
    local check_script="$4"
    local MR="$5"
    local fix_hint="$6"


    local o1=$(printf '%s\n' "$ts" | "$TARGET_PROGRAM")
    local o2=$(printf '%s\n' "$tf" | "$TARGET_PROGRAM")

    # 执行 Python 判定脚本 (屏蔽其自带输出，保证向 LLM 提供的 Prompt 纯净)
    if python "$check_script" "$o1" "$o2" > /dev/null 2>&1; then
        # MR 满足
        if [ "$RUN_MODE" = "all" ]; then
            ALL_REPORT="${ALL_REPORT}[$mg_name]: 满足。源测试用例 t_s='$ts', 输出 n_s='$o1'；衍生测试用例 t_f='$tf', 输出 n_f='$o2'。"$'\n'
        fi
    else
        # MR 违反
        if [ "$RUN_MODE" = "all" ]; then
            # 模式：all -> 第一轮，记录到总报告，不退出，继续测下一个
            ALL_REPORT="${ALL_REPORT} 【$mg_name】: 违反！源测试用例 t_s='$ts', 输出 n_s='$o1'；衍生测试用例 t_f='$tf', 输出 n_f='$o2'。$fix_hint"$'\n'
            ANY_FAILED=1
        else
            # 模式：first_fail -> 第二轮及以后，打印单一 Prompt 并立刻退出
            echo "请帮我修复这段代码中的 Bug。程序在进行蜕变测试时发生了逻辑错误。当前程序违反了【$mg_name】的蜕变关系。"
            echo "程序的源测试用例 t_s 为 '$ts'，输出 n_s 为 '$o1'；构造出衍生测试用例 t_f 为 '$tf' 后，输出 n_f 变为了 '$o2'。"
            
            # ==================== FAILTIM  ====================
            local suspicious_tc=$(python ./FAILTIM.py "$5" "$TARGET_PROGRAM" 2>/dev/null)
            
            # 如果脚本成功返回了结果，则将其追加到 Prompt 中
            if [ -n "$suspicious_tc" ]; then
                echo "【诊断信息】：在这两个测试用例中，导致程序失效可疑度最高的是测试用例：'$suspicious_tc'。请重点排查程序在该输入下的执行逻辑。"
            fi
            # =================================================================
            
            echo "$fix_hint"
            echo "请检查相关逻辑，并提供修复后的完整代码。"
            exit 1
        fi
    fi
}

# 顺序执行所有的 MG
# MG 2: 插入字符
check_mg "插入字符" "wang xiong" "w ang xiong" "./syllables-test/tests/syllablesMR2.py" 0 "根据逻辑，插入空格字符不应影响原有的统计结果，期望的输出应保持不变（统计的\"wang xiong\"中元音字母个数等于统计的\"w ang xiong\"中元音字母个数），但程序输出了错误结果。请检查处理逻辑。"

# MG 1: 字符替换
check_mg "字符替换" "wang xiong" "wang aiong" "./syllables-test/tests/syllablesMR1.py" 1 "根据逻辑，将某个非元音字母替换为元音后，期望的输出应满足MR1的校验关系（统计的\"wang xiong\"中元音字母个数比统计的\"wang aiong\"中元音字母个数少1个），但程序输出了错误结果。请检查相关处理逻辑。"

# MG 3: 顺序调换
check_mg "顺序调换" "wang xiong" "xiong wang" "./syllables-test/tests/syllablesMR2.py" 2 "根据逻辑，仅仅改变排列顺序不应影响统计结果，期望的输出应保持不变（统计的\"wang xiong\"中元音字母数等于统计的\"xiong wang\"中元音字母个数），但程序输出了错误结果。代码逻辑可能错误地依赖了特定位置，请检查。"

# MG 4: 大小写转换
check_mg "大小写转换" "aeiouy" "AEIOUY" "./syllables-test/tests/syllablesMR2.py" 3 "根据逻辑，统计算法应该对字母的大小写不敏感，期望的输出应保持不变（统计的\"aeiouy\"中元音字母个数等于统计的\"AEIOUY\"中元音字母个数），但程序输出了错误结果。请检查代码中大写/小写字母的边界兼容问题。"

# 结束处理 (针对 'all' 模式)
if [ "$RUN_MODE" = "all" ]; then
    if [ $ANY_FAILED -eq 1 ]; then
        echo "请帮我修复代码中的 Bug。这是待修复程序在所有蜕变组（MG）上的首次全量测试报告，包含了所有满足和违反的详细情况："
        echo ""
        echo -e "$ALL_REPORT"
        echo "请根据上述全面评估结果，分析程序的漏洞并提供修复后的完整代码。"
        exit 1
    fi
fi

# 如果走到这里，说明要么全量跑完没报错，要么单步跑完没报错
echo "yes"
exit 0
