import torch

# 1. 检查 CUDA 是否可用（返回 True 才算成功）
print("CUDA 是否可用:", torch.cuda.is_available())

# 2. 获取显卡数量
print("检测到的显卡数量:", torch.cuda.device_count())

# 3. 获取显卡的具体型号名字（比如打印出 "NVIDIA GeForce RTX 4060"）
if torch.cuda.is_available():
    print("当前使用的显卡:", torch.cuda.get_device_name(0))