#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
M7-3 占位语音生成管线（试验用途，非发行配音）。

引擎：piper-tts 1.2.0（rhasspy/piper，MIT），onnxruntime CPU 推理；
语音模型：zh_CN-huayan-medium（rhasspy/piper-voices，MIT），模型文件不入库，
按 docs/qa/m7_audio.md「配音管线（M7-3 试验）」一节的命令下载到本地目录后用 --model 指定。

前置（本机一次，不进工程）：
  /usr/bin/python3.10 -m venv /tmp/piper-venv --without-pip
  /usr/bin/python3.10 -m pip install --target=/tmp/piper-venv/lib/python3.10/site-packages \
      "piper-tts==1.2.0"
  下载模型：zh_CN-huayan-medium.onnx / .onnx.json（见 QA 报告链接）

运行示例：
  PYTHONPATH=/tmp/piper-venv/lib/python3.10/site-packages /usr/bin/python3.10 \
      tools/audio/generate_voice.py \
      --model /path/to/zh_CN-huayan-medium.onnx \
      --text "酒里有话，灯下有人。" \
      --out assets/audio/voice/voice_placeholder_01.wav

说明：当前仅产出单声道 16-bit WAV 占位样本；角色台词对接、分句、语速/情绪调节
归入 M7-3 正式配音阶段，本脚本不接对话管线。
"""

import argparse
import pathlib
import wave

from piper import PiperVoice


def main() -> None:
    ap = argparse.ArgumentParser(description="piper 占位语音生成（CPU）")
    ap.add_argument("--model", required=True, help="piper .onnx 模型路径")
    ap.add_argument("--text", required=True, help="要合成的文本")
    ap.add_argument("--out", required=True, help="输出 WAV 路径")
    ap.add_argument("--length-scale", type=float, default=1.0, help="语速系数，越大越慢")
    args = ap.parse_args()

    voice = PiperVoice.load(args.model)
    out = pathlib.Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(out), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(voice.config.sample_rate)
        voice.synthesize(args.text, w, length_scale=args.length_scale)
    print("wrote %s" % out)


if __name__ == "__main__":
    main()
