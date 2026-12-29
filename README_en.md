# Z-Prompt Studio

A local prompt asset workbench for Windows: **record -> polish -> store -> reuse**. Collect prompts that would otherwise be lost in chat windows, clipboards and notes into one local desktop tool that supports tags, search, one-click copy and variable fill-in.

- Audience: everyday AI client users and developers who write prompts repeatedly (Windows x64 first).
- Shape: Lazarus / FPC native LCL desktop app (tray icon + global hotkey `Ctrl+Alt+P`) + `zprompt-cli` command line + standard MCP stdio server (8 tools).
- Local first: SQLite storage (`data/prompts.db`) + INI settings (`data/settings.ini`); nothing is uploaded, no keyboard hook is installed.
- Current version: **v1.0.0** (A0 reuse audit, A1 core slice, A2 desktop UI, A3 CLI/MCP, A4 docs and gates).

## Capabilities

- **Capture** — manual typing; grab the latest clipboard text; voice dictation from a chosen audio file through zASR-Studio.
- **Polish** — 4 templates: simplify, structured, role, translate. Original text is kept; compare, apply and restore. Offline rules by default, optional OpenAI-compatible LLM.
- **Library** — title, body, tags, source, created/updated time, use count, favorite; search, tag filter, favorites-only view.
- **Variables** — `{{name}}` placeholders are extracted automatically; fill them in a dialog to generate the final body; unfilled variables are flagged.
- **Import / export** — JSON export and import (prompts and custom templates); duplicates are skipped.
- **Settings** — zASR-Studio URL with connection test, LLM URL and model, focus delivery switch (off by default), template manager (built-ins protected), clear all prompts.
- **Themes and states** — light and dark themes; empty library, polish done and dictation service unavailable all have clear on-screen feedback.
- **Tray and hotkey** — tray icon and menu (show main window, start dictation, exit) plus `Ctrl+Alt+P`; closing the main window exits and unregisters the hotkey.

Not doing: no global keyboard monitoring or key logging; no new ASR/TTS engine; no chat client, cloud sync or prompt marketplace; no translation workbench (the translate template is just a prompt template).

## Screenshots

The UI follows the Z-series Flux Workbench design language: a dark brand navigation rail on the left, a top command bar, white rounded card workspace, indigo primary buttons and matching light / dark semantic palettes.

Main window, light theme with 5 demo prompts:

![Main window light](docs/images/01_main_light.png)

Structured polish with original kept on top and result compared below:

![Polish compare](docs/images/02_polish.png)

Polished text applied back to the editor:

![Polished applied](docs/images/03_polished_applied.png)

Main window, dark theme:

![Main window dark](docs/images/04_main_dark.png)

Settings dialog (dictation and polish services, template manager, local data):

![Settings](docs/images/05_settings.png)

Variable fill dialog (`{{产品名称}}` extracted automatically):

![Variable fill](docs/images/06_vars.png)

First launch with an empty library:

![Empty library](docs/images/07_empty.png)

Delete confirmation dialog:

![Delete confirm](docs/images/08_confirm_delete.png)

## Build

Requirements: Windows x64, Lazarus with `lazbuild`, FPC 3.2.2, and the system `winsqlite3.dll`.

```text
lazbuild ZPromptStudio\ZPromptStudio.lpi --bm=Release
lazbuild ZPromptCLI\ZPromptCLI.lpi --bm=Release
```

Outputs: `build/bin/laz/ZPromptStudio.exe` (desktop app) and `build/bin/laz/ZPromptCLI.exe` (CLI + MCP server).

`pmmake.pms` is the equivalent PascalMake project description (`pmmake pmmake.pms --dry-run`).

## Three-step start

1. Launch `ZPromptStudio.exe` (the database is created on first run together with 4 built-in polish templates).
2. Record: click "Grab clipboard" or type a title, tags and body in the right-hand editor (`{{variable}}` placeholders are detected automatically).
3. Polish and save: pick a template and click "Polish" -> "Apply result" -> "Save"; then search, filter by tag, click "Copy" or "Fill variables".

Data directory order: `--data=<dir>` > `ZPROMPT_DATA_DIR` > `data\` next to the executable.

## CLI

```text
ZPromptCLI.exe list [--search=word] [--tag=tag] [--favorites] [--json]
ZPromptCLI.exe search --search=word [--json]
ZPromptCLI.exe add --title=TITLE --body=BODY [--tags=a,b] [--source=manual|paste|voice|mcp] [--json]
ZPromptCLI.exe polish --style=simplify|structured|role|translate --text=TEXT [--json]
ZPromptCLI.exe export --out=file.json
ZPromptCLI.exe import --in=file.json
ZPromptCLI.exe tags
ZPromptCLI.exe asr-health | asr --path=audio | route --text=TEXT
ZPromptCLI.exe --mcp-stdio        # standard MCP stdio server
ZPromptCLI.exe --selftest         # core logic self-test
ZPromptCLI.exe --data=<dir>       # select data directory (before or after the command)
```

See [docs/CLI.md](docs/CLI.md) for examples.

## MCP

`ZPromptCLI.exe --mcp-stdio --data=<dir>` serves line-delimited JSON-RPC 2.0 (MCP): `initialize`, `notifications/initialized`, `ping`, `tools/list`, `tools/call`.

Tools: `prompt_list`, `prompt_search`, `prompt_add`, `prompt_get`, `prompt_delete`, `prompt_polish`, `prompt_transcribe`, `prompt_route`. See [docs/MCP_API.md](docs/MCP_API.md). Console output is UTF-8.

## Reuse and dependencies

- Dictation and focus delivery: calls a local zASR-Studio HTTP service (`/api/health`, `/api/transcribe_path`, `/api/text/process`, `/api/route`, default `http://127.0.0.1:8781`, configurable).
- Polish: offline rule templates by default; when an OpenAI-compatible endpoint is configured, the 4 templates are produced by the LLM and fall back to rules on failure.
- Third-party: Lazarus LCL, FPC RTL/FCL (`fphttpclient`, `fpjson`, `jsonparser`, `IniFiles`, `sqlite3conn` bound to the system `winsqlite3.dll`). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Repository layout

- `src/` — core library: Core, Store, Polish, ASR, Settings, Capture, CLI
- `ZPromptStudio/` — desktop app, .lfm and .pas pairs: Main, SettingsForm, VarsForm, ConfirmForm, Theme; custom-drawn UI layer: GdiPlus (flat GDI+ bindings), Render (antialiased TZSurface), UiKit (buttons, cards, rail, dialog header, owner-drawn list)
- `ZPromptCLI/` — CLI and MCP entry point
- `scripts/` — demo data, screenshots, real-input GUI E2E, MCP E2E
- `docs/` — product, design, UI, architecture, reuse audit, verification, screenshots
- `pmmake.pms` — PascalMake project definition

## Documentation

- [docs/PRODUCT.md](docs/PRODUCT.md), [docs/REUSE_AUDIT.md](docs/REUSE_AUDIT.md), [docs/architecture.md](docs/architecture.md)
- [docs/DESIGN.md](docs/DESIGN.md), [docs/UI_DESIGN.md](docs/UI_DESIGN.md), [docs/verification.md](docs/verification.md)
- [docs/CLI.md](docs/CLI.md), [docs/MCP_API.md](docs/MCP_API.md), [PLATFORM_COMPATIBILITY.md](PLATFORM_COMPATIBILITY.md), [CHANGELOG.md](CHANGELOG.md)
- [llms.txt](llms.txt) — compact project brief for models

## Verification summary (v1.0.0, local run)

- `ZPromptCLI.exe --selftest`: 26/26 PASS
- `ZPromptStudio.exe --smoke`: 17/17 PASS
- Real keyboard/mouse GUI E2E (`scripts/gui_e2e.py`): 25/25 PASS
- MCP stdio E2E (`scripts/mcp_e2e.py`): 14/14 PASS
- 8 screenshots, all single-window client area captures (`PrintWindow`, never reads the screen DC)

## Known boundary

- Dictation is file based (choose an audio file -> zASR-Studio transcribe); no live microphone capture or floating dictation window yet. When zASR-Studio is not running the app shows "dictation service: not detected (text only)" and explains this in the dictation button path.
- Spawning and stopping child processes (zShell + LingoFuse) is not wired in; the app calls the already-running service over HTTP and never leaves orphan processes.
- The translate template with no LLM configured is a deterministic English wrapper instruction, not machine translation.
- ZToolBox / Z-UpdateCenter registration and release packaging are still open; see [docs/verification.md](docs/verification.md).

## License

MIT, see [LICENSE](LICENSE).
