# google/gemma-4-26B-A4B 本地部署指南

## 模型简介

`gemma-4-26B-A4B` 是 Google 发布的 MoE（混合专家）架构模型：
- **总参数量**：26B
- **活跃参数量**：~4B（每次推理只激活约 4B 参数，速度快、显存省）
- **HuggingFace**：`google/gemma-4-26b-it`（对话版）/ `google/gemma-4-26b`（基础版）

---

## 硬件要求

| 模式 | 显存/内存需求 | 推荐硬件 |
|------|-------------|---------|
| FP16 全精度 | 52GB+ 显存 | 双卡 A100 80G |
| 8bit 量化 | 26GB+ 显存 | 单卡 A100 80G / H100 |
| 4bit 量化 | ~14GB 显存 | RTX 3090 / 4090 / A10 |
| CPU 模式 | 60GB+ 内存 | 高内存服务器（极慢） |

> **注意**：由于 MoE 架构，实际显存需求远低于同参数量的稠密模型。

---

## 方式一：Ollama（最简单，推荐新手）

```bash
# 1. 安装 Ollama
curl -fsSL https://ollama.com/install.sh | sh

# 2. 拉取模型（约 17GB）
ollama pull gemma3:27b

# 3. 交互式对话
ollama run gemma3:27b

# 4. 启动 API 服务（端口 11434）
ollama serve
```

**调用 API**：
```bash
curl http://localhost:11434/api/chat -d '{
  "model": "gemma3:27b",
  "messages": [{"role": "user", "content": "你好，请介绍一下自己"}]
}'
```

---

## 方式二：Hugging Face Transformers

### 前置条件
1. 前往 https://huggingface.co/google/gemma-4-26b-it 同意许可协议
2. 申请访问权限（免费）

```bash
# 安装依赖
pip install -r requirements.txt

# 登录 HuggingFace
huggingface-cli login
# 输入你的 Access Token（在 https://huggingface.co/settings/tokens 创建）

# 交互式对话（4bit 量化，约 14GB 显存）
python3 run_gemma_hf.py --quant 4bit

# 单次推理
python3 run_gemma_hf.py --quant 4bit --prompt "用 Python 写一个快速排序"

# 启动 OpenAI 兼容 API 服务
python3 gemma_api_server.py --quant 4bit --port 8000
```

### 量化模式选择

```python
# 4bit 量化（推荐消费级显卡）
python3 run_gemma_hf.py --quant 4bit

# 8bit 量化（效果更好，显存更多）
python3 run_gemma_hf.py --quant 8bit

# CPU 模式（无 GPU 环境，速度极慢）
python3 run_gemma_hf.py --quant cpu

# 全精度（需要 52GB+ 显存）
python3 run_gemma_hf.py --quant none
```

---

## 方式三：llama.cpp（CPU 友好）

```bash
# 1. 安装编译工具
sudo apt-get install cmake build-essential  # Ubuntu/Debian
# brew install cmake                         # macOS

# 2. 克隆并编译
git clone https://github.com/ggerganov/llama.cpp.git
cd llama.cpp
cmake -B build          # CPU 版本
# cmake -B build -DGGML_CUDA=ON  # GPU 加速版本
cmake --build build --config Release -j$(nproc)

# 3. 下载 GGUF 格式模型（HuggingFace 搜索 "gemma-4-26b gguf"）
# 推荐量化版本：Q4_K_M（质量与大小平衡）
huggingface-cli download bartowski/gemma-4-26b-GGUF \
    --include "gemma-4-26b-Q4_K_M.gguf" \
    --local-dir ./models

# 4. 运行
./build/bin/llama-cli \
    -m ./models/gemma-4-26b-Q4_K_M.gguf \
    -c 4096 \
    -n 512 \
    --temp 0.7 \
    -i  # 交互模式
```

---

## 方式四：vLLM（生产环境推荐）

```bash
# 安装 vLLM
pip install vllm

# 启动服务（需要 huggingface 访问权限）
python3 -m vllm.entrypoints.openai.api_server \
    --model google/gemma-4-26b-it \
    --dtype bfloat16 \
    --max-model-len 8192 \
    --port 8000
```

---

## 使用 OpenAI SDK 调用本地服务

```python
from openai import OpenAI

client = OpenAI(
    base_url="http://localhost:8000/v1",  # 本地服务地址
    api_key="not-needed",                 # 本地不需要 API Key
)

response = client.chat.completions.create(
    model="gemma-4-26b",
    messages=[{"role": "user", "content": "用中文介绍量子计算"}],
    max_tokens=512,
    temperature=0.7,
)

print(response.choices[0].message.content)
```

---

## 一键安装脚本

```bash
chmod +x setup_gemma_local.sh
./setup_gemma_local.sh
```

---

## 常见问题

**Q: 下载模型太慢怎么办？**
```bash
# 使用 HuggingFace 镜像（国内加速）
export HF_ENDPOINT=https://hf-mirror.com
huggingface-cli download google/gemma-4-26b-it
```

**Q: CUDA out of memory 怎么办？**
- 切换到更低的量化模式（4bit < 8bit < fp16）
- 减小 `max_new_tokens` 参数
- 减小 `max-model-len`（vLLM）

**Q: 模型需要授权怎么办？**
- 访问 https://huggingface.co/google/gemma-4-26b-it
- 登录账号并点击 "Agree and access repository"
- 等待几分钟审核（通常即时通过）
- 生成 Access Token 并运行 `huggingface-cli login`
