# Third-Party Notices

Z-Prompt Studio is MIT licensed (see LICENSE). It builds against and links with the following third-party components at compile time or calls system-provided libraries at run time.

- Lazarus / LCL — Lazarus Component Library, part of the Lazarus IDE project (GPL with the Lazarus LCL linking exception; modified LGPL for LCL units). Used for the desktop user interface.
- Free Pascal (FPC) RTL / FCL — rtl, fcl-json, fcl-web (fphttpclient), fcl-base, hashing, IniFiles, SQLdb (sqlite3conn). Used for runtime, JSON, HTTP client, INI parsing and SQLite access. FPC is distributed under the modified LGPL and the GPL linking exception.
- SQLite 3 — through the `winsqlite3.dll` that ships with Windows. SQLite is public domain. No SQLite binary is bundled in this repository.
- zASR-Studio — an optional local companion HTTP service (not bundled, not required for text-only use). Protocol endpoints used: `/api/health`, `/api/transcribe_path`, `/api/text/process`, `/api/route`.
- OpenAI-compatible LLM endpoint — optional, user configured (URL and model name only; no keys are stored by this tool). Not bundled.

No code from third-party prompt tools, chat clients or commercial products is copied into this repository. The prompt polish templates and the SQLite schema are original to this project.