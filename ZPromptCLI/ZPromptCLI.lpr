program ZPromptCLI;

{ Z-Prompt Studio 命令行 / MCP stdio 入口（控制台程序）。
  控制台程序不经过 LCL 初始化，需要显式把系统代码页设为 UTF-8，
  否则中文argv、SQLite 文本和输出都会按系统 ANSI 代码页被转成问号。 }

{$mode objfpc}{$H+}
{$codepage utf8}

uses
  SysUtils, ZPrompt.CLI
  {$IFDEF MSWINDOWS}, Windows{$ENDIF};

begin
  {$IFDEF MSWINDOWS}
  SetConsoleOutputCP(CP_UTF8);
  SetConsoleCP(CP_UTF8);
  {$ENDIF}
  SetMultiByteConversionCodePage(CP_UTF8);
  DefaultSystemCodePage := CP_UTF8;
  ExitCode := RunCLI;
end.