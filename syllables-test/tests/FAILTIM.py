# 开发人员: wangxiong
# 创建时间: 2026/5/20 下午16:34
# 文件名称: FAILTIM.py
import sys
import subprocess

testCase = [['wang xiong', 'w ang xiong', 'wang xiona', 'xiong wang', 'WANG XIONG'],
            ['w ang xiong', 'w a ng xiong', 'a ang xiong', ' xiongw ang', 'W ANG XIONG'],
            ['wang xiong', 'w ang xiong', 'wang xiona', 'xiong wang', 'WANG XIONG'],
            ['wang aiong', 'w ang aiong', 'aang aiong', 'aiongwang ', 'WANG AIONG'],
            ['wang xiong', 'w ang xiong', 'wang xiona', 'xiong wang', 'WANG XIONG'],
            ['xiong wang', 'x iong wang', 'xiona wang', 'xio wanngg', 'XIONG WANG'],
            ['aeiouy', 'a eiouy', 'aeiouyo', 'ouaeiy', 'AEIOUY'],
            ['AEIOUY', 'A EIOUY', 'AEIOUYO', 'OUAEIY', 'aeiouy']]

def get_program_output(exe_path, input_data):
    try:
        process = subprocess.run(
            [exe_path], 
            input=input_data, 
            text=True, 
            capture_output=True, 
            check=False
        )
        return process.stdout.strip()
    except Exception:
        return ""

def main():
    # 接收两个参数：蜕变关系 和 EXE路径
    if len(sys.argv) < 3:
        sys.exit(1)

    MR = int(sys.argv[1])
    exe_path = sys.argv[2]

    ts_s = testCase[2*MR][0]
    tf_s = testCase[2*MR+1][0]

    os_s = get_program_output(exe_path, ts_s)
    of_s = get_program_output(exe_path, tf_s)

    # 初始化满足/违反计数器
    aes_s = 0; aev_s = 0; ans_s = 0; anv_s = 0
    aes_f = 0; aev_f = 0; ans_f = 0; anv_f = 0

    # 以 ts (源测试用例) 为基准验证
    for i in range(1, 5):

        ts_f = testCase[2*MR][i]
        os_f = get_program_output(exe_path, ts_f)

        if i==2: 
            mrResult = subprocess.run(["python", "./syllables-test/tests/syllablesMR2.py", os_s, os_f], text=True, capture_output=True)
            # mrResult = subprocess.run(["python", "./syllablesMR2.py", os_s, os_f], text=True, capture_output=True)
        else:
            mrResult = subprocess.run(["python", "./syllables-test/tests/syllablesMR1.py", os_s, os_f], text=True, capture_output=True)
            # mrResult = subprocess.run(["python", "./syllablesMR1.py", os_s, os_f], text=True, capture_output=True)
            
        if mrResult.returncode==0:
            # 含ts_s 且 s
            aes_s+=1
        elif mrResult.returncode==1:
            # 含ts_s 且 v
            anv_f+=1
        else:
            return 2

    
    # 以 tf (衍生试用例) 为基准验证
    for i in range(1, 5):

        tf_f = testCase[2*MR+1][i]
        of_f = get_program_output(exe_path, tf_f)

        if i==2: 
            mrResult = subprocess.run(["python", "./syllables-test/tests/syllablesMR2.py", of_s, of_f], text=True, capture_output=True)
            # mrResult = subprocess.run(["python", "./syllablesMR2.py", of_s, of_f], text=True, capture_output=True)  # 测试路径，单独测试FAILTIM.py时使用
        else:
            mrResult = subprocess.run(["python", "./syllables-test/tests/syllablesMR1.py", of_s, of_f], text=True, capture_output=True)
            # mrResult = subprocess.run(["python", "./syllablesMR1.py", of_s, of_f], text=True, capture_output=True)
            
        if mrResult.returncode==0:
            # tf_s 且 s
            aes_f+=1
        elif mrResult.returncode==1:
            # tf_s 且 v
            anv_s+=1
        else:
            return 2

    # 计算风险指标
    aev_s = 4 - aes_s
    ans_s = 4 - anv_s
    
    aev_f = 4 - aes_f
    ans_f = 4 - anv_f

    # 计算 ts 的可疑度
    num_s = aev_s + ans_s - aes_s - anv_s
    den_s = aev_s + ans_s + aes_s + anv_s
    sus_s = num_s / den_s if den_s != 0 else 0

    # 计算 tf 的可疑度
    num_f = aev_f + ans_f - aes_f - anv_f
    den_f = aev_f + ans_f + aes_f + anv_f
    sus_f = num_f / den_f if den_f != 0 else 0

    # 返回判定结果 (仅打印最可疑的用例字符串，以便 Bash 脚本捕获)
    if sus_s > sus_f:
        print(ts_s)
    elif sus_f > sus_s:
        print(tf_s)
    else:
        # 如果可疑度相等，默认认为源测试用例 ts 更有问题
        print(ts_s)

if __name__ == "__main__":
    main()