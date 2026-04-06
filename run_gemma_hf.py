"""
google/gemma-4-26B-A4B 本地推理脚本（Hugging Face Transformers）

硬件要求：
  - 全精度 (FP16): 至少 52GB 显存（双卡 A100 80G 或更高）
  - 8bit 量化:    至少 26GB 显存（单卡 A100 80G / H100 40G）
  - 4bit 量化:    至少 14GB 显存（RTX 3090/4090 等消费级显卡）
  - CPU 模式:     至少 60GB 内存（速度极慢，仅用于测试）

使用前需要：
  1. pip install transformers accelerate bitsandbytes huggingface_hub torch
  2. huggingface-cli login  （需要 HuggingFace 账号 + 申请模型权限）
     https://huggingface.co/google/gemma-4-26b-it
"""

import torch
from transformers import AutoTokenizer, AutoModelForCausalLM, BitsAndBytesConfig

MODEL_ID = "google/gemma-4-26b-it"  # 使用 instruction-tuned 版本（对话友好）

def load_model(quant_mode: str = "4bit"):
    """
    加载模型
    quant_mode: "none" | "8bit" | "4bit" | "cpu"
    """
    print(f"[加载] 模型: {MODEL_ID}，量化模式: {quant_mode}")

    tokenizer = AutoTokenizer.from_pretrained(MODEL_ID)

    if quant_mode == "4bit":
        # 4bit 量化：显存需求最低，推荐消费级显卡
        quant_config = BitsAndBytesConfig(
            load_in_4bit=True,
            bnb_4bit_compute_dtype=torch.bfloat16,
            bnb_4bit_use_double_quant=True,
            bnb_4bit_quant_type="nf4",
        )
        model = AutoModelForCausalLM.from_pretrained(
            MODEL_ID,
            quantization_config=quant_config,
            device_map="auto",
            torch_dtype=torch.bfloat16,
        )

    elif quant_mode == "8bit":
        # 8bit 量化：效果与 4bit 相当，但需要更多显存
        quant_config = BitsAndBytesConfig(load_in_8bit=True)
        model = AutoModelForCausalLM.from_pretrained(
            MODEL_ID,
            quantization_config=quant_config,
            device_map="auto",
        )

    elif quant_mode == "cpu":
        # CPU 模式：速度极慢，仅用于无 GPU 的环境测试
        model = AutoModelForCausalLM.from_pretrained(
            MODEL_ID,
            torch_dtype=torch.float32,
            device_map="cpu",
            low_cpu_mem_usage=True,
        )

    else:
        # 全精度：需要大量显存，速度最快
        model = AutoModelForCausalLM.from_pretrained(
            MODEL_ID,
            torch_dtype=torch.bfloat16,
            device_map="auto",
        )

    model.eval()
    print(f"[完成] 模型加载成功")
    return tokenizer, model


def chat(tokenizer, model, user_message: str, max_new_tokens: int = 512) -> str:
    """单轮对话推理"""
    messages = [{"role": "user", "content": user_message}]
    prompt = tokenizer.apply_chat_template(
        messages,
        tokenize=False,
        add_generation_prompt=True,
    )

    inputs = tokenizer(prompt, return_tensors="pt").to(model.device)

    with torch.no_grad():
        outputs = model.generate(
            **inputs,
            max_new_tokens=max_new_tokens,
            do_sample=True,
            temperature=0.7,
            top_p=0.9,
            repetition_penalty=1.1,
            pad_token_id=tokenizer.eos_token_id,
        )

    # 只返回新生成的 token
    generated = outputs[0][inputs["input_ids"].shape[-1]:]
    return tokenizer.decode(generated, skip_special_tokens=True)


def interactive_chat(tokenizer, model):
    """交互式多轮对话"""
    print("\n====== Gemma 4 26B 本地对话 ======")
    print("输入 'quit' 或 'exit' 退出\n")

    while True:
        user_input = input("你: ").strip()
        if not user_input:
            continue
        if user_input.lower() in ("quit", "exit", "q"):
            print("再见！")
            break

        print("Gemma: ", end="", flush=True)
        response = chat(tokenizer, model, user_input)
        print(response)
        print()


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description="Gemma 4 26B 本地推理")
    parser.add_argument(
        "--quant",
        choices=["none", "8bit", "4bit", "cpu"],
        default="4bit",
        help="量化模式（默认: 4bit）",
    )
    parser.add_argument("--prompt", type=str, default=None, help="单次推理提示词")
    args = parser.parse_args()

    tokenizer, model = load_model(quant_mode=args.quant)

    if args.prompt:
        response = chat(tokenizer, model, args.prompt)
        print(f"回复: {response}")
    else:
        interactive_chat(tokenizer, model)
