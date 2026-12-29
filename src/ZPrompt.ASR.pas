unit ZPrompt.ASR;

{ Z-Prompt Studio 的听写/回填客户端：只调用现有 zASR-Studio 本地服务，不新建音频引擎。
  默认地址 http://127.0.0.1:8781，可在设置里修改。
  - GET  /api/health
  - POST /api/transcribe_path     {path, language, auto_route}
  - POST /api/transcribe_base64   {audio_base64, format, language, auto_route}
  - POST /api/route               {text} }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  SysUtils, Classes, ZPrompt.Core;

const
  ZASR_DEFAULT_URL = 'http://127.0.0.1:8781';

function NormalizeBaseUrl(const AUrl: string): string;
function ASRHealth(const ABaseUrl: string; ATimeoutMs: Integer; out AInfo: string): Boolean;
function ASRTranscribePath(const ABaseUrl, APath, ALanguage: string; ATimeoutMs: Integer;
  out AText, AErr: string): Boolean;
function ASRTranscribeBase64(const ABaseUrl, ABase64, AFormat, ALanguage: string;
  ATimeoutMs: Integer; out AText, AErr: string): Boolean;
function ASRRouteText(const ABaseUrl, AText: string; ATimeoutMs: Integer; out AInfo: string): Boolean;

implementation

uses
  base64, fpjson, jsonparser, ZPrompt.Polish;

function NormalizeBaseUrl(const AUrl: string): string;
var
  S: string;
begin
  S := Trim(AUrl);
  while (S <> '') and (S[Length(S)] = '/') do
    Delete(S, Length(S), 1);
  Result := S;
end;

function ASRHealth(const ABaseUrl: string; ATimeoutMs: Integer; out AInfo: string): Boolean;
var
  Base, Resp, Ver, Engine, Polish: string;
  Data: TJSONData;
begin
  Result := False;
  AInfo := '';
  Base := NormalizeBaseUrl(ABaseUrl);
  if Base = '' then
  begin
    AInfo := '未配置 zASR-Studio 地址';
    Exit;
  end;
  if not HttpGetText(Base + '/api/health', ATimeoutMs, Resp) then
  begin
    AInfo := '无法连接 zASR-Studio：' + Copy(Resp, 1, 160);
    Exit;
  end;
  Ver := '';
  Engine := '';
  Polish := '';
  try
    Data := GetJSON(Resp);
    try
      if Data.FindPath('ok') <> nil then
        Result := Data.FindPath('ok').AsBoolean
      else
        Result := True;
      if Data.FindPath('version') <> nil then
        Ver := Data.FindPath('version').AsString;
      if Data.FindPath('engine.name') <> nil then
        Engine := Data.FindPath('engine.name').AsString;
      if Data.FindPath('postprocess.name') <> nil then
        Polish := Data.FindPath('postprocess.name').AsString;
    finally
      Data.Free;
    end;
  except
    on E: Exception do
    begin
      AInfo := '健康检查响应无法解析：' + E.Message;
      Exit;
    end;
  end;
  AInfo := 'zASR-Studio 已连接';
  if Ver <> '' then
    AInfo := AInfo + ' v' + Ver;
  if Engine <> '' then
    AInfo := AInfo + ' · ' + Engine;
  if Polish <> '' then
    AInfo := AInfo + ' · ' + Polish;
end;

function ExtractJobText(const AResp: string; out AText, AErr: string): Boolean;
var
  Data: TJSONData;
  S: string;
begin
  Result := False;
  AText := '';
  AErr := '';
  try
    Data := GetJSON(AResp);
    try
      if Data.FindPath('ok') <> nil then
        if not Data.FindPath('ok').AsBoolean then
        begin
          S := '';
          if Data.FindPath('error') <> nil then
            S := Data.FindPath('error').AsString;
          AErr := '听写失败：' + S;
          Exit;
        end;
      if Data.FindPath('final') <> nil then
        AText := Trim(Data.FindPath('final').AsString)
      else if Data.FindPath('corrected') <> nil then
        AText := Trim(Data.FindPath('corrected').AsString)
      else if Data.FindPath('raw_text') <> nil then
        AText := Trim(Data.FindPath('raw_text').AsString);
      Result := AText <> '';
      if not Result then
        AErr := '听写服务返回空文本';
    finally
      Data.Free;
    end;
  except
    on E: Exception do
    begin
      AErr := '解析听写响应失败：' + E.Message;
      Result := False;
    end;
  end;
end;

function ASRTranscribePath(const ABaseUrl, APath, ALanguage: string; ATimeoutMs: Integer;
  out AText, AErr: string): Boolean;
var
  Base, Lang, Resp: string;
begin
  Result := False;
  AText := '';
  AErr := '';
  Base := NormalizeBaseUrl(ABaseUrl);
  if Base = '' then
  begin
    AErr := '未配置 zASR-Studio 地址';
    Exit;
  end;
  if not FileExists(APath) then
  begin
    AErr := '音频文件不存在';
    Exit;
  end;
  Lang := Trim(ALanguage);
  if Lang = '' then
    Lang := 'zh';
  if not HttpPostJson(Base + '/api/transcribe_path',
    '{"path":"' + JsonEscape(ExpandFileName(APath)) + '","language":"' + JsonEscape(Lang) +
    '","auto_route":false,"source":"z-prompt-studio"}', ATimeoutMs, Resp) then
  begin
    AErr := 'zASR-Studio 不可用：' + Copy(Resp, 1, 200);
    Exit;
  end;
  Result := ExtractJobText(Resp, AText, AErr);
end;

function ASRTranscribeBase64(const ABaseUrl, ABase64, AFormat, ALanguage: string;
  ATimeoutMs: Integer; out AText, AErr: string): Boolean;
var
  Base, Fmt, Lang, Resp: string;
begin
  Result := False;
  AText := '';
  AErr := '';
  Base := NormalizeBaseUrl(ABaseUrl);
  if Base = '' then
  begin
    AErr := '未配置 zASR-Studio 地址';
    Exit;
  end;
  if Trim(ABase64) = '' then
  begin
    AErr := '音频数据为空';
    Exit;
  end;
  Fmt := Trim(AFormat);
  if Fmt = '' then
    Fmt := 'wav';
  Lang := Trim(ALanguage);
  if Lang = '' then
    Lang := 'zh';
  if not HttpPostJson(Base + '/api/transcribe_base64',
    '{"audio_base64":"' + JsonEscape(ABase64) + '","format":"' + JsonEscape(Fmt) +
    '","language":"' + JsonEscape(Lang) + '","auto_route":false}', ATimeoutMs * 2, Resp) then
  begin
    AErr := 'zASR-Studio 不可用：' + Copy(Resp, 1, 200);
    Exit;
  end;
  Result := ExtractJobText(Resp, AText, AErr);
end;

function ASRRouteText(const ABaseUrl, AText: string; ATimeoutMs: Integer; out AInfo: string): Boolean;
var
  Base, Resp: string;
  Data: TJSONData;
begin
  Result := False;
  AInfo := '';
  Base := NormalizeBaseUrl(ABaseUrl);
  if Base = '' then
  begin
    AInfo := '未配置 zASR-Studio 地址';
    Exit;
  end;
  if not HttpPostJson(Base + '/api/route', '{"text":"' + JsonEscape(AText) + '"}', ATimeoutMs, Resp) then
  begin
    AInfo := '回填请求失败：' + Copy(Resp, 1, 200);
    Exit;
  end;
  try
    Data := GetJSON(Resp);
    try
      if Data.FindPath('ok') <> nil then
        Result := Data.FindPath('ok').AsBoolean
      else
        Result := True;
      if Result then
        AInfo := '已通过 zASR-Studio 回填到当前焦点窗口'
      else
        AInfo := '回填未成功：' + Copy(Resp, 1, 160);
    finally
      Data.Free;
    end;
  except
    on E: Exception do
    begin
      AInfo := '解析回填响应失败：' + E.Message;
      Result := False;
    end;
  end;
end;

end.