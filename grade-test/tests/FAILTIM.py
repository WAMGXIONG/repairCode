# 开发人员: wangxiong
# 创建时间: 2026/5/31 下午15:07
# 文件名称: FAILTIM.py
import sys
import subprocess

testCase = [['85 75 65 55 70', '75 65 55 45 60', '68 60 52 44 56', '85 75 65 55 50', '98 75 65 55 70'],
            ['75 65 55 45 60', '95 85 75 65 80', '60 52 44 36 48', '75 65 55 45 71', '85 65 55 45 60'],
            ['90 80 70 60 75', '100 90 80 70 85', '72 64 56 48 60', '90 80 70 60 80', '98 80 70 60 75'],
            ['72 64 56 48 60', '62 54 46 38 50', '57.6 51.2 44.8 38.4 48', '72 64 56 48 75', '92 64 56 48 60'],
            ['90 80 70 60 65', '85 75 65 55 60', '72 64 56 48 52', '90 80 70 60 72', '90 80 75 60 65'],
            ['90 80 70 60 85', '80 70 60 50 75', '72 64 56 48 68', '90 80 70 60 98', '98 80 70 60 85'],
            ['85 75 65 55 78', '75 65 55 45 68', '68 60 52 44 62.4', '85 75 65 55 82', '95 75 65 55 78'],
            ['98 75 65 55 78', '88 65 55 45 68', '78.4 60 52 44 62.4', '98 75 65 55 99', '100 75 65 55 78']]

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
    aes_s, aev_s, ans_s, anv_s = 0, 0, 0, 0
    aes_f, aev_f, ans_f, anv_f = 0, 0, 0, 0

    # 以 ts (源测试用例) 为基准验证
    for i in range(1, 5):

        ts_f = testCase[2*MR][i]
        os_f = get_program_output(exe_path, ts_f)

        if i==1 or i==2 or i==4: 
            mrResult = subprocess.run(["python", "./grade-test/tests/gradeMR2.py", os_s, os_f], text=True, capture_output=True)
            # mrResult = subprocess.run(["python", "./gradeMR2.py", os_s, os_f], text=True, capture_output=True)
        else:
            mrResult = subprocess.run(["python", "./grade-test/tests/gradeMR1.py", os_s, os_f], text=True, capture_output=True)
            # mrResult = subprocess.run(["python", "./gradeMR2.py", os_s, os_f], text=True, capture_output=True)
        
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

        if i==1 or i==2 or i==4: 
            mrResult = subprocess.run(["python", "./grade-test/tests/gradeMR2.py", of_s, of_f], text=True, capture_output=True)
            # mrResult = subprocess.run(["python", "./gradeMR2.py", of_s, of_f], text=True, capture_output=True)
        else:
            mrResult = subprocess.run(["python", "./grade-test/tests/gradeMR1.py", of_s, of_f], text=True, capture_output=True)
            # mrResult = subprocess.run(["python", "./gradeMR2.py", of_s, of_f], text=True, capture_output=True)
            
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