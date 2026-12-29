unit ZPrompt.Settings;

{ Z-Prompt Studio 本地设置（data\settings.ini，不存任何账号/Token）。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  SysUtils, IniFiles, ZPrompt.Core, ZPrompt.ASR;

type
  TPromptSettings = class
  private
    FFile: string;
  public
    Theme: string;
    ASRUrl: string;
    LLMUrl: string;
    LLMModel: string;
    EnableRoute: Boolean;
    ASRTimeoutMs: Integer;
    constructor Create;
    procedure Load;
    procedure Save;
    property FileName: string read FFile;
  end;

implementation

constructor TPromptSettings.Create;
begin
  inherited Create;
  FFile := DataFilePath('settings.ini');
  Theme := 'light';
  ASRUrl := ZASR_DEFAULT_URL;
  LLMUrl := '';
  LLMModel := '';
  EnableRoute := False;
  ASRTimeoutMs := 60000;
end;

procedure TPromptSettings.Load;
var
  Ini: TIniFile;
begin
  if not FileExists(FFile) then
    Exit;
  Ini := TIniFile.Create(FFile);
  try
    Theme := Ini.ReadString('ui', 'theme', Theme);
    ASRUrl := Ini.ReadString('service', 'asr_url', ASRUrl);
    LLMUrl := Ini.ReadString('service', 'llm_url', LLMUrl);
    LLMModel := Ini.ReadString('service', 'llm_model', LLMModel);
    EnableRoute := Ini.ReadBool('service', 'enable_route', EnableRoute);
    ASRTimeoutMs := Ini.ReadInteger('service', 'asr_timeout_ms', ASRTimeoutMs);
    if ASRTimeoutMs < 3000 then
      ASRTimeoutMs := 3000;
  finally
    Ini.Free;
  end;
  if (Theme <> 'light') and (Theme <> 'dark') then
    Theme := 'light';
end;

procedure TPromptSettings.Save;
var
  Ini: TIniFile;
begin
  ForceDirectories(ExtractFileDir(FFile));
  Ini := TIniFile.Create(FFile);
  try
    Ini.WriteString('ui', 'theme', Theme);
    Ini.WriteString('service', 'asr_url', ASRUrl);
    Ini.WriteString('service', 'llm_url', LLMUrl);
    Ini.WriteString('service', 'llm_model', LLMModel);
    Ini.WriteBool('service', 'enable_route', EnableRoute);
    Ini.WriteInteger('service', 'asr_timeout_ms', ASRTimeoutMs);
  finally
    Ini.Free;
  end;
end;

end.