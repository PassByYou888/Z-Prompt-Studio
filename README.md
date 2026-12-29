# Z-Prompt Studio

本地提示词资产工作台：**记录 → 润色 → 存库 → 复用**。把散落在聊天窗口、剪贴板和备忘录里的提示词收进一个本地桌面工具，打标签、可搜索、一键复制或回填。

- 定位：面向每天使用 AI 客户端的普通用户与开发者的本地工具（Windows x64 为第一交付目标）。
- 形态：Lazarus / FPC 原生 LCL 桌面程序（托盘常驻 + 全局热键 `Ctrl+Alt+P`）+ `zprompt-cli` 命令行 + 标准 MCP stdio 服务（8 个工具）。
- 本地优先：SQLite 存储（`data/prompts.db`）+ INI 设置（`data/settings.ini`），默认不上传、不装键盘钩子。
- 当前版本：**v1.0.0**（A0 复用审计、A1 纵向切片、A2 桌面 UI、A3 CLI/MCP、A4 文档与门禁）。

## 功能概览

- **记录入口** — 手动输入；抓取剪贴板最近一条文本；语音听写（选择音频文件，调本机 zASR-Studio 转写）。
- **提示词润色** — 4 个模板：精简、结构化、角色设定、转英文。原文保留，可对比、应用结果、恢复原文；无 LLM 时走离线规则，配置 OpenAI 兼容服务后由 LLM 产出。
- **提示词库** — 标题、正文、标签、来源、创建时间、更新时间、使用次数、收藏；关键词搜索、标签筛选、只看收藏。
- **变量占位符** — 正文里的 `{{变量}}` 自动提取，弹窗填值后「生成并写入正文」；未填变量有提示。
- **导入导出** — JSON 导出与导入（提示词与自定义模板），重复条目自动跳过。
- **设置** — zASR-Studio 地址与连接测试、LLM 地址与模型、聚焦投递开关（默认关闭）、模板管理（内置模板不可删）、清空全部提示词。
- **主题与状态** — 浅色 / 深色双主题；空库、润色完成、听写服务未检测都在界面与状态栏有明确提示。
- **托盘与热键** — 托盘图标与菜单（显示主窗 / 开始听写 / 退出）、全局热键 `Ctrl+Alt+P` 呼出主窗；点主窗关闭按钮即退出并注销热键。

不做的事情：不做全局键盘监听或按键记录；不做新 ASR / TTS 引擎；不做聊天客户端、云同步或在线提示词商城；不做翻译工作台（「转英文」只是一个润色模板）。

## 界面截图

界面按 Z 系 Flux Workbench 设计语言重写：左侧深色品牌导航轨、顶部命令栏、白色圆角卡片工作区、靛蓝主按钮与浅 / 深双主题语义色板。

主界面（浅色，5 条演示数据）：

![主界面浅色](docs/images/01_main_light.png)

结构化模板润色对比（原文保留在正文区，结果在下方对比区）：

![规则润色](docs/images/02_polish.png)

应用润色结果并保存：

![应用润色结果](docs/images/03_polished_applied.png)

主界面（深色主题）：

![主界面深色](docs/images/04_main_dark.png)

设置对话框（听写与润色服务、模板管理、本地数据）：

![设置](docs/images/05_settings.png)

变量填充对话框（`{{产品名称}}` 自动提取）：

![变量填充](docs/images/06_vars.png)

首次启动（空库）：

![空库](docs/images/07_empty.png)

删除确认（中文确认对话框）：

![删除确认](docs/images/08_confirm_delete.png)

## 构建

需要：Windows x64、Lazarus（含 `lazbuild`）与 FPC 3.2.2；SQLite 使用系统自带的 `winsqlite3.dll`。

```text
lazbuild ZPromptStudio\ZPromptStudio.lpi --bm=Release
lazbuild ZPromptCLI\ZPromptCLI.lpi --bm=Release
```

产物：`build/bin/laz/ZPromptStudio.exe`（桌面主程序）与 `build/bin/laz/ZPromptCLI.exe`（CLI + MCP）。

`pmmake.pms` 是等价的 PascalMake 工程描述，可用 `pmmake pmmake.pms --dry-run` 校验。

## 三步上手

1. 启动 `ZPromptStudio.exe`（首次会自动建库并写入 4 个内置润色模板）。
2. 记录：点「抓取剪贴板」或直接在右侧输入标题 / 标签 / 正文（正文里的 `{{变量}}` 会被自动识别）。
3. 润色并保存：在下方选模板点「润色」→「应用结果」→「保存」；之后在左侧列表搜索 / 点标签筛选 / 点「复制」或「填充变量」。

数据目录选择顺序：`--data=<目录>` > 环境变量 `ZPROMPT_DATA_DIR` > 程序同级的 `data\` 目录。

## CLI

```text
ZPromptCLI.exe list [--search=词] [--tag=标签] [--favorites] [--json]
ZPromptCLI.exe search --search=词 [--json]
ZPromptCLI.exe add --title=标题 --body=正文 [--tags=标签1,标签2] [--source=manual|paste|voice|mcp] [--json]
ZPromptCLI.exe polish --style=simplify|structured|role|translate --text=内容 [--json]
ZPromptCLI.exe export --out=文件.json
ZPromptCLI.exe import --in=文件.json
ZPromptCLI.exe tags
ZPromptCLI.exe asr-health | asr --path=音频 | route --text=文本
ZPromptCLI.exe --mcp-stdio        # 标准 MCP stdio 服务
ZPromptCLI.exe --selftest         # 核心逻辑自测
ZPromptCLI.exe --data=<目录>      # 指定数据目录（可放在任意命令前后）
```

更多示例见 [docs/CLI.md](docs/CLI.md)。

## MCP

`ZPromptCLI.exe --mcp-stdio --data=<目录>` 提供行分隔 JSON-RPC 2.0（MCP）服务，支持 `initialize`、`notifications/initialized`、`ping`、`tools/list`、`tools/call`：

`prompt_list`、`prompt_search`、`prompt_add`、`prompt_get`、`prompt_delete`、`prompt_polish`、`prompt_transcribe`、`prompt_route`。

详见 [docs/MCP_API.md](docs/MCP_API.md)。命令行输出始终是 UTF-8。

## 复用与依赖

- 听写与回填：转调本机 zASR-Studio 的 HTTP 接口（`/api/health`、`/api/transcribe_path`、`/api/text/process`、`/api/route`），默认地址 `http://127.0.0.1:8781`，可在设置里修改。
- 润色：默认可离线完成的规则润色；显式配置 OpenAI 兼容接口（如本地推理服务）后，4 个模板改由 LLM 产出，失败自动回退规则。
- 第三方组件：Lazarus LCL、FPC RTL/FCL（`fphttpclient`、`fpjson`、`jsonparser`、`IniFiles`、`sqlite3conn` 绑定的系统 `winsqlite3.dll`）。详见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

## 目录结构

- `src/` — 核心库：Core、Store、Polish、ASR、Settings、Capture、CLI
- `ZPromptStudio/` — 桌面主程序，.lfm 与 .pas 成对：Main、SettingsForm、VarsForm、ConfirmForm、Theme；界面自绘层：GdiPlus（GDI+ 扁平绑定）、Render（抗锯齿表面 TZSurface）、UiKit（按钮 / 卡片 / 导航轨 / 对话框头 / 自绘列表）
- `ZPromptCLI/` — 命令行与 MCP 入口
- `scripts/` — 演示数据、截图、真机端到端验收、MCP 验收脚本
- `docs/` — 产品、设计、UI、架构、复用审计、验证记录与界面截图
- `pmmake.pms` — PascalMake 工程定义

## 文档

- [docs/PRODUCT.md](docs/PRODUCT.md) 产品定义与范围
- [docs/REUSE_AUDIT.md](docs/REUSE_AUDIT.md) 复用审计（A0）
- [docs/architecture.md](docs/architecture.md) 架构与模块划分
- [docs/DESIGN.md](docs/DESIGN.md) 关键设计决策
- [docs/UI_DESIGN.md](docs/UI_DESIGN.md) 界面设计（窗体、控件、状态、主题）
- [docs/CLI.md](docs/CLI.md) 命令行手册
- [docs/MCP_API.md](docs/MCP_API.md) MCP 工具说明
- [docs/verification.md](docs/verification.md) 验证记录（自测 / 冒烟 / 真机键鼠 / MCP）
- [PLATFORM_COMPATIBILITY.md](PLATFORM_COMPATIBILITY.md) 平台与依赖兼容性
- [llms.txt](llms.txt) 给大模型的精简项目说明

## 验证摘要（v1.0.0，本机实测）

- `ZPromptCLI.exe --selftest`：26/26 PASS
- `ZPromptStudio.exe --smoke`：17/17 PASS
- 真机键鼠端到端（`scripts/gui_e2e.py`）：25/25 PASS（真实点击与输入，核对 SQLite 与截图）
- MCP stdio 端到端（`scripts/mcp_e2e.py`）：14/14 PASS
- 界面截图 8 张，全部为单窗口客户区抓取（PrintWindow，不读屏幕 DC）

## 已知边界

- 语音听写目前是「选择音频文件 → zASR-Studio 转写」，没有做实时麦克风采集与按住说话浮窗；zASR-Studio 未启动时界面会显示「听写服务：未检测到（仅文本可用）」，听写按钮给出可读提示并引导改用剪贴板或手动输入。
- 主进程拉起 / 停止 zASR-Studio 等子进程的 zShell + LingoFuse 结构尚未接入，本版直接通过 HTTP 调用已运行的服务，不会自行拉起或留下孤儿进程。
- 「转英文」模板在未配置 LLM 时是确定性的英文包装指令，不是机器翻译。
- ZToolBox / Z-UpdateCenter 登记与三渠道 Release 打包尚未完成，见 [docs/verification.md](docs/verification.md)。

## 许可证

MIT，见 [LICENSE](LICENSE)。
