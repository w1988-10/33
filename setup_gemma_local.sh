#!/bin/bash
# =============================================================================
# google/gemma-4-26B-A4B 本地部署脚本
# 支持方式：Ollama / Hugging Face Transformers / llama.cpp
# =============================================================================

set -e

echo "=============================================="
echo "  Gemma 4 26B-A4B 本地部署安装脚本"
echo "=============================================="

# 检测系统环境
detect_env() {
    echo "[1/5] 检测系统环境..."
    OS=$(uname -s)
    ARCH=$(uname -m)
    PYTHON=$(python3 --version 2>&1 | awk '{print $2}')

    echo "  操作系统: $OS ($ARCH)"
    echo "  Python 版本: $PYTHON"

    # 检测 GPU
    if command -v nvidia-smi &>/dev/null; then
        GPU_NAME=$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | head -1)
        GPU_MEM=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader 2>/dev/null | head -1)
        echo "  GPU: $GPU_NAME | 显存: $GPU_MEM"
        HAS_CUDA=true
    else
        echo "  GPU: 未检测到 NVIDIA GPU，将使用 CPU/量化模式"
        HAS_CUDA=false
    fi
}

# 方式一：Ollama（最简单，推荐新手）
install_ollama() {
    echo ""
    echo "=============================================="
    echo "  方式一：使用 Ollama 部署（推荐）"
    echo "=============================================="

    if ! command -v ollama &>/dev/null; then
        echo "[安装] 正在安装 Ollama..."
        curl -fsSL https://ollama.com/install.sh | sh
    else
        echo "[跳过] Ollama 已安装：$(ollama --version)"
    fi

    echo "[拉取] 正在下载 gemma3:27b 模型（约 17GB）..."
    echo "提示：gemma-4-26B-A4B 在 Ollama 中对应 gemma3:27b"
    ollama pull gemma3:27b

    echo ""
    echo "[完成] Ollama 方式安装完毕！"
    echo "运行命令: ollama run gemma3:27b"
    echo "API 服务: ollama serve  (默认端口 11434)"
}

# 方式二：Hugging Face Transformers（灵活，支持量化）
install_transformers() {
    echo ""
    echo "=============================================="
    echo "  方式二：使用 Hugging Face Transformers"
    echo "=============================================="

    # 创建虚拟环境
    if [ ! -d "venv" ]; then
        echo "[创建] Python 虚拟环境..."
        python3 -m venv venv
    fi

    source venv/bin/activate

    echo "[安装] 依赖包..."
    pip install --upgrade pip -q

    if [ "$HAS_CUDA" = true ]; then
        pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu121 -q
        pip install transformers accelerate bitsandbytes huggingface_hub -q
    else
        # CPU 模式安装量化支持
        pip install torch --index-url https://download.pytorch.org/whl/cpu -q
        pip install transformers accelerate bitsandbytes huggingface_hub -q
    fi

    echo "[下载] 模型文件（需要 HuggingFace 账号并同意许可协议）"
    echo "请先运行: huggingface-cli login"
    echo "然后执行: python3 run_gemma_hf.py"

    deactivate
    echo "[完成] Transformers 环境安装完毕！"
}

# 方式三：llama.cpp（CPU 友好，低内存占用）
install_llamacpp() {
    echo ""
    echo "=============================================="
    echo "  方式三：使用 llama.cpp（CPU / 低显存推荐）"
    echo "=============================================="

    # 安装依赖
    if [ "$OS" = "Linux" ]; then
        apt-get install -y cmake build-essential libopenblas-dev 2>/dev/null || \
        yum install -y cmake gcc-c++ openblas-devel 2>/dev/null || true
    fi

    # 克隆并编译
    if [ ! -d "llama.cpp" ]; then
        git clone https://github.com/ggerganov/llama.cpp.git
    fi

    cd llama.cpp
    if [ "$HAS_CUDA" = true ]; then
        cmake -B build -DGGML_CUDA=ON
    else
        cmake -B build
    fi
    cmake --build build --config Release -j$(nproc)
    cd ..

    echo ""
    echo "[完成] llama.cpp 编译完毕！"
    echo "下载 GGUF 模型后运行:"
    echo "  ./llama.cpp/build/bin/llama-cli -m gemma-4-26b-a4b-Q4_K_M.gguf -c 4096 -i"
}

# 主菜单
main() {
    detect_env

    echo ""
    echo "请选择部署方式："
    echo "  1) Ollama      - 最简单，一键启动，适合快速体验"
    echo "  2) Transformers - 灵活可控，支持 4bit/8bit 量化"
    echo "  3) llama.cpp   - CPU 友好，内存占用最低"
    echo "  4) 全部安装"
    read -rp "输入选项 [1-4，默认1]: " choice

    case "${choice:-1}" in
        1) install_ollama ;;
        2) install_transformers ;;
        3) install_llamacpp ;;
        4) install_ollama; install_transformers; install_llamacpp ;;
        *) echo "无效选项"; exit 1 ;;
    esac
}

main "$@"
