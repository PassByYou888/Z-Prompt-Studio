# 验证记录（v1.0.0）

验证环境：Windows x64，Lazarus（LCL）与 FPC 3.2.2，Release 构建，CPU 环境。以下结果均为本版本实际运行所得，可复现命令附在每节末尾。

## 1. 构建

- `lazbuild ZPromptStudio\ZPromptStudio.lpi --bm=Release` → 生成 `build/bin/laz/ZPromptStudio.exe`，编译通过（仅 2 条提示与 1 条注释级信息）。
- `lazbuild ZPromptCLI\ZPromptCLI.lpi --bm=Release` → 生成 `build/bin/laz/ZPromptCLI.exe`，编译通过。

## 2. 命令行核心自测（26/26 PASS）

`ZPromptCLI.exe --selftest`，结果 `fails=0` 与 `Z_PROMPT_STUDIO_SELFTEST_OK`。覆盖：数据库打开与空库计数、新增三条、读取、修改、使用计数累加、关键词搜索、标签筛选、只看收藏、标签列表、变量提取与回填、4 个模板润色、空文本润色安全、内置模板种子、模板新增与改名、JSON 导出、导入、往返数量一致、导入去重、清空、删除。

```powershell
.\build\bin\laz\ZPromptCLI.exe --selftest --data=.\build\selftest
```

## 3. 桌面冒烟（17/17 PASS）

`ZPromptStudio.exe --data=<dir> --smoke=<txt>`，结果 `fails=0` 与 `Z_PROMPT_STUDIO_UI_SMOKE_OK`。覆盖：窗体可见、标题正确、自绘列表行数与当前行（`list_rows`，替代旧 TStringGrid 的 `grid_columns`）、模板下拉项、导航轨项、数据库打开、写入、字段回读、界面搜索命中、切深色、切浅色、空原文润色安全、选中结构化模板、界面润色、应用润色、变量识别、删除。

```powershell
.\build\bin\laz\ZPromptStudio.exe --data=.\build\smoke_data --smoke=.\build\smoke.txt
```

## 4. 真机键鼠端到端（25/25 PASS）

`scripts/gui_e2e.py` 用真实鼠标事件点击按钮、用真实键盘事件输入文本，回读控件文本与 SQLite 数据核对，全程对单窗口客户区截图留证。流程与结果：

- 启动主窗，初始 5 条演示数据（`window_open`、`start_count_5`）。
- 新建并真实键入标题 / 标签 / 正文（`typed_title`、`typed_tags`、`typed_body`），保存后条目落库、正文与标签回读一致（`new_saved`、`new_body`、`new_tags`、`count_6`）。
- 收藏切换与持久化（`favorite_on`、`favorite_off`）。
- 复制到剪贴板后读剪贴板核对（`copy_clipboard`）。
- 打开变量填充对话框（`vars_dialog_open`）。
- 搜索框真实输入并加载结果（`search_typed`、`search_result_loaded`），选中「小红书文案」（`row_selected_xhs`）。
- 真实点击「润色」与「应用结果」并保存，从库中读回包含结构化段落（`polish_applied_saved`）。
- 真实点击「删除」弹出中文确认框（`delete_confirm_open`），确认后对话框关闭、条目从库中删除（`delete_confirm_closed`、`deleted_from_db`、`count_after_delete`）。
- 点击主题按钮写回 `settings.ini` 为 `dark`（`theme_saved_dark`）。
- 打开设置对话框（`settings_dialog_open`），关闭退出（`app_exited`），退出后数据库完整（`db_intact_after_exit`）。

2026-12-29 UI 按 Z 系 Flux Workbench 风格重写后的复测发现两个切换型按钮（收藏、主题）点一下会抵消：根因是自定义 `TZPromptButton`/`TZPromptRail` 在 `MouseUp`/`MouseDown` 里手动调用 `Click`，而 LCL `TControl.WMLButtonUp` 本身已触发一次 `OnClick`，一次点击触发两次。改为只由 LCL 触发 `OnClick` 后复测 25/25 PASS，CLI 自测 26/26、冒烟 17/17、MCP 14/14 同步回归通过。

```powershell
python scripts\gui_e2e.py
```

日志：`build/e2e_log.txt`；中间截图：`build/e2e/e2e_*.png`（构建产物目录，不入库）。

## 5. MCP stdio 端到端（14/14 PASS）

`scripts/mcp_e2e.py` 真实启动 `ZPromptCLI.exe --mcp-stdio`，逐行 JSON-RPC 往返。结果 `MCP_E2E_OK`：

- `initialize` 服务名为 `z-prompt-studio`，`ping` 返回空结果。
- `tools/list` 返回 8 个工具且名称完全匹配。
- `tools/call` 依次验证：`prompt_add` 落库并返回 id；`prompt_search` 命中新条目；`prompt_get` 回读一致；`prompt_polish` 结构化模板产出四段；`prompt_polish` 角色模板产出非空结果；`prompt_list` 按标签筛出 1 条；`prompt_delete` 返回 `{"deleted":1}`；删除后搜索为空；调用不存在工具返回 `isError=true`。

```powershell
python scripts\mcp_e2e.py
```

## 6. 界面截图（8 张，单窗口客户区）

`scripts/capture_shots.ps1` 驱动程序自带 `--shot=`，由 `PrintWindow` 离屏渲染客户区后保存 PNG，不经屏幕 DC：

- 浅色主界面、结构化润色对比、应用润色结果、深色主界面、设置对话框、变量填充对话框、空库首启，共 7 张由脚本生成到 `docs/images/01` 至 `07`。
- 删除确认对话框 1 张（`08_confirm_delete.png`）取自真机 E2E 对确认窗体的单窗口捕获。

逐张人工目检结论：浅色与深色下文字清晰、无控件遮挡或文本越界；深色状态栏与底部提示可读；正文区与对比区为 12 号字；对话框内容完整；全部截图无桌面、任务栏、托盘或其他窗口入镜。

## 7. 仓库门禁

- 排版门禁 `check_md_layout.ps1`：0 违规（短能力矩阵均满足列数、行数与单元格长度限制；无框线字符、无 Tab 对齐、无字符制图）。
- 隐私门禁 `check_submit_privacy.ps1`：0 违规（无机器名、无硬件型号、无盘符绝对路径、无用户名与凭据）。
- 仓库审计 `audit_repo.py`：PascalMake 干跑通过（2 工程，2 个 `.lpi`）；LCL 界面工程 1 个，分类 `mixed`（4 个 `.lfm` + `.pas` 设计器窗体；`code_forms=1` 为自绘控件库 `ZPromptStudio.UiKit.pas`，它是控件类单元而非窗体，不承载布局，布局全在 4 个 `.lfm` 中，理由见 `docs/DESIGN.md`）；纯代码拼窗体的违规计数为 0。

## 8. 未验证与已知缺口

- **zASR-Studio 真实转写链路**：当前环境未启动该服务（`127.0.0.1:8781` 未监听），只实测了降级路径——启动时显示「听写服务：未检测（仅文本可用）」，听写按钮给出可读提示；`/api/transcribe_path`、`/api/transcribe_base64`、`/api/route` 的请求构造按服务接口文档实现，端到端转写尚未在本机联调。`scripts/mcp_e2e.py` 未覆盖 `prompt_transcribe` 与 `prompt_route` 的成功路径（无服务可连）。
- **LLM 润色链路**：未配置实际 LLM 端点，界面实测走的是离线规则；LLM 调用路径按 OpenAI 兼容 `/chat/completions` 实现，失败回退规则已由代码路径保证，但未做真实端点联调。
- **MCP 真实客户端接入**：已验证协议层端到端（14 项），尚未接入外部智能体客户端做工具调用回放。
- **ZToolBox / Z-UpdateCenter 登记、安装包、三渠道同哈希 Release**：未完成，属于 v1.0.0 之后的发布工作。
- **非 Windows 平台**：未编译、未实测，见 PLATFORM_COMPATIBILITY.md。
- **长音频转写期间界面响应**：网络调用在主线程同步执行，转写较慢时主界面会等待返回。