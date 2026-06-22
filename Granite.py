import requests
import os


def chat_with_model(messages):
    """
    使用 /api/chat 接口，支持传入对话历史数组
    """
    url = "http://localhost:11434/api/chat"

    payload = {
        "model": "granite3.3:8b",
        "messages": messages,  # 传入整个对话历史
        "stream": False,
        "options": {
            "num_ctx": 8192,  # 🌟 关键：将上下文窗口扩大到 8K（如果显存够，甚至可以写 16384）
            "temperature": 0.6  # 🌟 关键：提高温度，赋予模型寻找新路径的“创造力”
        }
    }

    try:
        response = requests.post(url, json=payload)
        if response.status_code == 200:
            # chat 接口的返回值结构与 generate 略有不同
            return response.json()['message']['content'].strip()
        else:
            return f"❌ 请求失败！状态码: {response.status_code}\n服务器说: {response.text}"
    except requests.exceptions.ConnectionError:
        return "❌ 网络连接被拒绝！"


if __name__ == "__main__":
    input_file_path = "syllables.c"
    output_file_path = "repaired_digits.c"

    if not os.path.exists(input_file_path):
        print(f"❌ 找不到文件: {input_file_path}，请检查路径是否正确！")
        exit()

    with open(input_file_path, "r", encoding="utf-8") as f:
        c_code_content = f.read()

    # 1. 严格的系统指令
    system_instruction = (
        "You are an automated program repair tool. "
        "Fix all buggy lines marked with /* FIXME */ comments in the C code below. "
        "Return ONLY the corrected C code. "
        "Do NOT provide any explanations, greetings, or markdown code blocks."
    )

    # 2. 初始化对话历史列表
    messages = [
        {"role": "system", "content": system_instruction},
        {"role": "user", "content": f"### Buggy Program ###\n{c_code_content}"}
    ]

    round_num = 1
    print(f"📄 成功读取 {input_file_path}，启动交互式修复流水线...\n")

    # 3. 进入交互循环
    while True:
        print(f"⚙️ [第 {round_num} 轮] 正在请求大模型生成补丁，请稍候...")
        repaired_code = chat_with_model(messages)

        if repaired_code.startswith("❌"):
            print(repaired_code)
            break

        # 保存当前轮次的修复结果
        with open(output_file_path, "w", encoding="utf-8") as f:
            f.write(repaired_code)
        print(f"✅ 补丁已生成并保存至: {output_file_path}")

        # 将模型的回复追加到历史记录中，让它“记住”自己写了什么
        messages.append({"role": "assistant", "content": repaired_code})

        # ================= 交互反馈环节 =================
        print("\n" + "=" * 50)
        print("请在外部终端编译 repaired_test.c 或运行测试用例验证。")
        print(" 👉 如果修复成功，请输入 'y' 退出。")
        print(" 👉 如果失败，请直接粘贴 编译器报错 或 失败的测试用例输出。")
        print("=" * 50)

        user_feedback = input("请输入反馈 (y/反馈信息): \n> ")

        if user_feedback.strip().lower() in ['y', 'yes', 'quit', 'exit']:
            print("🎉 验证通过，修复流程圆满结束！")
            break
        else:
            # 组装反例/错误提示，追加到对话历史中
            prompt_feedback = (
                f"The previous patch failed validation. Based on the following feedback, "
                f"please try again and return ONLY the completely fixed C code:\n\n"
                f"Feedback: {user_feedback}"
            )
            messages.append({"role": "user", "content": prompt_feedback})
            round_num += 1
            print("\n接收到反馈，正在准备下一轮提纯...")
