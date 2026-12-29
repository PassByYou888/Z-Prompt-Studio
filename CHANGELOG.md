# Changelog

## v1.0.0

First public release: record -> polish -> store -> reuse on the local machine.

### Added

- Core library (`src/`): SQLite prompt store (CRUD, search, tag filter, favorites, usage counter, schema migration on open), 4 offline polish templates (simplify, structured, role, translate) with optional OpenAI-compatible LLM, variable placeholder extraction, zASR-Studio HTTP client with health probe, INI settings, single-window client capture.
- Desktop app (`ZPromptStudio/`): main window 1220x780 with prompt list, tag filter, search, editor and polish compare panel; settings dialog with template management; variable fill dialog; Chinese confirm dialog; light and dark themes; tray icon and global hotkey Ctrl+Alt+P; clipboard capture; JSON export/import.
- CLI (`ZPromptCLI/`): list, search, add, polish, export, import, tags, asr-health, asr, route, selftest, version.
- MCP stdio server: `initialize`, `notifications/initialized`, `ping`, `tools/list`, `tools/call` with 8 tools.
- Scripts: demo data generator, single-window screenshot capture, real keyboard/mouse GUI end-to-end check, MCP stdio end-to-end check.
- Documentation: README, README_en, docs (product, reuse audit, architecture, design, UI design, CLI, MCP API, verification), llms.txt, pmmake.pms, compatibility notes.

### Known boundary

- Voice dictation is file based (choose an audio file -> zASR-Studio transcribe); no live microphone capture or floating dictation window yet.
- The desktop app calls an already-running zASR-Studio over HTTP; it does not spawn or manage child processes yet (zShell + LingoFuse pending, see docs/architecture.md).
- The translate template uses an English wrapper instruction when no LLM endpoint is configured.
- ZToolBox / Z-UpdateCenter registration and release packaging are scheduled after 1.0.0.