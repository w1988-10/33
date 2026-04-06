"""
Gemma 4 26B-A4B 本地 API 服务（兼容 OpenAI API 格式）
使用 FastAPI + Transformers 提供 HTTP 接口

安装依赖:
  pip install fastapi uvicorn transformers accelerate bitsandbytes torch

启动服务:
  python3 gemma_api_server.py --quant 4bit --port 8000

调用示例（curl）:
  curl http://localhost:8000/v1/chat/completions \
    -H "Content-Type: application/json" \
    -d '{"model":"gemma-4-26b","messages":[{"role":"user","content":"你好"}]}'
"""

import time
import uuid
import argparse
from typing import List, Optional

import torch
import uvicorn
from fastapi import FastAPI, HTTPException
from fastapi.responses import StreamingResponse
from pydantic import BaseModel
from transformers import AutoTokenizer, AutoModelForCausalLM, BitsAndBytesConfig, TextIteratorStreamer
from threading import Thread

# ---- 全局变量 ----
MODEL_ID = "google/gemma-4-26b-it"
tokenizer = None
model = None
app = FastAPI(title="Gemma 4 26B Local API", version="1.0")


# ---- 请求/响应模型 ----
class Message(BaseModel):
    role: str
    content: str

class ChatRequest(BaseModel):
    model: str = "gemma-4-26b"
    messages: List[Message]
    max_tokens: Optional[int] = 512
    temperature: Optional[float] = 0.7
    top_p: Optional[float] = 0.9
    stream: Optional[bool] = False


# ---- API 路由 ----
@app.get("/health")
def health():
    return {"status": "ok", "model": MODEL_ID}

@app.get("/v1/models")
def list_models():
    return {
        "object": "list",
        "data": [{"id": "gemma-4-26b", "object": "model", "created": int(time.time())}],
    }

@app.post("/v1/chat/completions")
def chat_completions(req: ChatRequest):
    global tokenizer, model

    messages = [{"role": m.role, "content": m.content} for m in req.messages]
    prompt = tokenizer.apply_chat_template(
        messages, tokenize=False, add_generation_prompt=True
    )
    inputs = tokenizer(prompt, return_tensors="pt").to(model.device)

    gen_kwargs = dict(
        **inputs,
        max_new_tokens=req.max_tokens,
        do_sample=True,
        temperature=req.temperature,
        top_p=req.top_p,
        repetition_penalty=1.1,
        pad_token_id=tokenizer.eos_token_id,
    )

    if req.stream:
        streamer = TextIteratorStreamer(tokenizer, skip_prompt=True, skip_special_tokens=True)
        gen_kwargs["streamer"] = streamer

        thread = Thread(target=model.generate, kwargs=gen_kwargs)
        thread.start()

        def generate():
            import json
            for chunk in streamer:
                data = {
                    "id": f"chatcmpl-{uuid.uuid4().hex}",
                    "object": "chat.completion.chunk",
                    "choices": [{"delta": {"content": chunk}, "index": 0, "finish_reason": None}],
                }
                yield f"data: {json.dumps(data)}\n\n"
            yield "data: [DONE]\n\n"

        return StreamingResponse(generate(), media_type="text/event-stream")

    with torch.no_grad():
        outputs = model.generate(**gen_kwargs)

    generated = outputs[0][inputs["input_ids"].shape[-1]:]
    text = tokenizer.decode(generated, skip_special_tokens=True)

    return {
        "id": f"chatcmpl-{uuid.uuid4().hex}",
        "object": "chat.completion",
        "created": int(time.time()),
        "model": "gemma-4-26b",
        "choices": [
            {
                "index": 0,
                "message": {"role": "assistant", "content": text},
                "finish_reason": "stop",
            }
        ],
        "usage": {
            "prompt_tokens": inputs["input_ids"].shape[-1],
            "completion_tokens": len(generated),
            "total_tokens": inputs["input_ids"].shape[-1] + len(generated),
        },
    }


# ---- 加载模型 ----
def load_model(quant_mode: str = "4bit"):
    global tokenizer, model
    print(f"[加载] {MODEL_ID}，量化: {quant_mode}")

    tokenizer = AutoTokenizer.from_pretrained(MODEL_ID)

    quant_config = None
    if quant_mode == "4bit":
        quant_config = BitsAndBytesConfig(
            load_in_4bit=True,
            bnb_4bit_compute_dtype=torch.bfloat16,
            bnb_4bit_use_double_quant=True,
            bnb_4bit_quant_type="nf4",
        )
    elif quant_mode == "8bit":
        quant_config = BitsAndBytesConfig(load_in_8bit=True)

    model = AutoModelForCausalLM.from_pretrained(
        MODEL_ID,
        quantization_config=quant_config,
        device_map="auto",
        torch_dtype=torch.bfloat16 if quant_mode == "none" else None,
        low_cpu_mem_usage=True,
    )
    model.eval()
    print("[完成] 模型就绪，API 服务启动中...")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--quant", choices=["none", "8bit", "4bit", "cpu"], default="4bit")
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--host", type=str, default="0.0.0.0")
    args = parser.parse_args()

    load_model(quant_mode=args.quant)
    uvicorn.run(app, host=args.host, port=args.port)
