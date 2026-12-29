# MCP 服务说明

## 启动与协议

- 启动：`ZPromptCLI.exe --mcp-stdio --data=<目录>`（`--data` 可省略，按默认数据目录规则）。
- 传输：标准输入 / 标准输出，每行一条 JSON-RPC 2.0 消息，UTF-8，无 Content-Length 头；日志不写标准输出，避免污染协议流。
- 协议版本：`2024-11-05`；服务信息：`name = z-prompt-studio`，`version = 1.0.0`。
- 已实现方法：`initialize`、`notifications/initialized`（通知，不回复）、`ping`（返回空对象）、`tools/list`、`tools/call`。
- 错误处理：非法 JSON 返回 `-32700 Parse error`；非对象请求返回 `-32600 Invalid Request`；未知方法返回 `-32601 Method not found`；无 `id` 的通知不回复；工具执行失败走 `result.isError = true` 而不是协议级错误。

## 客户端配置示例

多数 MCP 客户端接受如下形态的服务器条目（命令与参数按本机解压位置调整）：

```json
{
  "mcpServers": {
    "z-prompt-studio": {
      "command": "<path-to-ZPromptCLI.exe>",
      "args": ["--mcp-stdio", "--data=<local-dir>"]
    }
  }
}
```

`command` 填 `ZPromptCLI.exe` 在本机的完整路径（Windows 下可用正斜杠 `build/bin/laz/ZPromptCLI.exe` 形式），`--data` 可省略以使用默认数据目录。

## 工具一览（8 个）

- `prompt_list(search?, tag?, favorites_only?)` — 列出提示词，可按关键词、标签、只看收藏筛选。返回条目数组的 JSON 文本。
- `prompt_search(query)` — 按关键词搜索（标题 / 正文 / 标签）。返回条目数组的 JSON 文本；`query` 为必填。
- `prompt_add(title?, body, tags?, source?)` — 新增一条，`body` 必填；`title` 为空时取正文前 24 个字符；`source` 默认 `mcp`。返回新条目 JSON（含 `id`）。
- `prompt_get(id)` — 按 `id` 读取一条；不存在时 `isError=true` 并返回「未找到提示词 #id」。
- `prompt_delete(id)` — 按 `id` 删除；返回 `{"deleted":id}`；不存在时 `isError=true`。
- `prompt_polish(text, style?)` — 用离线规则润色，`style` 取 `simplify` / `structured` / `role` / `translate`（也接受中文名 精简 / 结构化 / 角色设定 / 转英文），默认 `simplify`。返回 `{"style":"...","result":"..."}`；`text` 为空时 `isError=true`。
- `prompt_transcribe(path? | audio_base64?, format?, language?)` — 转调本机 zASR-Studio。传 `path` 调用 `/api/transcribe_path`；传 `audio_base64` 调用 `/api/transcribe_base64`（`format` 默认 `wav`，`language` 默认 `zh`）。两者都缺时 `isError=true`。返回转写文本；服务不可达或转写失败时 `isError=true` 并返回原因文本。
- `prompt_route(text)` — 转调 `/api/route` 把文本回填到当前焦点窗口；成功返回服务信息文本，失败 `isError=true`。该工具不受设置里「允许聚焦投递」开关限制（开关只约束桌面界面按钮），由调用方负责判断是否需要。

## 工具返回格式

`tools/call` 的 `result` 统一为：

```json
{
  "content": [{ "type": "text", "text": "<工具结果文本或 JSON>" }],
  "isError": false
}
```

## 报文示例

初始化：

```json
{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"my-client","version":"1.0"}}}
```

调用 `prompt_polish`：

```json
{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"prompt_polish","arguments":{"text":"帮我写个周报，嗯，要三点，大概两百字","style":"structured"}}}
```

返回文本（`content[0].text`）形如：

```json
{"style":"structured","result":"【目标】\n写个周报，要三点，大概两百字\n【背景】\n（请补充任务背景；没有特别背景可留空）\n【要求】\n- 直接给出可执行结果；信息不足时先列出需要确认的最关键问题\n【输出格式】\n分点列出，先给结论或成品，再给关键步骤与理由。"}
```

## 与命令行 / 桌面端的关系

- 三者读写同一个数据目录与同一个 `prompts.db`；MCP 服务启动时加载一次设置（服务地址、超时），运行期间不热重载。
- MCP 的 `prompt_polish` 只用离线规则，不调用 LLM、也不依赖网络，保证智能体调用稳定可复现。
- 端到端验证：`scripts/mcp_e2e.py` 真实启动 `ZPromptCLI.exe --mcp-stdio`，覆盖初始化、心跳、工具清单、增删查搜、润色、未知工具报错共 14 项，结果 14/14 PASS，见 verification.md。