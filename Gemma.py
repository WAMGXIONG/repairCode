# import torch
# from transformers import AutoTokenizer, AutoModelForCausalLM
#
#
# class MyRepairEngine:
#     def __init__(self, model_path="google/gemma-1.1-7b-it"):
#         print("🚀 正在将模型加载到显卡，请稍候...")
#
#         # 1. 加载 Tokenizer
#         self.tokenizer = AutoTokenizer.from_pretrained(model_path)
#
#         # 2. 纯净加载模型 (去除所有花里胡哨的配置，直接用 float16 加载以节省显存)
#         self.model = AutoModelForCausalLM.from_pretrained(
#             model_path,
#             device_map="auto",  # 自动识别你的 Windows 显卡
#             torch_dtype=torch.float16,  # 半精度加载，大约需要 14GB 显存
#         )
#         print("✅ 模型加载完毕！")
#
#     def fix_code(self, buggy_code: str) -> str:
#         # 3. 构建适合 APR 的 Prompt (这里你可以完全按自己的想法定制)
#         prompt = f"你是一个 C 语言程序修复专家。请修复以下代码并直接输出正确结果：\n\n{buggy_code}"
#
#         # 4. 组装符合 Gemma 格式的对话模板
#         messages = [{"role": "user", "content": prompt}]
#         input_ids = self.tokenizer.apply_chat_template(
#             messages,
#             add_generation_prompt=True,
#             return_tensors="pt"
#         ).to(self.model.device)
#
#         # 5. 执行推理生成
#         outputs = self.model.generate(
#             input_ids,
#             max_new_tokens=1024,  # 放宽生成长度，防止被截断
#             temperature=0.2,  # 低温度，保证输出的稳定性
#             do_sample=True
#         )
#
#         # 6. 解码并提取结果
#         response = outputs[0][input_ids.shape[-1]:]
#         fixed_code = self.tokenizer.decode(response, skip_special_tokens=True)
#         return fixed_code
#
#
# # ================= 测试你的专属引擎 =================
# if __name__ == "__main__":
#     engine = MyRepairEngine()
#
#     test_bug = """
#     int main() {
#         int a = 10
#         return 0;
#     }
#     """
#
#     print("\n--- 🔧 修复结果 ---")
#     print(engine.fix_code(test_bug))

import os
os.environ["HF_ENDPOINT"] = "https://hf-mirror.com"
import torch
from transformers import AutoTokenizer, AutoModelForCausalLM, BitsAndBytesConfig
import gradio as gr

print("🚀 正在初始化本地 Gemma-7B 修复引擎 (4-bit 显存优化版)...")

# 1. 配置模型名称 (直接挑战 7B 满血版)
MODEL_NAME = "google/gemma-1.1-7b-it"

# 2. 配置 4-bit 量化魔法 (将 14GB 的显存需求强行压缩到 5~6GB)
bnb_config = BitsAndBytesConfig(
    load_in_4bit=True,
    bnb_4bit_quant_type="nf4",
    bnb_4bit_compute_dtype=torch.float16
)

# 3. 加载 Tokenizer 和 模型
print("⏳ 正在加载模型权重到显卡，请稍候...")
tokenizer = AutoTokenizer.from_pretrained(MODEL_NAME)
model = AutoModelForCausalLM.from_pretrained(
    MODEL_NAME,
    device_map="auto",              # 自动调用你电脑上的独立显卡
    quantization_config=bnb_config  # 启用显存压缩
)
print("✅ 7B 模型已成功加载到显卡！你的炼丹炉已就绪。")


def repair_c_code(prompt_or_code, history):
    """
    智能兼容版：解决 ValueError 和 Attention Mask 警告
    """
    system_instruction = "你是一个顶尖的 C 语言程序修复专家。请根据用户的反馈持续优化代码。只输出修改后的关键代码段，并简要说明原因。"
    formatted_messages = []

    # 1. 【智能处理历史记录】无论 Gradio 传什么格式都能接住
    for i, entry in enumerate(history):
        # 兼容字典格式: {"role": "user", "content": "..."}
        if isinstance(entry, dict):
            role = "user" if entry.get("role") == "user" else "model"
            content = entry.get("content", "")
        # 兼容列表格式: ["用户问", "AI答"]
        elif isinstance(entry, (list, tuple)):
            role_user_content = entry[0]
            role_model_content = entry[1] if len(entry) > 1 else ""
            # 将其拆分为两条消息
            formatted_messages.append({"role": "user", "content": role_user_content})
            formatted_messages.append({"role": "model", "content": role_model_content})
            continue  # 跳过下面的通用添加逻辑

        formatted_messages.append({"role": role, "content": content})

    # 2. 组装当前请求
    if not formatted_messages:
        # 第一轮输入：加入系统指令
        current_content = f"{system_instruction}\n\n请检查并修复这段代码：\n\n{prompt_or_code}"
    else:
        # 后续迭代：加入反馈提示
        current_content = f"上一次修复仍有不足，请根据以下反馈进行调整：\n{prompt_or_code}"

    formatted_messages.append({"role": "user", "content": current_content})

    # 3. 生成输入数据并自动处理 Attention Mask
    inputs = tokenizer.apply_chat_template(
        formatted_messages,
        add_generation_prompt=True,
        return_tensors="pt",
        return_dict=True  # 👈 关键：返回字典格式，包含 mask
    ).to(model.device)

    print(f"⚙️ 正在进行第 {len(history) + 1} 轮修复（当前上下文长度: {inputs['input_ids'].shape[1]} tokens）...")

    # 4. 模型推理生成
    with torch.no_grad():
        outputs = model.generate(
            **inputs,  # 👈 关键：用 ** 把 input_ids 和 attention_mask 同时传进去
            max_new_tokens=1024,
            temperature=0.2,
            do_sample=True,
            pad_token_id=tokenizer.eos_token_id
        )

    # 5. 解码并返回
    # 只需要拿模型新生成的部分（排除了输入的部分）
    input_len = inputs['input_ids'].shape[1]
    response_ids = outputs[0][input_len:]
    return tokenizer.decode(response_ids, skip_special_tokens=True)

# 4. 启动可视化交互界面
demo = gr.ChatInterface(
    fn=repair_c_code,
    title="🛠️ Gemma 7B 本地 C 语言修复舱",
    description="基于 4-bit 量化技术，强大的 7B 模型已完全运行在你的本地电脑上。请粘贴带有 Bug 的 C 语言代码体验自动修复。",
)

if __name__ == "__main__":
    # 运行并在浏览器自动打开网页
    demo.launch(inbrowser=True)