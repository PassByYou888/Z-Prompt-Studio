# -*- coding: utf-8 -*-
"""生成 Z-Prompt Studio 演示数据（通过真实 CLI 写入 SQLite）。"""
import subprocess, sys, os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
EXE = os.path.join(ROOT, "build", "bin", "laz", "ZPromptCLI.exe")
DATA = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "demo_data")

PROMPTS = [
    ("项目周报生成", "请把下面零散的工作记录整理成一份正式的项目周报。\n要求：分为本周进展、风险与阻塞、下周计划三部分；每条不超过两句话；语气专业。\n原始记录：{{本周记录}}", "工作,周报"),
    ("会议纪要行动项", "你是资深项目经理。请把下面的会议记录整理成会议纪要与行动项清单。\n要求：行动项必须包含负责人、截止时间和验收标准；输出为分点列表。\n会议记录：{{会议记录}}", "工作,会议"),
    ("代码审查", "你是一名资深软件工程师。请审查下面的代码，找出正确性、安全性和可维护性风险，并给出修改建议。\n代码：{{代码片段}}", "代码,审查"),
    ("客户邮件润色", "请把下面的邮件草稿润色得更专业、简洁、有礼，保留所有事实与数字，不要新增承诺。\n原稿：{{邮件草稿}}", "沟通,邮件"),
    ("小红书文案", "写一篇小红书风格的产品体验文案，控制在一百五十字以内，包含一个真实使用场景和三个要点，最后给出三个话题标签。产品：{{产品名称}}", "运营,文案"),
]


def run(args):
    r = subprocess.run([EXE, "--data=" + DATA] + args, capture_output=True)
    out = r.stdout.decode("utf-8", "replace").strip()
    err = r.stderr.decode("utf-8", "replace").strip()
    if r.returncode != 0:
        print("FAIL", args, out, err)
        raise SystemExit(1)
    return out


if __name__ == "__main__":
    if os.path.exists(os.path.join(DATA, "prompts.db")):
        os.remove(os.path.join(DATA, "prompts.db"))
    for title, body, tags in PROMPTS:
        print(run(["add", "--title=" + title, "--body=" + body, "--tags=" + tags, "--source=manual"]))
    print(run(["list"]))
    print(run(["tags"]))