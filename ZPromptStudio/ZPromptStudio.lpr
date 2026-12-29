program ZPromptStudio;

{ Z-Prompt Studio 桌面主程序入口。界面全部定义在 ZPromptStudio.Main.lfm。
  支持截图/冒烟参数：--shot=<png> [--shot-dialog=settings|vars] [--demo=polish|polished-applied|settings|vars]
  --smoke=<txt> --theme=light|dark --data=<目录> }

{$mode objfpc}{$H+}
{$codepage utf8}

{$R *.res}

uses
  SysUtils, Classes, Interfaces, Forms, ZPromptStudio.Main;

begin
  { 预热 FPC RTL 的字符串比较路径：在 LCL GUI 进程中首次调用 AnsiCompareText 会触发
    一次性的 EOSError(OS Code 6 句柄无效)，之后所有比较恢复正常。这里提前预热并吞掉该
    一次性异常，避免它出现在界面线程中导致列表/标签加载中断。 }
  try
    AnsiCompareText('a', 'b');
  except
  end;
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Title := 'Z-Prompt Studio';
  Application.Initialize;
  try
    Application.CreateForm(TZPromptStudioForm, MainForm);
  except
    on E: Exception do
    begin
      with TStringList.Create do
      begin
        Add(E.ClassName + ': ' + E.Message);
        SaveToFile(ExtractFilePath(ParamStr(0)) + 'startup_error.log');
        Free;
      end;
      Halt(3);
    end;
  end;
  Application.Run;
end.