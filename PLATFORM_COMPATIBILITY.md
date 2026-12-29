# Platform and Compatibility

## Verified platform

- Windows x64, Lazarus (LCL) + FPC 3.2.2, Release build. All results in docs/verification.md were produced on this platform (CPU environment).
- SQLite is resolved at run time from the Windows system library `winsqlite3.dll`. Other Windows builds keep this DLL in `System32`; no SQLite binary is bundled.
- Fonts: the interface uses the system default UI font; Chinese text requires a CJK-capable system font (present on Chinese Windows).

## Not verified

- Windows 32-bit, Windows ARM64: not built, not tested.
- Linux x64, macOS, FreeBSD: not built, not tested. The core units are mostly portable FPC, but the desktop shell and capture path call Windows APIs (tray icon, global hotkey `RegisterHotKey`, `PrintWindow`, `Clipboard` text formats), and the store expects `winsqlite3.dll` on Windows unless the SQLite library name is adjusted. Porting means replacing those calls and pointing the store to a system `sqlite3` library.
- Delphi: not adapted. The code depends on FPC FCL units (`fphttpclient`, `fpjson`, `jsonparser`, `sqlite3conn`, `IniFiles`), so it does not compile under Delphi as is.

## Runtime requirements

- A writable data directory: `--data=<dir>` > environment variable `ZPROMPT_DATA_DIR` > `data\` next to the executable.
- Optional local companion: zASR-Studio HTTP service at `http://127.0.0.1:8781` (configurable in Settings) for voice dictation and focus delivery. Without it, the app stays fully usable for text input, clipboard capture, storage and polish, and shows the dictation service as not detected.
- Optional OpenAI-compatible endpoint for LLM polish. Without it, polish uses the built-in offline rule templates.

## Display and theme notes

- The main window opens at 1220x780 client pixels; dialogs are fixed to their designed sizes in pixels. Mixed-DPI scaling relies on the LCL default behavior and has not been separately tuned.
- Light and dark themes are painted by the app for panels, labels, edits, memos, lists and the status panel. Standard `TButton` controls keep the native system theme in both themes (LCL TButton has no flat/custom-color property), which is a known cosmetic boundary.
- The status bar is a custom panel (`PanelStatus` + `LblStatus`) instead of the native `TStatusBar`, because the native Windows status bar does not follow the dark theme font color.