# 开发人员: wangxiong
# 创建时间: 2026/6/5 上午8:27
# 文件名称: FAILTIM.py
import sys
import subprocess

testCase = [['hello world', 'lo worhelld', 'hello @world', 'hdllo wprld', 'h%llo world'],
            ['world hello', 'wrld heollo', 'wor@ld hello', 'wprld hdllo', 'world he,lo'],
            ['hello', 'llheo', 'hello@', 'hdllp', 'hel,o'],
            ['he@llo', 'hloe@l', 'he@llo@', 'hd@llp', 'h%@llo'],
            ['affffffffc', 'ffcaffffff', 'affffff@ffc', 'affffegffc', '!ffffffffc'],
            ['bffffffffb', 'ffffbbffff', 'b@ffffffffb', 'bfegfffffb', 'bfff&ffffb'],
            ['wang xiong', 'wngang xio', 'wang xi@ong', 'wang xhoog', 'w!ng xiong'],
            ['wang\`xiong', 'wanngg\`xio', 'wang\`xion@g', 'wbng\`xhong', 'wang\`x)ong']]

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


        mrResult = subprocess.run(["python", "./checksum-test/tests/checksumMR1.py", os_s, os_f], text=True, capture_output=True)
        # mrResult = subprocess.run(["python", "./checksumMR1.py", os_s, os_f], text=True, capture_output=True)
        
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

        mrResult = subprocess.run(["python", "./checksum-test/tests/checksumMR1.py", of_s, of_f], text=True, capture_output=True)
        # mrResult = subprocess.run(["python", "./checksumMR1.py", of_s, of_f], text=True, capture_output=True)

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