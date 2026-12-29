# 命令行手册（ZPromptCLI.exe）

## 约定

- 通用选项可放在命令前后任意位置：`--data=<目录>` 指定数据目录（默认 `<exe目录>\data`，也读环境变量 `ZPROMPT_DATA_DIR`）；`--json` 让 `list` / `search` / `add` / `polish` / `tags` 输出紧凑 JSON。
- 所有输出为 UTF-8；Windows 控制台代码页不是 UTF-8 时，程序内部完成参数与输出转换，中文正文与中文路径正常往返。
- 退出码：成功 0，命令用法错误或执行失败非 0；`--selftest` 全部通过为 0。
- 选项都用 `--键=值` 的等号写法，值里可以有空格与中文，不需要额外引号规则之外的转义。

## 命令一览

- `list [--search=词] [--tag=标签] [--favorites] [--json]` — 列出提示词，可按关键词、标签、只看收藏筛选。纯文本每条形如 `#5 [manual] 小红书文案  标签:运营,文案  使用:0`，按更新时间倒序。
- `search --search=词 [--json]` — 按关键词搜索（与 `list --search=` 等价，语义更直白）。
- `add --title=标题 --body=正文 [--tags=标签1,标签2] [--source=manual|paste|voice|mcp] [--json]` — 新增一条。标题为空时取正文前 24 个字符；标签中英文逗号均可，按首次出现去重；成功输出 `已保存 #id 标题`（`--json` 时输出条目 JSON）。
- `polish --style=simplify|structured|role|translate --text=内容 [--json]` — 用离线规则润色一段文本并输出；`--json` 输出 `{"style":...,"result":...}`。空文本返回错误提示，非 0 退出。
- `export --out=文件.json` — 导出全部提示词与模板；`--out` 省略时写到 `<数据目录>\prompts-export.json`。
- `import --in=文件.json` — 导入；标题与正文都相同的条目跳过，输出新增与跳过数量。
- `tags [--json]` — 列出全部标签（跨所有提示词去重后按区域排序）。
- `asr-health` — 读取设置里的 zASR-Studio 地址并调用 `/api/health`，输出服务版本、引擎与后处理信息，失败时输出原因并非 0 退出。
- `asr --path=音频 [--language=zh|en|...]` — 调 `/api/transcribe_path` 转写本地音频文件并输出文本。
- `asr --base64=数据 [--format=wav] [--language=...]` — 调 `/api/transcribe_base64` 转写。
- `route --text=文本` — 调 `/api/route` 把文本回填到当前焦点窗口（是否成功取决于服务与焦点窗口）。
- `--mcp-stdio` — 进入 MCP stdio 服务模式，见 MCP_API.md。
- `--selftest` — 运行核心逻辑自测，逐项输出 `PASS 名称`，最后输出 `fails=0` 与 `Z_PROMPT_STUDIO_SELFTEST_OK`。
- `--version` / `-v` — 输出版本号（当前 `1.0.0`）。
- `--help` / `-h` / `help` — 输出用法。

## 示例

```powershell
# 新增并查看
.\build\bin\laz\ZPromptCLI.exe --data=.\data add --title="日报模板" --body="请把 {{今日记录}} 整理成三条要点，每条一句话。" --tags=工作,日报
.\build\bin\laz\ZPromptCLI.exe --data=.\data list
.\build\bin\laz\ZPromptCLI.exe --data=.\data list --tag=工作 --json

# 离线润色
.\build\bin\laz\ZPromptCLI.exe polish --style=structured --text="帮我写个周报，嗯，要三点，大概两百字"
.\build\bin\laz\ZPromptCLI.exe polish --style=simplify --text="嗯，那个，帮我把这个总结一下，就是 summarise 一下，谢谢"

# 备份与恢复
.\build\bin\laz\ZPromptCLI.exe --data=.\data export --out=.\prompts-backup.json
.\build\bin\laz\ZPromptCLI.exe --data=.\data import --in=.\prompts-backup.json

# 自测与版本
.\build\bin\laz\ZPromptCLI.exe --selftest
.\build\bin\laz\ZPromptCLI.exe --version
```

## 4 个润色模板（离线规则）

- `simplify` 精简 — 去掉口语填充词（「嗯，」「那个，」「就是说，」等）与重复句，保留核心要求。
- `structured` 结构化 — 把原文整理成「【目标】/【背景】/【要求】/【输出格式】」四段，背景缺失时提示可留空。
- `role` 角色设定 — 先给出资深专家角色，再复述任务并补充「先给结论 / 信息不足先列问题」等输出约束。
- `translate` 转英文 — 无 LLM 时给出英文包装指令与要求（英文输出），不是逐句机器翻译。

配置了 OpenAI 兼容 LLM 端点后，图形界面的润色优先走 LLM 并在失败时回退到以上规则；命令行 `polish` 始终走离线规则，便于脚本稳定复现。

## 退出码与错误输出

- 参数缺失或未知命令：输出中文提示（如 `未知命令：xxx（使用 --help 查看用法）`）并返回非 0。
- 润色空文本、`--in` 为空、导入文件不存在、听写服务不可达等情况输出可读原因并返回非 0，不抛出未捕获异常。