# A0 复用审计

立项阶段先盘点「已有的能不能复用」，再决定「要新建什么」。结论：核心链路全部可以落在已有能力上，新建的只有界面、存储封装、润色模板与协议适配。

## 复用项

- **zASR-Studio（本机听写服务）** — 复用其 HTTP 接口，不新建音频或识别引擎。使用的端点：`GET /api/health`、`POST /api/transcribe_path`、`POST /api/transcribe_base64`、`POST /api/route`，以及可选的 `POST /api/text/process`（听写文本的中文纠错）。默认地址 `http://127.0.0.1:8781`，可在设置中修改。服务未运行时只降级、不报错退出。
- **系统 SQLite（`winsqlite3.dll`）** — 沿用系列内桌面工具直接加载系统 SQLite 的做法，不随包分发 DLL，不改动系统组件。封装为 `TPromptStore`，见 `src/ZPrompt.Store.pas`。
- **Lazarus / FPC 3.2.2 工具链与 LCL** — 桌面界面使用 LCL 标准控件，窗体用 `.lfm` 与 `.pas` 成对实现；JSON 用 `fpjson`，HTTP 客户端用 `fphttpclient`，INI 用 `IniFiles`，全部为 FPC 自带 FCL 单元，无额外第三方包。
- **同类项目 Z-LocalDocs 的工程结构** — 只参考仓库布局、文档分工、截图存放方式、提交信息风格与工程描述文件（`pmmake.pms`）的写法，未复制其 Python 源码；Z-Prompt Studio 全部为 Pascal 实现，架构与存储独立。
- **OpenAI 兼容接口** — 润色可选接任意 OpenAI 兼容端点（本地推理服务或自建网关），只保存地址与模型名，不保存密钥，不内置任何厂商 SDK。

## 新建项

- 提示词库数据模型与 SQLite 封装（提示词表、模板表、索引、导入导出、去重、使用计数）。
- 4 个润色模板的离线规则实现与 LLM 调用编排（含失败回退）。
- 变量占位符提取与回填、剪贴板抓取、聚焦投递开关。
- 桌面界面：主窗体、设置对话框、变量填充对话框、中文确认对话框、浅深主题色板、托盘与全局热键。
- 单窗口客户区截图工具（PrintWindow 渲染到自建位图，不读屏幕 DC）。
- 命令行与 MCP stdio 服务端（行分隔 JSON-RPC 2.0，8 个工具）。

## 未采用的方向与原因

- 新建独立语音识别引擎：与已有听写服务重复，且会把轻量工具拖成模型分发工程。
- 全局键盘钩子或剪贴板历史守护进程：涉及隐私与常驻权限，普通用户不易接受，也超出「提示词库」职责。
- 网页版或浏览器插件：需要账号与联网，不能覆盖命令行与智能体调用场景。
- 把 4 个润色模板做成在线服务：离线规则已经能在无网络、无模型时产出可用结果，联网只作为可选增强。

## 许可证与来源

- 本仓库代码均为原创，许可证 MIT。
- 编译与运行依赖（Lazarus LCL、FPC RTL/FCL、系统 SQLite、可选的 zASR-Studio 与 LLM 端点）见 [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)。