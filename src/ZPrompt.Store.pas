unit ZPrompt.Store;

{ Z-Prompt Studio 本地提示词库（SQLite，本地优先，默认不上传）。
  - prompts：标题、正文、标签、来源、时间、使用次数、收藏
  - templates：可编辑的润色模板
  - 导出/导入 JSON（含提示词与模板），用于备份和迁移
  Windows 下优先使用系统自带的 winsqlite3.dll，无需随包附带 DLL。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  SysUtils, Classes, SQLite3Dyn, ZPrompt.Core;

type
  TPromptStore = class
  private
    FHandle: Psqlite3;
    FPath: string;
    FOpen: Boolean;
    function LastError: string;
    procedure ExecSQL(const SQL: string);
    function PrepareSQL(const SQL: string): Psqlite3_stmt;
    procedure BindText(Stmt: Psqlite3_stmt; Idx: Integer; const Value: string);
    procedure BindInt(Stmt: Psqlite3_stmt; Idx: Integer; Value: Int64);
    function ColText(Stmt: Psqlite3_stmt; Idx: Integer): string;
    function PromptFromStmt(Stmt: Psqlite3_stmt): TPromptItem;
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    procedure Open;
    procedure Close;
    procedure EnsureSchema;
    property FileName: string read FPath;
    property IsOpen: Boolean read FOpen;

    function CountPrompts: Integer;
    procedure ListPrompts(const ASearch, ATag: string; AFavoritesOnly: Boolean;
      out AItems: TPromptArray);
    function GetPrompt(AId: Integer; out P: TPromptItem): Boolean;
    function FindIdentical(const ATitle, ABody: string): Integer;
    function AddPrompt(const ATitle, ABody, ATags, ASource: string): Integer;
    procedure UpdatePrompt(const P: TPromptItem);
    procedure DeletePrompt(AId: Integer);
    procedure IncrementUse(AId: Integer);
    procedure SetFavorite(AId: Integer; AFav: Boolean);
    procedure ClearPrompts;
    function ListTags: TStringList;

    procedure SeedTemplates;
    procedure ListTemplates(out AItems: TPromptTemplateArray);
    function AddTemplate(const AName, ABody: string): Integer;
    procedure SaveTemplate(AId: Integer; const AName, ABody: string);
    procedure DeleteTemplate(AId: Integer);

    function ExportJson(const AFile: string): Integer;
    function ImportJson(const AFile: string; out AAdded, ASkipped: Integer): Boolean;
  end;

procedure EnsureSqliteAvailable;
procedure WriteUtf8TextFile(const AFileName, AContent: string);
function ReadUtf8TextFile(const AFileName: string): string;

implementation

uses
  fpjson, jsonparser;

function TransientDestructor: sqlite3_destructor_type; inline;
begin
  Result := sqlite3_destructor_type(Pointer(-1));
end;

var
  GSqliteReady: Boolean = False;

procedure EnsureSqliteAvailable;
var
  Lib: string;
begin
  if GSqliteReady then
    Exit;
{$IFDEF MSWINDOWS}
  Lib := IncludeTrailingPathDelimiter(GetEnvironmentVariable('SystemRoot')) + 'System32\winsqlite3.dll';
  if FileExists(Lib) then
    SQLiteDefaultLibrary := 'winsqlite3.dll'
  else
    SQLiteDefaultLibrary := 'sqlite3.dll';
{$ELSE}
  SQLiteDefaultLibrary := 'sqlite3';
{$ENDIF}
  if InitializeSQLite(SQLiteDefaultLibrary) <= 0 then
    raise Exception.Create('SQLite library could not be loaded: ' + SQLiteDefaultLibrary);
  GSqliteReady := True;
end;

procedure WriteUtf8TextFile(const AFileName, AContent: string);
var
  FS: TFileStream;
begin
  ForceDirectories(ExtractFileDir(ExpandFileName(AFileName)));
  FS := TFileStream.Create(ExpandFileName(AFileName), fmCreate);
  try
    if Length(AContent) > 0 then
      FS.WriteBuffer(AContent[1], Length(AContent));
  finally
    FS.Free;
  end;
end;

function ReadUtf8TextFile(const AFileName: string): string;
var
  FS: TFileStream;
  N: Int64;
  I: Integer;
begin
  Result := '';
  FS := TFileStream.Create(ExpandFileName(AFileName), fmOpenRead or fmShareDenyNone);
  try
    N := FS.Size;
    if N <= 0 then
      Exit;
    SetLength(Result, N);
    FS.ReadBuffer(Result[1], N);
    if (Length(Result) >= 3) and (Ord(Result[1]) = $EF) and (Ord(Result[2]) = $BB) and (Ord(Result[3]) = $BF) then
      Delete(Result, 1, 3);
    { 去掉 UTF-8 解码后可能残留的 NUL 字符 }
    I := Pos(#0, Result);
    if I > 0 then
      Result := Copy(Result, 1, I - 1);
  finally
    FS.Free;
  end;
end;

{ TPromptStore }

constructor TPromptStore.Create(const AFileName: string);
begin
  inherited Create;
  FHandle := nil;
  FPath := ExpandFileName(AFileName);
  FOpen := False;
end;

destructor TPromptStore.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TPromptStore.LastError: string;
var
  P: PAnsiChar;
begin
  if FHandle = nil then
    Exit('database is not open');
  P := sqlite3_errmsg(FHandle);
  if P = nil then
    Exit('unknown SQLite error');
  Result := string(AnsiString(P));
end;

function TPromptStore.PrepareSQL(const SQL: string): Psqlite3_stmt;
var
  RC: Integer;
begin
  Result := nil;
  if FHandle = nil then
    raise Exception.Create('database is not open');
  RC := sqlite3_prepare_v2(FHandle, PAnsiChar(AnsiString(SQL)), -1, @Result, nil);
  if RC <> SQLITE_OK then
    raise Exception.Create('SQLite prepare failed: ' + LastError + ' / ' + SQL);
end;

procedure TPromptStore.BindText(Stmt: Psqlite3_stmt; Idx: Integer; const Value: string);
var
  Tmp: AnsiString;
begin
  Tmp := AnsiString(Value);
  if Length(Tmp) = 0 then
    sqlite3_bind_text(Stmt, Idx, '', 0, TransientDestructor)
  else
    sqlite3_bind_text(Stmt, Idx, PAnsiChar(Tmp), Length(Tmp), TransientDestructor);
end;

procedure TPromptStore.BindInt(Stmt: Psqlite3_stmt; Idx: Integer; Value: Int64);
begin
  sqlite3_bind_int64(Stmt, Idx, Value);
end;

function TPromptStore.ColText(Stmt: Psqlite3_stmt; Idx: Integer): string;
var
  P: PAnsiChar;
  N: Integer;
begin
  Result := '';
  if Stmt = nil then
    Exit;
  P := sqlite3_column_text(Stmt, Idx);
  if P = nil then
    Exit;
  N := sqlite3_column_bytes(Stmt, Idx);
  if N <= 0 then
    Exit;
  SetString(Result, P, N);
end;

procedure TPromptStore.ExecSQL(const SQL: string);
var
  RC: Integer;
  Err: PAnsiChar;
begin
  if FHandle = nil then
    raise Exception.Create('database is not open');
  RC := sqlite3_exec(FHandle, PAnsiChar(AnsiString(SQL)), nil, nil, @Err);
  if RC <> SQLITE_OK then
  begin
    if Err <> nil then
      raise Exception.Create('SQLite exec failed: ' + string(AnsiString(Err)));
    raise Exception.Create('SQLite exec failed: ' + LastError);
  end;
end;

procedure TPromptStore.Open;
var
  RC: Integer;
begin
  Close;
  EnsureSqliteAvailable;
  ForceDirectories(ExtractFileDir(FPath));
  RC := sqlite3_open_v2(PAnsiChar(AnsiString(FPath)), @FHandle,
    SQLITE_OPEN_READWRITE or SQLITE_OPEN_CREATE, nil);
  if RC <> SQLITE_OK then
  begin
    if FHandle <> nil then
      sqlite3_close(FHandle);
    FHandle := nil;
    raise Exception.CreateFmt('cannot open SQLite database (code %d): %s', [RC, FPath]);
  end;
  FOpen := True;
  sqlite3_busy_timeout(FHandle, 5000);
  EnsureSchema;
  SeedTemplates;
end;

procedure TPromptStore.Close;
begin
  if FHandle <> nil then
  begin
    sqlite3_close(FHandle);
    FHandle := nil;
  end;
  FOpen := False;
end;

procedure TPromptStore.EnsureSchema;
begin
  ExecSQL(
    'CREATE TABLE IF NOT EXISTS prompts(' +
    ' id INTEGER PRIMARY KEY AUTOINCREMENT,' +
    ' title TEXT NOT NULL DEFAULT '''',' +
    ' body TEXT NOT NULL DEFAULT '''',' +
    ' tags TEXT NOT NULL DEFAULT '''',' +
    ' source TEXT NOT NULL DEFAULT ''manual'',' +
    ' created_at TEXT NOT NULL DEFAULT '''',' +
    ' updated_at TEXT NOT NULL DEFAULT '''',' +
    ' use_count INTEGER NOT NULL DEFAULT 0,' +
    ' favorite INTEGER NOT NULL DEFAULT 0)');
  ExecSQL(
    'CREATE TABLE IF NOT EXISTS templates(' +
    ' id INTEGER PRIMARY KEY AUTOINCREMENT,' +
    ' name TEXT NOT NULL UNIQUE,' +
    ' body TEXT NOT NULL DEFAULT '''',' +
    ' builtin INTEGER NOT NULL DEFAULT 0)');
  ExecSQL('CREATE INDEX IF NOT EXISTS idx_prompts_updated ON prompts(updated_at DESC)');
end;

procedure TPromptStore.SeedTemplates;
begin
  if sqlite3_changes(FHandle) < 0 then ; { no-op: keep compiler quiet on unused branch }
  ExecSQL('INSERT OR IGNORE INTO templates(name, body, builtin) VALUES(''simplify'', ''精简：去口语与重复，保留核心要求'', 1)');
  ExecSQL('INSERT OR IGNORE INTO templates(name, body, builtin) VALUES(''structured'', ''结构化：目标 / 背景 / 要求 / 输出格式'', 1)');
  ExecSQL('INSERT OR IGNORE INTO templates(name, body, builtin) VALUES(''role'', ''角色设定：设定专家角色再提任务'', 1)');
  ExecSQL('INSERT OR IGNORE INTO templates(name, body, builtin) VALUES(''translate'', ''转英文：转为英文提示词'', 1)');
end;

function TPromptStore.CountPrompts: Integer;
var
  Stmt: Psqlite3_stmt;
begin
  Result := 0;
  Stmt := PrepareSQL('SELECT COUNT(*) FROM prompts');
  try
    if sqlite3_step(Stmt) = SQLITE_ROW then
      Result := sqlite3_column_int64(Stmt, 0);
  finally
    sqlite3_finalize(Stmt);
  end;
end;

function TPromptStore.PromptFromStmt(Stmt: Psqlite3_stmt): TPromptItem;
begin
  Result.Id := sqlite3_column_int64(Stmt, 0);
  Result.Title := ColText(Stmt, 1);
  Result.Body := ColText(Stmt, 2);
  Result.Tags := ColText(Stmt, 3);
  Result.Source := ColText(Stmt, 4);
  Result.CreatedAt := ColText(Stmt, 5);
  Result.UpdatedAt := ColText(Stmt, 6);
  Result.UseCount := sqlite3_column_int64(Stmt, 7);
  Result.Favorite := sqlite3_column_int64(Stmt, 8) <> 0;
end;

procedure TPromptStore.ListPrompts(const ASearch, ATag: string; AFavoritesOnly: Boolean;
  out AItems: TPromptArray);
var
  SQL: string;
  Stmt: Psqlite3_stmt;
  Idx, N: Integer;
  Q: string;
  TagNorm: string;
begin
  SetLength(AItems, 0);
  SQL := 'SELECT id,title,body,tags,source,created_at,updated_at,use_count,favorite FROM prompts WHERE 1=1';
  Q := Trim(ASearch);
  TagNorm := Trim(ATag);
  if Q <> '' then
    SQL := SQL + ' AND (title LIKE :q OR body LIKE :q OR tags LIKE :q)';
  if TagNorm <> '' then
    SQL := SQL + ' AND (''|'' || REPLACE(tags, '','', ''|'') || ''|'') LIKE :tag';
  if AFavoritesOnly then
    SQL := SQL + ' AND favorite <> 0';
  SQL := SQL + ' ORDER BY favorite DESC, updated_at DESC, id DESC';
  Stmt := PrepareSQL(SQL);
  try
    Idx := sqlite3_bind_parameter_index(Stmt, PAnsiChar(':q'));
    if (Q <> '') and (Idx > 0) then
      BindText(Stmt, Idx, '%' + Q + '%');
    Idx := sqlite3_bind_parameter_index(Stmt, PAnsiChar(':tag'));
    if (TagNorm <> '') and (Idx > 0) then
      BindText(Stmt, Idx, '%|' + TagNorm + '|%');
    N := 0;
    while sqlite3_step(Stmt) = SQLITE_ROW do
    begin
      SetLength(AItems, N + 1);
      AItems[N] := PromptFromStmt(Stmt);
      Inc(N);
    end;
  finally
    sqlite3_finalize(Stmt);
  end;
end;

function TPromptStore.GetPrompt(AId: Integer; out P: TPromptItem): Boolean;
var
  Stmt: Psqlite3_stmt;
begin
  Result := False;
  FillChar(P, SizeOf(P), 0);
  P.Id := 0;
  P.Title := '';
  P.Body := '';
  P.Tags := '';
  P.Source := '';
  P.CreatedAt := '';
  P.UpdatedAt := '';
  P.UseCount := 0;
  P.Favorite := False;
  Stmt := PrepareSQL('SELECT id,title,body,tags,source,created_at,updated_at,use_count,favorite FROM prompts WHERE id = :id');
  try
    BindInt(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':id')), AId);
    if sqlite3_step(Stmt) = SQLITE_ROW then
    begin
      P := PromptFromStmt(Stmt);
      Result := True;
    end;
  finally
    sqlite3_finalize(Stmt);
  end;
end;

function TPromptStore.FindIdentical(const ATitle, ABody: string): Integer;
var
  Stmt: Psqlite3_stmt;
begin
  Result := 0;
  Stmt := PrepareSQL('SELECT id FROM prompts WHERE title = :t AND body = :b LIMIT 1');
  try
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':t')), ATitle);
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':b')), ABody);
    if sqlite3_step(Stmt) = SQLITE_ROW then
      Result := sqlite3_column_int64(Stmt, 0);
  finally
    sqlite3_finalize(Stmt);
  end;
end;

function TPromptStore.AddPrompt(const ATitle, ABody, ATags, ASource: string): Integer;
var
  Stmt: Psqlite3_stmt;
  NowS, Title2: string;
begin
  NowS := NowIso;
  Title2 := ATitle;
  if Trim(Title2) = '' then
    Title2 := '未命名提示词';
  Stmt := PrepareSQL(
    'INSERT INTO prompts(title,body,tags,source,created_at,updated_at,use_count,favorite) ' +
    'VALUES(:t,:b,:g,:s,:c,:u,0,0)');
  try
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':t')), Title2);
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':b')), ABody);
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':g')), NormalizeTags(ATags));
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':s')), ASource);
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':c')), NowS);
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':u')), NowS);
    if sqlite3_step(Stmt) <> SQLITE_DONE then
      raise Exception.Create('insert prompt failed: ' + LastError);
    Result := sqlite3_last_insert_rowid(FHandle);
  finally
    sqlite3_finalize(Stmt);
  end;
end;

procedure TPromptStore.UpdatePrompt(const P: TPromptItem);
var
  Stmt: Psqlite3_stmt;
begin
  Stmt := PrepareSQL(
    'UPDATE prompts SET title=:t, body=:b, tags=:g, source=:s, updated_at=:u, favorite=:f WHERE id=:id');
  try
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':t')), P.Title);
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':b')), P.Body);
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':g')), NormalizeTags(P.Tags));
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':s')), P.Source);
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':u')), NowIso);
    BindInt(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':f')), Ord(P.Favorite));
    BindInt(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':id')), P.Id);
    if sqlite3_step(Stmt) <> SQLITE_DONE then
      raise Exception.Create('update prompt failed: ' + LastError);
  finally
    sqlite3_finalize(Stmt);
  end;
end;

procedure TPromptStore.DeletePrompt(AId: Integer);
var
  Stmt: Psqlite3_stmt;
begin
  Stmt := PrepareSQL('DELETE FROM prompts WHERE id=:id');
  try
    BindInt(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':id')), AId);
    sqlite3_step(Stmt);
  finally
    sqlite3_finalize(Stmt);
  end;
end;

procedure TPromptStore.IncrementUse(AId: Integer);
begin
  ExecSQL('UPDATE prompts SET use_count = use_count + 1 WHERE id = ' + IntToStr(AId));
end;

procedure TPromptStore.SetFavorite(AId: Integer; AFav: Boolean);
begin
  ExecSQL('UPDATE prompts SET favorite = ' + IntToStr(Ord(AFav)) + ' WHERE id = ' + IntToStr(AId));
end;

procedure TPromptStore.ClearPrompts;
begin
  ExecSQL('DELETE FROM prompts');
  ExecSQL('DELETE FROM sqlite_sequence WHERE name = ''prompts''');
end;

function TPromptStore.ListTags: TStringList;
var
  Stmt: Psqlite3_stmt;
  L: TStringList;
  I: Integer;
  V: string;
begin
  Result := TStringList.Create;
  Result.Sorted := True;
  Result.Duplicates := dupIgnore;
  Result.CaseSensitive := False;
  Stmt := PrepareSQL('SELECT tags FROM prompts');
  try
    while sqlite3_step(Stmt) = SQLITE_ROW do
    begin
      V := ColText(Stmt, 0);
      L := ParseCsvTags(V);
      try
        for I := 0 to L.Count - 1 do
          Result.Add(L[I]);
      finally
        L.Free;
      end;
    end;
  finally
    sqlite3_finalize(Stmt);
  end;
end;

procedure TPromptStore.ListTemplates(out AItems: TPromptTemplateArray);
var
  Stmt: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(AItems, 0);
  Stmt := PrepareSQL('SELECT id,name,body,builtin FROM templates ORDER BY builtin DESC, id ASC');
  try
    N := 0;
    while sqlite3_step(Stmt) = SQLITE_ROW do
    begin
      SetLength(AItems, N + 1);
      AItems[N].Id := sqlite3_column_int64(Stmt, 0);
      AItems[N].Name := ColText(Stmt, 1);
      AItems[N].Body := ColText(Stmt, 2);
      AItems[N].Builtin := sqlite3_column_int64(Stmt, 3) <> 0;
      Inc(N);
    end;
  finally
    sqlite3_finalize(Stmt);
  end;
end;

function TPromptStore.AddTemplate(const AName, ABody: string): Integer;
var
  Stmt: Psqlite3_stmt;
begin
  if Trim(AName) = '' then
    raise Exception.Create('模板名称不能为空');
  Stmt := PrepareSQL('INSERT INTO templates(name, body, builtin) VALUES(:n,:b,0)');
  try
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':n')), Trim(AName));
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':b')), ABody);
    if sqlite3_step(Stmt) <> SQLITE_DONE then
      raise Exception.Create('模板名称已存在或写入失败：' + LastError);
    Result := sqlite3_last_insert_rowid(FHandle);
  finally
    sqlite3_finalize(Stmt);
  end;
end;

procedure TPromptStore.SaveTemplate(AId: Integer; const AName, ABody: string);
var
  Stmt: Psqlite3_stmt;
begin
  Stmt := PrepareSQL('UPDATE templates SET name=:n, body=:b WHERE id=:id');
  try
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':n')), Trim(AName));
    BindText(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':b')), ABody);
    BindInt(Stmt, sqlite3_bind_parameter_index(Stmt, PAnsiChar(':id')), AId);
    if sqlite3_step(Stmt) <> SQLITE_DONE then
      raise Exception.Create('保存模板失败：' + LastError);
  finally
    sqlite3_finalize(Stmt);
  end;
end;

procedure TPromptStore.DeleteTemplate(AId: Integer);
begin
  ExecSQL('DELETE FROM templates WHERE id = ' + IntToStr(AId) + ' AND builtin = 0');
end;

function TPromptStore.ExportJson(const AFile: string): Integer;
var
  Root, PO, TplObj: TJSONObject;
  PA, TA: TJSONArray;
  Items: TPromptArray;
  Tpls: TPromptTemplateArray;
  I: Integer;
  Text: string;
begin
  ListPrompts('', '', False, Items);
  ListTemplates(Tpls);
  Result := Length(Items);
  Root := TJSONObject.Create;
  try
    Root.Add('app', ZPROMPT_APP_NAME);
    Root.Add('version', ZPROMPT_VERSION);
    Root.Add('exported_at', NowIso);
    PA := TJSONArray.Create;
    for I := 0 to High(Items) do
    begin
      PO := TJSONObject.Create;
      PO.Add('title', Items[I].Title);
      PO.Add('body', Items[I].Body);
      PO.Add('tags', Items[I].Tags);
      PO.Add('source', Items[I].Source);
      PO.Add('created_at', Items[I].CreatedAt);
      PO.Add('updated_at', Items[I].UpdatedAt);
      PO.Add('use_count', Items[I].UseCount);
      PO.Add('favorite', Items[I].Favorite);
      PA.Add(PO);
    end;
    Root.Add('prompts', PA);
    TA := TJSONArray.Create;
    for I := 0 to High(Tpls) do
    begin
      TplObj := TJSONObject.Create;
      TplObj.Add('name', Tpls[I].Name);
      TplObj.Add('body', Tpls[I].Body);
      TA.Add(TplObj);
    end;
    Root.Add('templates', TA);
    Text := Root.AsJSON;
    WriteUtf8TextFile(AFile, Text);
  finally
    Root.Free;
  end;
end;

function TPromptStore.ImportJson(const AFile: string; out AAdded, ASkipped: Integer): Boolean;
var
  Data: TJSONData;
  Root, PO, TplObj: TJSONObject;
  PA, TA: TJSONArray;
  I: Integer;
  Title, Body, Tags, Source: string;
  TplName, TplBody: string;
begin
  Result := False;
  AAdded := 0;
  ASkipped := 0;
  try
    Data := GetJSON(ReadUtf8TextFile(AFile));
    try
      if not (Data is TJSONObject) then
        Exit;
      Root := TJSONObject(Data);
      PA := Root.Find('prompts', jtArray) as TJSONArray;
      if PA <> nil then
      begin
        for I := 0 to PA.Count - 1 do
        begin
          if not (PA.Items[I] is TJSONObject) then
            Continue;
          PO := TJSONObject(PA.Items[I]);
          Title := PO.Get('title', '');
          Body := PO.Get('body', '');
          Tags := PO.Get('tags', '');
          Source := PO.Get('source', 'import');
          if Source = '' then
            Source := 'import';
          if Trim(Title) = '' then
            Title := '未命名提示词';
          if FindIdentical(Title, Body) > 0 then
          begin
            Inc(ASkipped);
            Continue;
          end;
          AddPrompt(Title, Body, Tags, Source);
          Inc(AAdded);
        end;
      end;
      TA := Root.Find('templates', jtArray) as TJSONArray;
      if TA <> nil then
      begin
        for I := 0 to TA.Count - 1 do
        begin
          if not (TA.Items[I] is TJSONObject) then
            Continue;
          TplObj := TJSONObject(TA.Items[I]);
          TplName := Trim(TplObj.Get('name', ''));
          TplBody := TplObj.Get('body', '');
          if TplName = '' then
            Continue;
          { 内置模板不能覆盖；已存在的模板跳过 }
          try
            AddTemplate(TplName, TplBody);
          except
            on Exception do ; { 已存在：忽略 }
          end;
        end;
      end;
      Result := True;
    finally
      Data.Free;
    end;
  except
    Result := False;
  end;
end;

end.