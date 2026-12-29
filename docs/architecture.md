# 架构

## 总览

三个入口共享同一套核心单元：桌面主程序 `ZPromptStudio.exe`，命令行与 MCP 服务 `ZPromptCLI.exe`。核心不依赖任何界面单元，数据落在同一个数据目录。

```mermaid
flowchart LR
  GUI["ZPromptStudio.exe 桌面界面"] --> CORE
  CLI["ZPromptCLI.exe 命令行"] --> CORE
  MCP["ZPromptCLI.exe --mcp-stdio"] --> CORE
  subgraph CORE["src 核心库"]
    C["Core 类型与工具"]
    S["Store SQLite"]
    P["Polish 润色"]
    A["ASR 听写客户端"]
    SET["Settings INI"]
    CAP["Capture 单窗口截图"]
  end
  S --> DB[("prompts.db")]
  SET --> INI[("settings.ini")]
  A --> ZASR["zASR-Studio HTTP 127.0.0.1:8781"]
  P --> LLM["OpenAI 兼容端点（可选）"]
  A --> P
```

## 单元职责

- `src/ZPrompt.Core.pas` — 版本号、`TPromptItem` 与 `TPromptTemplate` 记录类型、数据目录解析、标签规范化与 CSV 解析、`{{变量}}` 提取与回填、口语填充词清理、UTF-8 安全截断、JSON 字符串转义。
- `src/ZPrompt.Store.pas` — `TPromptStore`：加载 SQLite 动态库、建表建索引、种子写入 4 个内置模板、提示词增删改查、搜索与标签筛选、收藏、使用计数、模板管理、JSON 导出与导入（按标题加正文去重）、UTF-8 文件读写。
- `src/ZPrompt.Polish.pas` — 4 个润色模板的离线规则实现、`HttpPostJson` / `HttpGetText` 轻量 HTTP 客户端、`CallLLM` 与 `CallASRProcessText` 可选编排；外部服务失败一律回退规则结果。
- `src/ZPrompt.ASR.pas` — zASR-Studio 客户端：地址规范化、`/api/health` 探测、按路径或 base64 转写、聚焦回填。
- `src/ZPrompt.Settings.pas` — `settings.ini` 读写（`[ui]` 与 `[service]` 两段），带范围校验。
- `src/ZPrompt.Capture.pas` — 把指定窗口客户区渲染进自建 32 位 DIB 位图并保存 PNG，只用于验收截图与文档出图。
- `src/ZPrompt.CLI.pas` — 命令行参数解析、子命令、自测 `--selftest`、MCP 服务端（JSON-RPC 2.0 行协议与 8 个工具分发）。
- `ZPromptStudio/ZPromptStudio.Main.pas` — 主窗体逻辑：列表加载与筛选、编辑与保存、剪贴板抓取、听写、润色对比、变量对话框、收藏、复制、回填、删除确认、导出导入、主题切换、托盘与热键、单次冒烟 `--smoke` 与截图 `--shot`。
- `ZPromptStudio/ZPromptStudio.SettingsForm.pas` — 设置对话框：服务地址与连接测试、LLM 配置、聚焦投递开关、模板增删改、清空全部提示词。
- `ZPromptStudio/ZPromptStudio.VarsForm.pas` — 变量填充对话框：两列表格、实时预览、未填提醒。
- `ZPromptStudio/ZPromptStudio.ConfirmForm.pas` — 中文确认对话框（替代系统 `MessageDlg` 的英文按钮）。
- `ZPromptStudio/ZPromptStudio.Theme.pas` — 浅色与深色语义色板及各类控件的统一样式套用函数。
- `ZPromptStudio/ZPromptStudio.GdiPlus.pas` — GDI+ 扁平绑定（复用自 Z-Studio 渲染层）。
- `ZPromptStudio/ZPromptStudio.Render.pas` — 抗锯齿绘制表面 `TZSurface`：圆角、渐变、文字、线、圆、弧与裁剪。
- `ZPromptStudio/ZPromptStudio.UiKit.pas` — 自绘控件库：`TZPromptButton`、`TZPromptCard`、`TZPromptDialogHeader`、`TZPromptRail`、`TZPromptList`、图标与分隔/胶囊控件；`OnClick` 只由 LCL 触发一次。

## 数据流

```mermaid
sequenceDiagram
  participant U as 用户
  participant G as 主窗口
  participant S as TPromptStore
  participant P as Polish
  participant Z as zASR-Studio
  U->>G: 输入或抓取剪贴板或语音听写
  G->>Z: 听写时调用 /api/transcribe_path
  Z-->>G: 转写文本
  U->>G: 选模板并点击“润色”
  G->>P: 规则润色（可选先经 /api/text/process 或 LLM）
  P-->>G: 润色结果，原文保留
  U->>G: 应用结果并保存
  G->>S: UpdatePrompt 或 AddPrompt
  S-->>G: 写入 prompts.db
```

## 存储

- 文件：`<数据目录>/prompts.db`（SQLite）与 `<数据目录>/settings.ini`（INI，无 BOM，UTF-8）。
- 数据目录优先级：命令行 `--data=<目录>` > 环境变量 `ZPROMPT_DATA_DIR` > 可执行文件同级 `data` 目录。
- 表 `prompts`：`id` 自增主键，`title`、`body`、`tags`（英文逗号分隔）、`source`（`manual` / `paste` / `clipboard` / `voice` / `import` / `mcp` 等）、`created_at`、`updated_at`（ISO 风格本地时间）、`use_count`、`favorite`。索引 `idx_prompts_updated` 按更新时间倒序。
- 表 `templates`：`id` 自增主键，`name` 唯一，`body` 模板说明，`builtin` 标记。打开数据库时用 `INSERT OR IGNORE` 写入 4 个内置模板：`simplify`、`structured`、`role`、`translate`。
- 建表用 `CREATE TABLE IF NOT EXISTS`，打开即保证结构存在，无需单独迁移步骤。
- 标签筛选用 `',' || tags || ','` 形式做整词匹配，避免「周报」命中「周报模板」这类子串误配。

## 协议与进程边界

- MCP 服务端读标准输入逐行解析 JSON-RPC 2.0 请求，向标准输出逐行写响应；通知类消息（无 `id`）不回复。工具返回值统一包装为 `content` 文本数组与 `isError`。
- 命令行在 Windows 上对参数与控制台输出做 UTF-8 与系统代码页之间的转换，保证中文路径、中文正文在命令行往返不乱码。
- 桌面程序不创建子进程：听写与回填直接调用已运行的 zASR-Studio HTTP 服务；服务未启动时只显示「未检测到（仅文本可用）」，不会拉起服务也不会留下孤儿进程。
- 待补齐边界：用 zShell 加 LingoFuse 作为主进程管理子进程的形态尚未接入。本版选择纯 HTTP 直连，理由是 zASR-Studio 是可独立运行的服务，且题目只要求「转调」；接入子进程管理后可在设置里增加「随本工具启动听写服务」的选项，不影响现有协议与数据。

## 界面线程模型

桌面程序在 LCL 主线程内同步处理操作。网络调用（听写转写、连接测试、LLM 润色）带超时并在完成后立即回填界面；超时或失败给出可读提示。当前版本未引入后台线程池，长音频转写期间主界面会等待返回，这是已记录的体验边界。

## 启动与退出

- 启动：解析参数与数据目录 → 加载设置 → 打开数据库并种子模板 → 套用主题 → 注册热键与托盘 → 刷新列表与听写服务状态。
- 顶栏或左侧导航轨的主题按钮即时切换并写回 `settings.ini`，下次启动沿用。
- 关闭主窗体即退出程序，并在销毁时注销热键、隐藏托盘图标、关闭数据库；托盘菜单提供「显示主窗口」「开始听写」「退出」，热键与托盘点击都会把主窗恢复并置前。
- 验收参数（`--shot=`、`--shot-dialog=`、`--demo=`、`--smoke=`、`--theme=`）在完成对应动作后自动关闭程序，供截图脚本与自动冒烟使用。