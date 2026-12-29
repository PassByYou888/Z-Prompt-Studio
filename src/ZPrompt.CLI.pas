unit ZPrompt.CLI;

{ Z-Prompt Studio 命令行与标准 MCP（stdio）入口。
  供 ZPromptCLI.exe 使用：
  - prompt list / search / add / polish / export / import / tags
  - prompt asr-health / asr / route（转调 zASR-Studio）
  - --mcp-stdio：标准 MCP JSON-RPC 2.0（initialize / tools/list / tools/call / ping）
  - --selftest：核心逻辑自动自测
  - --version / --help }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

function RunCLI: Integer;

implementation

uses
  SysUtils, Classes, ZPrompt.Core, ZPrompt.Store, ZPrompt.Polish, ZPrompt.ASR,
  ZPrompt.Settings, fpjson, jsonparser
  {$IFDEF MSWINDOWS}, Windows, ShellApi{$ENDIF};

var
  GCliArgs: TStringList = nil;

{ 控制台程序的 FPC ParamStr 在 Windows 上返回系统 ANSI 代码页字节；
  这里直接用 GetCommandLineW + CommandLineToArgvW 取 UTF-8 参数，避免中文乱码。 }
procedure EnsureCliArgs;
{$IFDEF MSWINDOWS}
var
  Argv: PPWideChar;
  Count, I: Integer;
{$ENDIF}
begin
  if GCliArgs <> nil then
    Exit;
  GCliArgs := TStringList.Create;
  {$IFDEF MSWINDOWS}
  Argv := CommandLineToArgvW(GetCommandLineW, @Count);
  if Argv <> nil then
  begin
    for I := 0 to Count - 1 do
      GCliArgs.Add(string(UTF8Encode(WideString(Argv[I]))));
    LocalFree(HLOCAL(Argv));
  end;
  {$ENDIF}
end;

var
  GSearch: string = '';
  GTag: string = '';
  GFavorites: Boolean = False;
  GJson: Boolean = False;
  GTitle: string = '';
  GBody: string = '';
  GTags: string = '';
  GSource: string = 'manual';
  GStyle: string = STYLE_SIMPLIFY;
  GText: string = '';
  GOut: string = '';
  GIn: string = '';
  GPath: string = '';
  GLang: string = 'zh';
  GBase64: string = '';
  GFormat: string = 'wav';

procedure Print(const S: string);
begin
  WriteLn(S);
end;

function NewStore: TPromptStore;
begin
  Result := TPromptStore.Create(DataFilePath('prompts.db'));
  Result.Open;
end;

function JsonItem(P: TPromptItem): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('id', P.Id);
  Result.Add('title', P.Title);
  Result.Add('body', P.Body);
  Result.Add('tags', P.Tags);
  Result.Add('source', P.Source);
  Result.Add('created_at', P.CreatedAt);
  Result.Add('updated_at', P.UpdatedAt);
  Result.Add('use_count', P.UseCount);
  Result.Add('favorite', P.Favorite);
end;

function ItemsToJson(const Items: TPromptArray): string;
var
  Arr: TJSONArray;
  I: Integer;
begin
  Arr := TJSONArray.Create;
  try
    for I := 0 to High(Items) do
      Arr.Add(JsonItem(Items[I]));
    Result := Arr.AsJSON;
  finally
    Arr.Free;
  end;
end;

function RunList(AStore: TPromptStore): Integer;
var
  Items: TPromptArray;
  I: Integer;
begin
  AStore.ListPrompts(GSearch, GTag, GFavorites, Items);
  if GJson then
    Print(ItemsToJson(Items))
  else
  begin
    Print(Format('共 %d 条提示词', [Length(Items)]));
    for I := 0 to High(Items) do
      Print(Format('#%d [%s] %s  标签:%s  使用:%d%s',
        [Items[I].Id, Items[I].Source, Items[I].Title, Items[I].Tags,
         Items[I].UseCount, BoolToStr(Items[I].Favorite, ' ★', '')]));
  end;
  Result := 0;
end;

function RunAdd(AStore: TPromptStore): Integer;
var
  Id: Integer;
  P: TPromptItem;
begin
  if Trim(GBody) = '' then
  begin
    Print('错误：--body 不能为空');
    Exit(2);
  end;
  if Trim(GTitle) = '' then
  begin
    GTitle := Trim(GBody);
    if Length(GTitle) > 24 then
      GTitle := Utf8Truncate(GTitle, 24);
  end;
  Id := AStore.AddPrompt(GTitle, GBody, GTags, GSource);
  if GJson then
  begin
    AStore.GetPrompt(Id, P);
    Print(JsonItem(P).AsJSON);
    JsonItem(P).Free;
  end
  else
    Print(Format('已保存 #%d %s', [Id, GTitle]));
  Result := 0;
end;

function RunPolish: Integer;
var
  OutS: string;
begin
  if Trim(GText) = '' then
  begin
    Print('错误：--text 不能为空');
    Exit(2);
  end;
  OutS := RulePolish(GStyle, GText);
  if GJson then
    Print('{"style":"' + JsonEscape(GStyle) + '","result":"' + JsonEscape(OutS) + '"}')
  else
    Print(OutS);
  Result := 0;
end;

function RunSelftest: Integer;
var
  Store: TPromptStore;
  Id1, Id2, Id3, Count: Integer;
  P: TPromptItem;
  Items: TPromptArray;
  Tags: TStringList;
  Tpls: TPromptTemplateArray;
  Vars: TStringList;
  OutS: string;
  Fails: Integer;
  ExportFile: string;
  Added, Skipped: Integer;
  TmpDb: string;
  Store2: TPromptStore;
  TestDir: string;

  procedure Check(const Name: string; OK: Boolean);
  begin
    if OK then
      Print('PASS ' + Name)
    else
    begin
      Print('FAIL ' + Name);
      Inc(Fails);
    end;
  end;

begin
  Fails := 0;
  TestDir := IncludeTrailingPathDelimiter(AppDataDir) + 'selftest';
  ForceDirectories(TestDir);
  ExportFile := IncludeTrailingPathDelimiter(TestDir) + 'export.json';
  TmpDb := IncludeTrailingPathDelimiter(TestDir) + 'roundtrip.db';
  SysUtils.DeleteFile(ExportFile);
  SysUtils.DeleteFile(TmpDb);

  Print('=== Z-Prompt Studio CLI selftest ===');
  Print('version=' + ZPROMPT_VERSION);

  Store := TPromptStore.Create(IncludeTrailingPathDelimiter(TestDir) + 'selftest.db');
  try
    if FileExists(Store.FileName) then
      SysUtils.DeleteFile(Store.FileName);
    Store.Open;
    Check('store_open', Store.IsOpen);
    Check('empty_count', Store.CountPrompts = 0);

    Id1 := Store.AddPrompt('写周报', '请帮我写一份本周工作周报，要求：分三点，语气正式。', '工作,周报', 'manual');
    Id2 := Store.AddPrompt('代码审查', '你是一名资深软件工程师，请审查下面的 Go 代码并指出风险。', '代码,审查', 'paste');
    Id3 := Store.AddPrompt('翻译英文', '把这段产品介绍翻译成英文，保持专业。', '翻译', 'voice');
    Check('add_prompts', (Id1 > 0) and (Id2 > 0) and (Id3 > 0) and (Store.CountPrompts = 3));

    Store.GetPrompt(Id1, P);
    Check('get_prompt', (P.Id = Id1) and (P.Title = '写周报') and (P.Tags = '工作,周报'));
    if P.Tags <> '工作,周报' then
      Print('  dbg get_prompt tags=[' + P.Tags + '] title=[' + P.Title + ']');
    P.Title := '写周报（正式版）';
    P.Favorite := True;
    Store.UpdatePrompt(P);
    Store.GetPrompt(Id1, P);
    Check('update_prompt', (P.Title = '写周报（正式版）') and P.Favorite);

    Store.IncrementUse(Id1);
    Store.IncrementUse(Id1);
    Store.GetPrompt(Id1, P);
    Check('increment_use', P.UseCount = 2);

    Store.ListPrompts('周报', '', False, Items);
    Check('search_hit', (Length(Items) >= 1) and (Items[0].Id = Id1));
    Store.ListPrompts('', '代码', False, Items);
    Check('tag_filter', (Length(Items) = 1) and (Items[0].Id = Id2));
    Store.ListPrompts('', '', True, Items);
    Check('favorites_only', (Length(Items) = 1) and (Items[0].Id = Id1));

    Tags := Store.ListTags;
    try
      Check('list_tags', (Tags.Count = 5) and (Tags.IndexOf('代码') >= 0) and (Tags.IndexOf('周报') >= 0));
      if Tags.Count <> 5 then
        Print('  dbg tags count=' + IntToStr(Tags.Count) + ' [' + Tags.CommaText + ']');
    finally
      Tags.Free;
    end;

    { 变量占位符 }
    Vars := ExtractVariables('请把 {{原文}} 改写为 {{目标语言}}，面向 {{受众}} 读者。');
    try
      Check('extract_variables', (Vars.Count = 3) and (Vars[0] = '原文') and (Vars[1] = '目标语言') and (Vars[2] = '受众'));
      if Vars.Count <> 3 then
        Print('  dbg vars count=' + IntToStr(Vars.Count) + ' [' + Vars.CommaText + ']');
      OutS := ApplyVariables('请把 {{原文}} 改写为 {{目标语言}}', Vars, Vars);
      Check('apply_variables', Pos('{{', OutS) = 0);
      if Pos('{{', OutS) > 0 then
        Print('  dbg apply=[' + OutS + ']');
    finally
      Vars.Free;
    end;

    { 四种润色模板真实产出 }
    OutS := RulePolish(STYLE_SIMPLIFY, '嗯，那个，请你帮我写一份周报，就是要求分三点，要求分三点，语气正式。');
    Check('polish_simplify', (OutS <> '') and (Pos('嗯', OutS) = 0) and (Pos('请你帮我', OutS) = 0) and (Pos('周报', OutS) > 0));
    if (OutS = '') or (Pos('嗯', OutS) > 0) or (Pos('请你帮我', OutS) > 0) or (Pos('周报', OutS) = 0) then
      Print('  dbg simplify=[' + OutS + ']');
    OutS := RulePolish(STYLE_STRUCTURED, '帮我整理一次项目复盘。背景是目前接口超时较多。要求：列出三个最可能原因，输出格式为分点列表。');
    Check('polish_structured', (Pos('【目标】', OutS) > 0) and (Pos('【背景】', OutS) > 0) and (Pos('【要求】', OutS) > 0) and (Pos('【输出格式】', OutS) > 0));
    OutS := RulePolish(STYLE_ROLE, '作为一名翻译，把这篇文章翻译成英文。');
    Check('polish_role', (Pos('你是一名', OutS) > 0) and (Pos('翻译', OutS) > 0));
    OutS := RulePolish(STYLE_TRANSLATE, '总结本周会议要点并生成行动项。');
    Check('polish_translate', (Pos('Respond in English', OutS) > 0) and (Pos('总结本周会议要点', OutS) > 0));
    OutS := RulePolish(STYLE_SIMPLIFY, '');
    Check('polish_empty', OutS = '');

    { 模板表 }
    Store.ListTemplates(Tpls);
    Check('templates_seeded', Length(Tpls) = 4);
    Store.AddTemplate('我的模板', '请以表格形式输出 {{主题}}');
    Store.ListTemplates(Tpls);
    Check('template_add', Length(Tpls) = 5);
    Store.SaveTemplate(Tpls[4].Id, '我的模板2', '新内容');
    Store.ListTemplates(Tpls);
    Check('template_rename', (Length(Tpls) >= 5) and (Tpls[4].Name = '我的模板2') and (Tpls[4].Body = '新内容'));
    if (Length(Tpls) < 5) or (Tpls[4].Name <> '我的模板2') then
      Print('  dbg tpl count=' + IntToStr(Length(Tpls)));

    { 导出/导入回环 }
    Count := Store.ExportJson(ExportFile);
    Check('export_json', (Count = 3) and FileExists(ExportFile));
    Store2 := TPromptStore.Create(TmpDb);
    try
      Store2.Open;
      Check('import_json', Store2.ImportJson(ExportFile, Added, Skipped) and (Added = 3) and (Skipped = 0));
      Check('roundtrip_count', Store2.CountPrompts = 3);
      Store2.ImportJson(ExportFile, Added, Skipped);
      Check('import_dedupe', (Added = 0) and (Skipped = 3));
    finally
      Store2.Free;
    end;

    { 清空 }
    Store.ClearPrompts;
    Check('clear_prompts', Store.CountPrompts = 0);

    { 删除提示词 }
    Id1 := Store.AddPrompt('待删除', '内容', '', 'manual');
    Store.DeletePrompt(Id1);
    Check('delete_prompt', Store.CountPrompts = 0);
  finally
    Store.Free;
  end;

  Print('fails=' + IntToStr(Fails));
  if Fails = 0 then
  begin
    Print('Z_PROMPT_STUDIO_SELFTEST_OK');
    Result := 0;
  end
  else
  begin
    Print('Z_PROMPT_STUDIO_SELFTEST_FAIL');
    Result := 1;
  end;
end;

function RunAsrCli: Integer;
var
  Text, Err, Info: string;
  Settings: TPromptSettings;
begin
  Settings := TPromptSettings.Create;
  try
    Settings.Load;
    if GPath <> '' then
    begin
      if ASRTranscribePath(Settings.ASRUrl, GPath, GLang, Settings.ASRTimeoutMs, Text, Err) then
      begin
        if GJson then
          Print('{"ok":true,"text":"' + JsonEscape(Text) + '"}')
        else
          Print(Text);
        Result := 0;
      end
      else
      begin
        if GJson then
          Print('{"ok":false,"error":"' + JsonEscape(Err) + '"}')
        else
          Print('错误：' + Err);
        Result := 1;
      end;
    end
    else if GBase64 <> '' then
    begin
      if ASRTranscribeBase64(Settings.ASRUrl, GBase64, GFormat, GLang, Settings.ASRTimeoutMs, Text, Err) then
      begin
        if GJson then
          Print('{"ok":true,"text":"' + JsonEscape(Text) + '"}')
        else
          Print(Text);
        Result := 0;
      end
      else
      begin
        if GJson then
          Print('{"ok":false,"error":"' + JsonEscape(Err) + '"}')
        else
          Print('错误：' + Err);
        Result := 1;
      end;
    end
    else if GText <> '' then
    begin
      if ASRRouteText(Settings.ASRUrl, GText, Settings.ASRTimeoutMs, Info) then
      begin
        Print(Info);
        Result := 0;
      end
      else
      begin
        Print('错误：' + Info);
        Result := 1;
      end;
    end
    else
    begin
      if ASRHealth(Settings.ASRUrl, 3000, Info) then
      begin
        Print(Info);
        Result := 0;
      end
      else
      begin
        Print('未连接：' + Info);
        Result := 1;
      end;
    end;
  finally
    Settings.Free;
  end;
end;

{ ---------------- MCP stdio ---------------- }

function MakeTool(Name, Desc, SchemaJson: string): TJSONObject;
var
  Schema: TJSONData;
begin
  Result := TJSONObject.Create;
  Result.Add('name', Name);
  Result.Add('description', Desc);
  Schema := GetJSON(SchemaJson);
  Result.Add('inputSchema', Schema);
end;

procedure AddToolDefs(Arr: TJSONArray);
begin
  Arr.Add(MakeTool('prompt_list', '列出本地提示词库中的提示词，可按关键词、标签、收藏筛选。',
    '{"type":"object","properties":{"search":{"type":"string"},"tag":{"type":"string"},"favorites_only":{"type":"boolean"}}}'));
  Arr.Add(MakeTool('prompt_search', '按关键词搜索本地提示词库。',
    '{"type":"object","properties":{"query":{"type":"string"}},"required":["query"]}'));
  Arr.Add(MakeTool('prompt_add', '向本地提示词库保存一条提示词。',
    '{"type":"object","properties":{"title":{"type":"string"},"body":{"type":"string"},"tags":{"type":"string"},"source":{"type":"string"}},"required":["body"]}'));
  Arr.Add(MakeTool('prompt_get', '按 id 读取一条提示词。',
    '{"type":"object","properties":{"id":{"type":"integer"}},"required":["id"]}'));
  Arr.Add(MakeTool('prompt_delete', '按 id 删除一条提示词。',
    '{"type":"object","properties":{"id":{"type":"integer"}},"required":["id"]}'));
  Arr.Add(MakeTool('prompt_polish', '用指定模板润色一段提示词（simplify/structured/role/translate）。',
    '{"type":"object","properties":{"text":{"type":"string"},"style":{"type":"string"}},"required":["text"]}'));
  Arr.Add(MakeTool('prompt_transcribe', '转调 zASR-Studio 把音频文件或 base64 音频转写为文本。',
    '{"type":"object","properties":{"path":{"type":"string"},"audio_base64":{"type":"string"},"format":{"type":"string"},"language":{"type":"string"}}}'));
  Arr.Add(MakeTool('prompt_route', '转调 zASR-Studio 把文本回填到当前焦点窗口。',
    '{"type":"object","properties":{"text":{"type":"string"}},"required":["text"]}'));
end;

function MCPTextResult(const AText: string; AIsError: Boolean): string;
var
  Root, Content: TJSONObject;
  Arr: TJSONArray;
begin
  Root := TJSONObject.Create;
  try
    Arr := TJSONArray.Create;
    Content := TJSONObject.Create;
    Content.Add('type', 'text');
    Content.Add('text', AText);
    Arr.Add(Content);
    Root.Add('content', Arr);
    Root.Add('isError', AIsError);
    Result := Root.AsJSON;
  finally
    Root.Free;
  end;
end;

function CallTool(const AName: string; Args: TJSONObject; AStore: TPromptStore; ASettings: TPromptSettings;
  out AIsError: Boolean): string;
var
  Items: TPromptArray;
  Id: Integer;
  P: TPromptItem;
  S, T, Err, Info: string;
  Style: string;
begin
  AIsError := False;
  Result := '';
  if AName = 'prompt_list' then
  begin
    S := '';
    T := '';
    if Args <> nil then
    begin
      if Args.Find('search', jtString) <> nil then S := Args.Get('search', '');
      if Args.Find('tag', jtString) <> nil then T := Args.Get('tag', '');
    end;
    AStore.ListPrompts(S, T, (Args <> nil) and (Args.Find('favorites_only', jtBoolean) <> nil) and Args.Get('favorites_only', False), Items);
    Result := ItemsToJson(Items);
  end
  else if AName = 'prompt_search' then
  begin
    S := '';
    if Args <> nil then S := Args.Get('query', '');
    AStore.ListPrompts(S, '', False, Items);
    Result := ItemsToJson(Items);
  end
  else if AName = 'prompt_add' then
  begin
    S := '';
    T := '';
    if Args <> nil then
    begin
      S := Args.Get('title', '');
      T := Args.Get('body', '');
    end;
    if Trim(T) = '' then
    begin
      AIsError := True;
      Result := '错误：body 不能为空';
      Exit;
    end;
    if Trim(S) = '' then
      S := Utf8Truncate(Trim(T), 24);
    Id := AStore.AddPrompt(S, T, Args.Get('tags', ''), Args.Get('source', 'mcp'));
    AStore.GetPrompt(Id, P);
    Result := JsonItem(P).AsJSON;
    JsonItem(P).Free;
  end
  else if AName = 'prompt_get' then
  begin
    Id := 0;
    if Args <> nil then Id := Args.Get('id', 0);
    if AStore.GetPrompt(Id, P) then
      Result := JsonItem(P).AsJSON
    else
    begin
      AIsError := True;
      Result := '未找到提示词 #' + IntToStr(Id);
    end;
  end
  else if AName = 'prompt_delete' then
  begin
    Id := 0;
    if Args <> nil then Id := Args.Get('id', 0);
    if AStore.GetPrompt(Id, P) then
    begin
      AStore.DeletePrompt(Id);
      Result := '{"deleted":' + IntToStr(Id) + '}';
    end
    else
    begin
      AIsError := True;
      Result := '未找到提示词 #' + IntToStr(Id);
    end;
  end
  else if AName = 'prompt_polish' then
  begin
    T := '';
    Style := STYLE_SIMPLIFY;
    if Args <> nil then
    begin
      T := Args.Get('text', '');
      Style := StyleFromDisplayName(Args.Get('style', STYLE_SIMPLIFY));
    end;
    if Trim(T) = '' then
    begin
      AIsError := True;
      Result := '错误：text 不能为空';
      Exit;
    end;
    Result := '{"style":"' + JsonEscape(Style) + '","result":"' + JsonEscape(RulePolish(Style, T)) + '"}';
  end
  else if AName = 'prompt_transcribe' then
  begin
    S := '';
    T := '';
    if Args <> nil then
    begin
      S := Args.Get('path', '');
      T := Args.Get('audio_base64', '');
    end;
    if S <> '' then
    begin
      if ASRTranscribePath(ASettings.ASRUrl, S, Args.Get('language', 'zh'), ASettings.ASRTimeoutMs, S, Err) = False then
      begin
        AIsError := True;
        Result := Err;
      end
      else
        Result := S;
    end
    else if T <> '' then
    begin
      if ASRTranscribeBase64(ASettings.ASRUrl, T, Args.Get('format', 'wav'), Args.Get('language', 'zh'),
        ASettings.ASRTimeoutMs, S, Err) then
        Result := S
      else
      begin
        AIsError := True;
        Result := Err;
      end;
    end
    else
    begin
      AIsError := True;
      Result := '错误：需要 path 或 audio_base64';
    end;
  end
  else if AName = 'prompt_route' then
  begin
    T := '';
    if Args <> nil then T := Args.Get('text', '');
    if ASRRouteText(ASettings.ASRUrl, T, ASettings.ASRTimeoutMs, Info) then
      Result := Info
    else
    begin
      AIsError := True;
      Result := Info;
    end;
  end
  else
  begin
    AIsError := True;
    Result := '未知工具：' + AName;
  end;
end;

function HandleRpc(Line: string; AStore: TPromptStore; ASettings: TPromptSettings): string;
var
  Req, Resp, Res: TJSONObject;
  IdVal: TJSONData;
  Method, ToolName, ToolRes: string;
  Params, Args: TJSONObject;
  IsError: Boolean;
  HasId: Boolean;
begin
  Result := '';
  try
    IdVal := GetJSON(Line);
  except
    on E: Exception do
      Exit('{"jsonrpc":"2.0","id":null,"error":{"code":-32700,"message":"Parse error"}}');
  end;
  try
    if not (IdVal is TJSONObject) then
      Exit('{"jsonrpc":"2.0","id":null,"error":{"code":-32600,"message":"Invalid Request"}}');
    Req := TJSONObject(IdVal);
    HasId := Req.Find('id') <> nil;
    Method := Req.Get('method', '');
    Params := Req.Find('params', jtObject) as TJSONObject;
    Resp := TJSONObject.Create;
    try
      Resp.Add('jsonrpc', '2.0');
      if HasId then
      begin
        if Req.Find('id').JSONType = jtString then
          Resp.Add('id', Req.Find('id').AsString)
        else
          Resp.Add('id', Req.Find('id').AsInt64);
      end;

      if Method = 'initialize' then
      begin
        Res := TJSONObject.Create;
        Res.Add('protocolVersion', '2024-11-05');
        Res.Add('capabilities', TJSONObject.Create(['tools', TJSONObject.Create(['listChanged', False])]));
        Res.Add('serverInfo', TJSONObject.Create(['name', 'z-prompt-studio', 'version', ZPROMPT_VERSION]));
        Resp.Add('result', Res);
      end
      else if Method = 'notifications/initialized' then
      begin
        if not HasId then
          Exit('');
      end
      else if Method = 'ping' then
      begin
        Resp.Add('result', TJSONObject.Create);
      end
      else if Method = 'tools/list' then
      begin
        Res := TJSONObject.Create;
        Res.Add('tools', TJSONArray.Create);
        AddToolDefs(TJSONArray(Res.Find('tools')));
        Resp.Add('result', Res);
      end
      else if Method = 'tools/call' then
      begin
        ToolName := '';
        Args := nil;
        if Params <> nil then
        begin
          ToolName := Params.Get('name', '');
          Args := Params.Find('arguments', jtObject) as TJSONObject;
        end;
        ToolRes := CallTool(ToolName, Args, AStore, ASettings, IsError);
        Resp.Add('result', GetJSON(MCPTextResult(ToolRes, IsError)));
      end
      else
      begin
        Res := TJSONObject.Create;
        Res.Add('code', -32601);
        Res.Add('message', 'Method not found: ' + Method);
        Resp.Add('error', Res);
      end;
      if not HasId then
        Exit('');
      Result := Resp.AsJSON;
    finally
      Resp.Free;
    end;
  finally
    IdVal.Free;
  end;
end;

function RunMcp: Integer;
var
  Line, OutLine: string;
  Store: TPromptStore;
  Settings: TPromptSettings;
begin
  Store := TPromptStore.Create(DataFilePath('prompts.db'));
  Store.Open;
  Settings := TPromptSettings.Create;
  Settings.Load;
  try
    while not EOF(Input) do
    begin
      ReadLn(Line);
      Line := Trim(Line);
      if Line = '' then
        Continue;
      OutLine := HandleRpc(Line, Store, Settings);
      if OutLine <> '' then
      begin
        WriteLn(OutLine);
        Flush(Output);
        Flush(StdErr);
      end;
    end;
    Result := 0;
  finally
    Settings.Free;
    Store.Free;
  end;
end;

function RunCLI: Integer;
var
  Cmd: string;
  I, ArgInt2: Integer;
  Arg: string;
  Store: TPromptStore;
begin
  Cmd := '';
  EnsureCliArgs;
  for I := 1 to GCliArgs.Count - 1 do
  begin
    Arg := GCliArgs[I];
    if Copy(Arg, 1, 7) = '--data=' then
      GDataDirOverride := Copy(Arg, 8, MaxInt)
    else if Arg = '--json' then
      GJson := True
    else if Arg = '--favorites' then
      GFavorites := True
    else if Copy(Arg, 1, 9) = '--search=' then
      GSearch := Copy(Arg, 10, MaxInt)
    else if Copy(Arg, 1, 6) = '--tag=' then
      GTag := Copy(Arg, 7, MaxInt)
    else if Copy(Arg, 1, 8) = '--title=' then
      GTitle := Copy(Arg, 9, MaxInt)
    else if Copy(Arg, 1, 7) = '--body=' then
      GBody := Copy(Arg, 8, MaxInt)
    else if Copy(Arg, 1, 7) = '--tags=' then
      GTags := Copy(Arg, 8, MaxInt)
    else if Copy(Arg, 1, 9) = '--source=' then
      GSource := Copy(Arg, 10, MaxInt)
    else if Copy(Arg, 1, 8) = '--style=' then
      GStyle := StyleFromDisplayName(Copy(Arg, 9, MaxInt))
    else if Copy(Arg, 1, 7) = '--text=' then
      GText := Copy(Arg, 8, MaxInt)
    else if Copy(Arg, 1, 6) = '--out=' then
      GOut := Copy(Arg, 7, MaxInt)
    else if Copy(Arg, 1, 5) = '--in=' then
      GIn := Copy(Arg, 6, MaxInt)
    else if Copy(Arg, 1, 7) = '--path=' then
      GPath := Copy(Arg, 8, MaxInt)
    else if Copy(Arg, 1, 7) = '--lang=' then
      GLang := Copy(Arg, 8, MaxInt)
    else if Copy(Arg, 1, 10) = '--base64=' then
      GBase64 := Copy(Arg, 11, MaxInt)
    else if Copy(Arg, 1, 9) = '--format=' then
      GFormat := Copy(Arg, 10, MaxInt)
    else if (Arg = '--version') or (Arg = '-v') or (Arg = '--help') or (Arg = '-h') or
      (Arg = '--selftest') or (Arg = '--mcp-stdio') then
      Cmd := LowerCase(Arg)
    else if (Copy(Arg, 1, 2) <> '--') and (Cmd = '') then
      Cmd := LowerCase(Arg);
  end;

  if (Cmd = '--version') or (Cmd = '-v') then
  begin
    Print('Z-Prompt Studio ' + ZPROMPT_VERSION);
    Exit(0);
  end;
  if (Cmd = '--help') or (Cmd = '-h') or (Cmd = 'help') then
  begin
    Print('Z-Prompt Studio CLI ' + ZPROMPT_VERSION);
    Print('用法：zprompt-cli <命令> [选项]');
    Print('  list [--search=词] [--tag=标签] [--favorites] [--json]');
    Print('  search --search=词 [--json]');
    Print('  add --title=标题 --body=正文 [--tags=标签1,标签2] [--source=manual|paste|voice|mcp] [--json]');
    Print('  polish --style=simplify|structured|role|translate --text=内容 [--json]');
    Print('  export --out=文件.json');
    Print('  import --in=文件.json');
    Print('  tags');
    Print('  asr-health | asr --path=音频 | route --text=文本');
    Print('  --mcp-stdio        启动标准 MCP stdio 服务');
    Print('  --selftest         运行核心逻辑自测');
    Print('  --data=<目录>      指定数据目录（默认 <exe目录>\data）');
    Exit(0);
  end;
  if Cmd = '--selftest' then
    Exit(RunSelftest);
  if Cmd = '--mcp-stdio' then
    Exit(RunMcp);
  if Cmd = 'asr-health' then
    Exit(RunAsrCli);
  if Cmd = 'asr' then
    Exit(RunAsrCli);
  if Cmd = 'route' then
    Exit(RunAsrCli);

  Store := NewStore;
  try
    if (Cmd = '') or (Cmd = 'list') then
      Result := RunList(Store)
    else if Cmd = 'search' then
      Result := RunList(Store)
    else if Cmd = 'add' then
      Result := RunAdd(Store)
    else if Cmd = 'polish' then
      Result := RunPolish
    else if Cmd = 'tags' then
    begin
      with Store.ListTags do
      try
        if GJson then
        begin
          Write('[');
          for I := 0 to Count - 1 do
          begin
            if I > 0 then Write(',');
            Write('"' + JsonEscape(Strings[I]) + '"');
          end;
          WriteLn(']');
        end
        else
          for I := 0 to Count - 1 do
            Print(Strings[I]);
      finally
        Free;
      end;
      Result := 0;
    end
    else if Cmd = 'export' then
    begin
      if GOut = '' then GOut := DataFilePath('prompts-export.json');
      I := Store.ExportJson(GOut);
      Print(Format('已导出 %d 条提示词到 %s', [I, ExtractFileName(GOut)]));
      Result := 0;
    end
    else if Cmd = 'import' then
    begin
      if GIn = '' then
      begin
        Print('错误：--in 不能为空');
        Exit(2);
      end;
      if Store.ImportJson(GIn, I, ArgInt2) then
      begin
        Print(Format('已导入：新增 %d 条，跳过重复 %d 条', [I, ArgInt2]));
        Result := 0;
      end
      else
      begin
        Print('错误：导入失败，请检查 JSON 文件');
        Result := 1;
      end;
    end
    else
    begin
      Print('未知命令：' + Cmd + '（使用 --help 查看用法）');
      Result := 2;
    end;
  finally
    Store.Free;
  end;
end;

end.