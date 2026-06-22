import requests
import os
import re
import subprocess
from pathlib import Path


def chat_with_model(messages, temperature=0.6, seed=42):

    url = "http://localhost:11434/api/chat"

    payload = {
        "model": "granite3.3:8b",
        "messages": messages,
        "stream": False,
        "options": {
            "num_ctx": 16384,
            "temperature": temperature,
            "seed": seed
        }
    }

    try:
        response = requests.post(url, json=payload)
        if response.status_code == 200:
            return response.json()['message']['content'].strip()
        else:
            return f"❌ 请求失败！状态码: {response.status_code}\n服务器说: {response.text}"
    except requests.exceptions.ConnectionError:
        return "❌ 网络连接被拒绝！"

def automated_repair_pipeline(
        input_file_path: str,
        output_file_path: str,
        system_prompt: str,
        sh_path: str,
        max_rounds: int = 8
) -> bool:
    """
    基于反馈的自动化修复
    """
    # 1. 验证输入文件是否存在
    if not os.path.exists(input_file_path):
        print(f"[API] ❌ 找不到输入文件: {input_file_path}")
        return False
    i = input_file_path.split('/')[2]
    program = Path(input_file_path).stem
    log_path = f"./repairs/{i}/{program}.log"

    # 2. 读取待修复的源文件内容
    with open(input_file_path, "r", encoding="utf-8") as f:
        buggy_code = f.read()

    # 3. 初始化对话历史
    messages = [
        {"role": "system", "content": system_prompt},
        {"role": "user", "content": f"### Buggy Program ###\n{buggy_code}"}
    ]

    print(f"📄 成功读取 {input_file_path}，启动交互式修复流水线...\n")
    # 日志写入
    with open(log_path, "a", encoding="utf-8") as f:
        f.write(f"📄 成功读取 {input_file_path}，启动交互式修复流水线...\n")

    # 4. 进入修复验证循环
    for round_num in range(1, max_rounds + 1):
        print(f"⚙️ [第 {round_num} 轮] 正在请求大模型生成补丁，请稍候...")
        # 日志写入
        with open(log_path, "a", encoding="utf-8") as f:
            f.write(f"⚙️ [第 {round_num} 轮] 正在请求大模型生成补丁，请稍候...")

        raw_response = chat_with_model(messages)

        if raw_response.startswith("❌"):
            print(raw_response)
            # 日志写入
            with open(log_path, "a", encoding="utf-8") as f:
                f.write(raw_response)
            return False

        match = re.search(r"```[^\n]*\n(.*?)```", raw_response, re.DOTALL)
        
        if match:
            repaired_code = match.group(1).strip()
        else:
            # 如果大模型连 ``` 都不写，直接输出代码和废话
            raw_text = raw_response.strip()
            
            # 1. 找到第一个 #include 作为代码的真正起点
            start_idx = raw_text.find("#include")
            if start_idx == -1:
                start_idx = 0  # 找不到就从头开始
                
            # 2.找到最后一个 } 作为代码的真正终点
            end_idx = raw_text.rfind("}")
            
            if end_idx != -1 and end_idx >= start_idx:
                # 截取从 #include 开始，到最后一个 } 结束的所有内容
                repaired_code = raw_text[start_idx:end_idx + 1].strip()
            else:
                repaired_code = raw_text[start_idx:].strip()


        # 确保输出文件的目录存在，并将提纯后的代码写入文件
        os.makedirs(os.path.dirname(os.path.abspath(output_file_path)), exist_ok=True)
        with open(output_file_path, "w", encoding="utf-8") as f:
            f.write(repaired_code)

        print(f"修复结果已保存至: {output_file_path}")

        # 日志写入
        with open(log_path, "a", encoding="utf-8") as f:
            f.write(f"📄 成功读取 {input_file_path}，启动交互式修复流水线...\n")
            f.write(raw_response)
            f.write(f"修复结果已保存至: {output_file_path}")

        # subprocess.run(['bash', './createEXE.sh', str(i), 'repairs', program])
        # 保持对话上下文
        messages.append({"role": "assistant", "content": raw_response})

# ============================补丁验证过程==================================================
# 如果编译失败则跳过验证阶段，并把错误信息给LLM

        compile_process = subprocess.run(
            ['bash', './createEXE.sh', str(i), 'repairs', program],
            capture_output=True, text=True
        )

        exe_path = f"./repairs/{i}/{program}.exe"
        
        # 检查编译是否成功
        if not os.path.exists(exe_path):
            # 获取 gcc 的报错信息
            compiler_error = compile_process.stderr.strip() or compile_process.stdout.strip()
            print(f"❌ 编译失败，将语法错误反馈给大模型...")
            
            prompt_feedback = (
                f"The generated code failed to compile. Here is the GCC compiler error:"
                f"{compiler_error}\n"
                f"Please fix the syntax errors and return ONLY the completely fixed C code."
            )
            print(compiler_error)
            # 日志写入
            with open(log_path, "a", encoding="utf-8") as f:
                f.write(f"❌ 编译失败，将语法错误反馈给大模型...")
                f.write(prompt_feedback)

            messages.append({"role": "user", "content": prompt_feedback})
            continue  


# ==============================================================================================
        # capture_output=True: 捕获标准输出和标准错误
        # text=True: 将输出结果作为字符串返回，而不是字节(bytes)
        result = subprocess.run(['bash', sh_path, f'./repairs/{i}/{program}.exe'], capture_output=True, text=True, errors='replace')
        user_feedback = result.stdout.strip()
        print(user_feedback)

        if "yes" in user_feedback.strip().lower():
            # 日志写入
            with open(log_path, "a", encoding="utf-8") as f:
                f.write("🎉 验证通过，修复流程圆满结束！")
                
            print("🎉 验证通过，修复流程圆满结束！")
            return True
        else:
            prompt_feedback = (
                f"The previous patch failed validation. Based on the following feedback, "
                f"please try again and return ONLY the completely fixed C code:\n\n"
                f"Feedback: {user_feedback}"
            )
            # 日志写入
            with open(log_path, "a", encoding="utf-8") as f:
                f.write(prompt_feedback)
            messages.append({"role": "user", "content": prompt_feedback})

    print("达到最大修复轮数，任务结束。")
    # 日志写入
    with open(log_path, "a", encoding="utf-8") as f:
        f.write("达到最大修复轮数，任务结束。")

    messages.append({"role": "user", "content": prompt_feedback})
    
    del_sh = "./del.sh"
    subprocess.run(['bash', del_sh, program, str(i)]) # 删除没有修复成功的repair.c
    return False