# 开发人员: wangxiong
# 创建时间: 2026/5/10 下午1:31
# 文件名称: main.py   功能：自动化程序修复入口
import os
from repair_api import automated_repair_pipeline
import subprocess

def count_subdirectories(base_path):

    if not os.path.exists(base_path):
        print(f"错误：找不到文件夹 '{base_path}'")
        return

    dir_count = 0
    for item in os.listdir(base_path):
        full_path = os.path.join(base_path, item)

        if os.path.isdir(full_path): 
            dir_count += 1

    return dir_count - 1

if __name__ == '__main__':

    # 待修复的程序名称
    program = "syllables"
    base_path = f"{program}-test"
    dir_number = count_subdirectories(base_path)
    RepairCount=0
    RepairList = {0:"修复结果"}
    
    for i in range(1, dir_number+1):
        print(i)
        # 修复之前删除repair.c
        subprocess.run(['bash', "./del.sh", program, str(i)])
        # 待修复程序位置
        input_file_path = f"./{program}-test/{i}/{program}.c"
        # 修复成功的程序位置
        output_file_path = f"./repairs/{i}/{program}.c"
        subprocess.run(['bash', './createEXE.sh', str(i), f'{program}-test', program])
        sh_path = f"./{program}-test/test.sh" # 首次执行测试套件
        result = subprocess.run(['bash', sh_path, f'./{program}-test/{i}/{program}.exe', 'all'], capture_output=True, text=True, errors='replace')
        system_prompt = result.stdout.strip()
        print(system_prompt)

        # 创建存放路径
        dir_path = f"./repairs/{i}"
        file_path = f"{dir_path}/{program}.log"
        os.makedirs(dir_path, exist_ok=True)
        # 创建日志文件 {program}.log
        with open(file_path, "a", encoding="utf-8") as f:
            f.write(system_prompt)

        if "yes" in system_prompt:
            continue
        
        RepairCount=RepairCount+1
        repairCode = automated_repair_pipeline(input_file_path, output_file_path, system_prompt, sh_path)
        # repairCode=False
        RepairList[i]=repairCode


    print(f"{dir_number}个程序中有{RepairCount}个需要修复")
    
    with open("RepairList.txt", "w", encoding="utf-8") as f:
        for key, value  in RepairList.items():
            f.write(f"第{key}个程序的修复结果为{value}\n")

    print("未修复的程序名单已保存至RepairList.txt")