unit ZPrompt.Polish;

{ Z-Prompt Studio 润色编排：
  - 规则润色：完全离线，4 种模板（精简 / 结构化 / 角色设定 / 转英文）确定性产出；
  - 可选 LLM：用户显式配置 OpenAI 兼容端点（LM Studio / Ollama / vLLM 等）后启用；
  - 可选 zASR-Studio：先经 /api/text/process 做中文纠错润色，再套模板；
  - 任何外部服务失败都回退到规则结果，原文始终保留。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  SysUtils, Classes, ZPrompt.Core;

const
  STYLE_SIMPLIFY = 'simplify';
  STYLE_STRUCTURED = 'structured';
  STYLE_ROLE = 'role';
  STYLE_TRANSLATE = 'translate';

function StyleDisplayName(const AStyle: string): string;
function StyleFromDisplayName(const AName: string): string;
function RulePolish(const AStyle, AText: string): string;
function HttpPostJson(const AUrl, AJsonBody: string; ATimeoutMs: Integer; out AResp: string): Boolean;
function HttpGetText(const AUrl: string; ATimeoutMs: Integer; out AResp: string): Boolean;
function CallLLM(const AEndpoint, AModel, AUserPrompt: string; ATimeoutMs: Integer;
  out AOut, AErr: string): Boolean;
function CallASRProcessText(const ABaseUrl, AText: string; ATimeoutMs: Integer;
  out AOut, AErr: string): Boolean;

implementation

uses
  fphttpclient, fpjson, jsonparser;

function StyleDisplayName(const AStyle: string): string;
begin
  if SameText(AStyle, STYLE_SIMPLIFY) then
    Result := '精简'
  else if SameText(AStyle, STYLE_STRUCTURED) then
    Result := '结构化'
  else if SameText(AStyle, STYLE_ROLE) then
    Result := '角色设定'
  else if SameText(AStyle, STYLE_TRANSLATE) then
    Result := '转英文'
  else
    Result := AStyle;
end;

function StyleFromDisplayName(const AName: string): string;
begin
  if (AName = '精简') or SameText(AName, STYLE_SIMPLIFY) then
    Result := STYLE_SIMPLIFY
  else if (AName = '结构化') or SameText(AName, STYLE_STRUCTURED) then
    Result := STYLE_STRUCTURED
  else if (AName = '角色设定') or SameText(AName, STYLE_ROLE) then
    Result := STYLE_ROLE
  else if (AName = '转英文') or SameText(AName, STYLE_TRANSLATE) then
    Result := STYLE_TRANSLATE
  else
    Result := STYLE_SIMPLIFY;
end;

function SplitSentences(const AText: string): TStringList;
var
  I: Integer;
  Cur: string;
  C: Char;
begin
  Result := TStringList.Create;
  Cur := '';
  for I := 1 to Length(AText) do
  begin
    C := AText[I];
    if (C = #10) or (C = #13) then
    begin
      if Trim(Cur) <> '' then
      begin
        Result.Add(Trim(Cur));
        Cur := '';
      end;
      Continue;
    end;
    if (C = '。') or (C = '！') or (C = '？') or (C = '!') or (C = '?') or (C = ';') or (C = '；') then
    begin
      Cur := Cur + C;
      if Trim(Cur) <> '' then
      begin
        Result.Add(Trim(Cur));
        Cur := '';
      end;
      Continue;
    end;
    if C = '.' then
    begin
      { 英文句点：只有后面是空格或结尾才断句，避免把 3.5 / file.txt 拆开 }
      if (I = Length(AText)) or (AText[I + 1] = ' ') then
      begin
        Cur := Cur + C;
        Result.Add(Trim(Cur));
        Cur := '';
        Continue;
      end;
    end;
    Cur := Cur + C;
  end;
  if Trim(Cur) <> '' then
    Result.Add(Trim(Cur));
end;

function ContainsAny(const S: string; const Keys: array of string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := Low(Keys) to High(Keys) do
    if Pos(Keys[I], S) > 0 then
      Exit(True);
end;

function CleanText(const AText: string): string;
const
  Politeness: array[0..10] of string = (
    '请你帮我', '请你', '请帮我', '帮我', '麻烦你', '麻烦', '能不能', '可不可以',
    '可以吗', '好吗', '谢谢'
  );
var
  I: Integer;
  S: string;
begin
  S := Trim(AText);
  for I := Low(Politeness) to High(Politeness) do
    S := StringReplace(S, Politeness[I], '', [rfReplaceAll]);
  S := StripFillerWords(S);
  { 去掉重复标点 }
  while Pos('。。', S) > 0 do
    S := StringReplace(S, '。。', '。', [rfReplaceAll]);
  while Pos('，，', S) > 0 do
    S := StringReplace(S, '，，', '，', [rfReplaceAll]);
  Result := Trim(S);
end;

function RuleSimplify(const AText: string): string;
var
  Sent: TStringList;
  I, J: Integer;
  S, OutS: string;
  Dup: Boolean;
begin
  Result := '';
  Sent := SplitSentences(CleanText(AText));
  try
    OutS := '';
    for I := 0 to Sent.Count - 1 do
    begin
      S := Trim(Sent[I]);
      if S = '' then
        Continue;
      Dup := False;
      for J := 0 to I - 1 do
        if Trim(Sent[J]) = S then
          Dup := True;
      if Dup then
        Continue;
      OutS := OutS + S;
    end;
    OutS := Trim(OutS);
    if (OutS <> '') and (OutS[Length(OutS)] <> '。') and (OutS[Length(OutS)] <> '！') and
      (OutS[Length(OutS)] <> '？') and (OutS[Length(OutS)] <> '.') then
      OutS := OutS + '。';
    Result := OutS;
  finally
    Sent.Free;
  end;
  if Result = '' then
    Result := Trim(AText);
end;

function RuleStructured(const AText: string): string;
const
  ReqKeys: array[0..8] of string = ('要求', '需要', '必须', '不要', '不能', '输出', '格式', '字数', '风格');
  BgKeys: array[0..6] of string = ('背景', '因为', '目前', '现在', '项目', '场景', '用于');
var
  Sent: TStringList;
  Goal, Bg, Req: string;
  I: Integer;
  S: string;
begin
  Goal := '';
  Bg := '';
  Req := '';
  Sent := SplitSentences(CleanText(AText));
  try
    for I := 0 to Sent.Count - 1 do
    begin
      S := Trim(Sent[I]);
      if S = '' then
        Continue;
      if Goal = '' then
      begin
        Goal := S;
        Continue;
      end;
      if ContainsAny(S, BgKeys) and (not ContainsAny(S, ReqKeys)) then
      begin
        if Bg <> '' then
          Bg := Bg + ' ';
        Bg := Bg + S;
      end
      else
      begin
        if Req <> '' then
          Req := Req + #10;
        Req := Req + '- ' + S;
      end;
    end;
  finally
    Sent.Free;
  end;
  if Goal = '' then
    Goal := Trim(AText);
  if Bg = '' then
    Bg := '（请补充任务背景；没有特别背景可留空）';
  if Req = '' then
    Req := '- 直接给出可执行结果；信息不足时先列出需要确认的最关键问题';
  Result :=
    '【目标】' + #10 + Goal + #10 +
    '【背景】' + #10 + Bg + #10 +
    '【要求】' + #10 + Req + #10 +
    '【输出格式】' + #10 + '分点列出，先给结论或成品，再给关键步骤与理由。';
end;

function GuessRole(const AText: string): string;
var
  P, Q: Integer;
  S: string;
begin
  { 显式“作为…/你是…”优先 }
  P := Pos('作为', AText);
  if P = 0 then
    P := Pos('你是', AText);
  if P > 0 then
  begin
    S := Copy(AText, P + 2, 30);
    Q := 1;
    while (Q <= Length(S)) and (S[Q] <> #10) and (S[Q] <> #13) and (S[Q] <> ',') and
      (S[Q] <> '.') and (S[Q] <> ':') and (Copy(S, Q, 3) <> '，') and (Copy(S, Q, 3) <> '。') and
      (Copy(S, Q, 3) <> '：') do
      Inc(Q);
    S := Trim(Copy(S, 1, Q - 1));
    if Copy(S, 1, 6) = '一名' then
      Delete(S, 1, 6)
    else if Copy(S, 1, 6) = '一个' then
      Delete(S, 1, 6)
    else if Copy(S, 1, 3) = '位' then
      Delete(S, 1, 3);
    if (Length(S) >= 2) and (Length(S) <= 20) then
      Exit('一名' + S);
  end;
  if ContainsAny(AText, ['代码', '编程', '程序', '函数', '脚本', '接口', 'API']) then
    Exit('资深软件工程师');
  if ContainsAny(AText, ['翻译', '英文', 'English']) then
    Exit('专业中英翻译');
  if ContainsAny(AText, ['写作', '文章', '文案', '小说', '故事', '标题']) then
    Exit('资深内容编辑');
  if ContainsAny(AText, ['分析', '数据', '报告', '统计', '图表']) then
    Exit('数据分析专家');
  if ContainsAny(AText, ['设计', '界面', '海报', 'Logo', 'logo', '原型']) then
    Exit('资深产品设计师');
  if ContainsAny(AText, ['解释', '学习', '教学', '讲解', '入门']) then
    Exit('耐心的一线教师');
  Result := '该领域的资深专家';
end;

function RuleRole(const AText: string): string;
var
  Role, Core: string;
begin
  Role := GuessRole(AText);
  Core := RuleSimplify(AText);
  Result :=
    '你是一名' + Role + '。' + #10 +
    '请以专业、严谨、可直接执行的方式完成下面的任务：' + #10 +
    Core + #10 +
    '要求：先给出结论或成品，再补充关键理由；信息不足时先提出最关键的澄清问题。';
end;

function RuleTranslateFallback(const AText: string): string;
var
  S: string;
begin
  S := Trim(AText);
  Result :=
    'You are a helpful assistant. Respond in English.' + #10 +
    'Translate the following request into natural, concise English, then carry it out. ' +
    'Keep every requirement and constraint.' + #10 +
    'Original request:' + #10 + S;
end;

function RulePolish(const AStyle, AText: string): string;
var
  S: string;
begin
  S := Trim(AText);
  if S = '' then
    Exit('');
  if SameText(AStyle, STYLE_STRUCTURED) then
    Result := RuleStructured(S)
  else if SameText(AStyle, STYLE_ROLE) then
    Result := RuleRole(S)
  else if SameText(AStyle, STYLE_TRANSLATE) then
    Result := RuleTranslateFallback(S)
  else
    Result := RuleSimplify(S);
end;

function HttpPostJson(const AUrl, AJsonBody: string; ATimeoutMs: Integer; out AResp: string): Boolean;
var
  Client: TFPHTTPClient;
  ReqStream: TStringStream;
  Raw: RawByteString;
begin
  Result := False;
  AResp := '';
  Client := TFPHTTPClient.Create(nil);
  ReqStream := TStringStream.Create(AJsonBody);
  try
    try
      Client.ConnectTimeout := ATimeoutMs;
      Client.IOTimeout := ATimeoutMs;
      Client.AllowRedirect := True;
      Client.AddHeader('Content-Type', 'application/json; charset=utf-8');
      Client.RequestBody := ReqStream;
      Raw := Client.Post(AUrl);
      AResp := string(Raw);
      Result := (Client.ResponseStatusCode >= 200) and (Client.ResponseStatusCode < 300);
    except
      on E: Exception do
      begin
        AResp := E.Message;
        Result := False;
      end;
    end;
  finally
    ReqStream.Free;
    Client.Free;
  end;
end;

function HttpGetText(const AUrl: string; ATimeoutMs: Integer; out AResp: string): Boolean;
var
  Client: TFPHTTPClient;
  Raw: RawByteString;
begin
  Result := False;
  AResp := '';
  Client := TFPHTTPClient.Create(nil);
  try
    try
      Client.ConnectTimeout := ATimeoutMs;
      Client.IOTimeout := ATimeoutMs;
      Client.AllowRedirect := True;
      Raw := Client.Get(AUrl);
      AResp := string(Raw);
      Result := (Client.ResponseStatusCode >= 200) and (Client.ResponseStatusCode < 300);
    except
      on E: Exception do
      begin
        AResp := E.Message;
        Result := False;
      end;
    end;
  finally
    Client.Free;
  end;
end;

function CallLLM(const AEndpoint, AModel, AUserPrompt: string; ATimeoutMs: Integer;
  out AOut, AErr: string): Boolean;
var
  Base, Url, ReqJson, Resp, SysPrompt: string;
  Data: TJSONData;
begin
  Result := False;
  AOut := '';
  AErr := '';
  Base := Trim(AEndpoint);
  if Base = '' then
  begin
    AErr := '未配置 LLM 服务地址';
    Exit;
  end;
  while (Base <> '') and (Base[Length(Base)] = '/') do
    Delete(Base, Length(Base), 1);
  if Pos('/chat/completions', Base) = 0 then
    Url := Base + '/chat/completions'
  else
    Url := Base;
  SysPrompt := '你是提示词润色专家。请在不改变用户原意、不编造事实的前提下改写提示词，' +
    '使其清晰、结构化、可直接执行。只输出改写后的提示词正文，不要解释你的修改。';
  ReqJson := '{"model":"' + JsonEscape(AModel) + '","temperature":0.2,"messages":[' +
    '{"role":"system","content":"' + JsonEscape(SysPrompt) + '"},' +
    '{"role":"user","content":"' + JsonEscape(AUserPrompt) + '"}]}';
  if not HttpPostJson(Url, ReqJson, ATimeoutMs, Resp) then
  begin
    AErr := 'LLM 请求失败：' + Copy(Resp, 1, 200);
    Exit;
  end;
  try
    Data := GetJSON(Resp);
    try
      if Data.FindPath('choices[0].message.content') = nil then
      begin
        AErr := 'LLM 响应缺少 choices[0].message.content';
        Exit;
      end;
      AOut := Trim(Data.FindPath('choices[0].message.content').AsString);
      Result := AOut <> '';
      if not Result then
        AErr := 'LLM 返回空内容';
    finally
      Data.Free;
    end;
  except
    on E: Exception do
    begin
      AErr := '解析 LLM 响应失败：' + E.Message;
      Result := False;
    end;
  end;
end;

function CallASRProcessText(const ABaseUrl, AText: string; ATimeoutMs: Integer;
  out AOut, AErr: string): Boolean;
var
  Base, Url, Resp: string;
  Data: TJSONData;
begin
  Result := False;
  AOut := '';
  AErr := '';
  Base := Trim(ABaseUrl);
  if Base = '' then
  begin
    AErr := '未配置听写/润色服务地址';
    Exit;
  end;
  while (Base <> '') and (Base[Length(Base)] = '/') do
    Delete(Base, Length(Base), 1);
  Url := Base + '/api/text/process';
  if not HttpPostJson(Url, '{"text":"' + JsonEscape(AText) + '","enable_context":true,"enable_polish":true,"enable_llm_polish":false}',
    ATimeoutMs, Resp) then
  begin
    AErr := 'zASR-Studio 请求失败：' + Copy(Resp, 1, 200);
    Exit;
  end;
  try
    Data := GetJSON(Resp);
    try
      if Data.FindPath('ok') <> nil then
        if not Data.FindPath('ok').AsBoolean then
        begin
          AErr := 'zASR-Studio 返回 ok=false';
          Exit;
        end;
      if Data.FindPath('final') <> nil then
        AOut := Trim(Data.FindPath('final').AsString)
      else if Data.FindPath('corrected') <> nil then
        AOut := Trim(Data.FindPath('corrected').AsString);
      Result := AOut <> '';
      if not Result then
        AErr := 'zASR-Studio 返回空文本';
    finally
      Data.Free;
    end;
  except
    on E: Exception do
    begin
      AErr := '解析 zASR-Studio 响应失败：' + E.Message;
      Result := False;
    end;
  end;
end;

end.