unit ZPrompt.Core;

{ Z-Prompt Studio 公共类型与小工具。
  - 不依赖任何界面单元，GUI / CLI / MCP 共用。
  - 数据目录默认在可执行文件同级的 data\ 下，可用 --data=<dir> 或环境变量
    ZPROMPT_DATA_DIR 覆盖，方便便携运行和演示。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  SysUtils, Classes, DateUtils;

const
  ZPROMPT_VERSION = '1.0.0';
  ZPROMPT_APP_NAME = 'Z-Prompt Studio';

type
  TPromptItem = record
    Id: Integer;
    Title: string;
    Body: string;
    Tags: string;
    Source: string;
    CreatedAt: string;
    UpdatedAt: string;
    UseCount: Integer;
    Favorite: Boolean;
  end;
  TPromptArray = array of TPromptItem;

  TPromptTemplate = record
    Id: Integer;
    Name: string;
    Body: string;
    Builtin: Boolean;
  end;
  TPromptTemplateArray = array of TPromptTemplate;

function NowIso: string;
function JsonEscape(const S: string): string;
function NormalizeTags(const TagsCsv: string): string;
function ParseCsvTags(const Tags: string): TStringList;
function ExtractVariables(const Body: string): TStringList;
function ApplyVariables(const Body: string; const Names, Values: TStrings): string;
function AppDataDir: string;
function DataFilePath(const AName: string): string;
function StripFillerWords(const S: string): string;
function Utf8Truncate(const S: string; AMaxChars: Integer): string;
function CountCjkChars(const S: string): Integer;

var
  GDataDirOverride: string = '';

implementation

function NowIso: string;
begin
  Result := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
end;

function JsonEscape(const S: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    case C of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #8: Result := Result + '\b';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #12: Result := Result + '\f';
      #13: Result := Result + '\r';
    else
      if Ord(C) < 32 then
        Result := Result + '\u' + IntToHex(Ord(C), 4)
      else
        Result := Result + C;
    end;
  end;
end;

function NormalizeTags(const TagsCsv: string): string;
var
  L: TStringList;
  I: Integer;
begin
  Result := '';
  L := ParseCsvTags(TagsCsv);
  try
    for I := 0 to L.Count - 1 do
    begin
      if Result <> '' then
        Result := Result + ',';
      Result := Result + L[I];
    end;
  finally
    L.Free;
  end;
end;

function ExtractVariables(const Body: string): TStringList;
{ 提取双花括号变量占位符（变量名两侧各两个花括号），按出现顺序去重。支持中文、英文、数字、下划线、连字符。 }
var
  I, J, N: Integer;
  Name: string;
  V: string;
begin
  Result := TStringList.Create;
  Result.CaseSensitive := True;
  N := Length(Body);
  I := 1;
  while I <= N - 3 do
  begin
    if (Body[I] = '{') and (Body[I + 1] = '{') then
    begin
      J := I + 2;
      Name := '';
      while (J <= N) and (Body[J] <> '}') and (J - I <= 60) do
      begin
        Name := Name + Body[J];
        Inc(J);
      end;
      if (J <= N - 1) and (Body[J] = '}') and (Body[J + 1] = '}') and (Trim(Name) <> '') and
        (Pos('{', Name) = 0) then
      begin
        V := Trim(Name);
        if Result.IndexOf(V) < 0 then
          Result.Add(V);
        I := J + 2;
        Continue;
      end;
    end;
    Inc(I);
  end;
end;

function ApplyVariables(const Body: string; const Names, Values: TStrings): string;
var
  I: Integer;
  Key, Val: string;
begin
  Result := Body;
  if Names = nil then
    Exit;
  for I := 0 to Names.Count - 1 do
  begin
    Key := Names[I];
    if (Values <> nil) and (I < Values.Count) then
      Val := Values[I]
    else
      Val := '';
    Result := StringReplace(Result, '{{' + Key + '}}', Val, [rfReplaceAll]);
  end;
end;

function AppDataDir: string;
var
  Env: string;
begin
  if Trim(GDataDirOverride) <> '' then
    Exit(ExpandFileName(GDataDirOverride));
  Env := Trim(GetEnvironmentVariable('ZPROMPT_DATA_DIR'));
  if Env <> '' then
    Exit(ExpandFileName(Env));
  Result := IncludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(ParamStr(0)))) + 'data';
end;

function DataFilePath(const AName: string): string;
begin
  Result := IncludeTrailingPathDelimiter(AppDataDir) + AName;
end;

function ParseCsvTags(const Tags: string): TStringList;
var
  Parts: TStringList;
  I: Integer;
  S: string;
begin
  Result := TStringList.Create;
  Result.CaseSensitive := False;
  Result.Duplicates := dupIgnore;
  Result.Sorted := False;
  if Trim(Tags) = '' then
    Exit;
  Parts := TStringList.Create;
  try
    Parts.StrictDelimiter := True;
    Parts.Delimiter := ',';
    Parts.DelimitedText := Tags;
    for I := 0 to Parts.Count - 1 do
    begin
      S := Trim(Parts[I]);
      S := StringReplace(S, '，', ',', [rfReplaceAll]);
      if S <> '' then
      begin
        { 先去重再追加，保留用户输入顺序（不依赖区域排序） }
        if Result.IndexOf(S) < 0 then
          Result.Add(S);
      end;
    end;
  finally
    Parts.Free;
  end;
end;

function StripFillerWords(const S: string): string;
const
  Fillers: array[0..13] of string = (
    '嗯，', '嗯,', '嗯 ', '呃，', '呃,', '呃 ', '额，', '额,',
    '那个，', '就是说，', '就是，', '其实，', '然后，', '那个'
  );
var
  I: Integer;
  R: string;
begin
  R := S;
  for I := Low(Fillers) to High(Fillers) do
  begin
    R := StringReplace(R, Fillers[I], '', [rfReplaceAll]);
  end;
  Result := Trim(R);
end;

function Utf8Truncate(const S: string; AMaxChars: Integer): string;
var
  I, N, Step, B: Integer;
begin
  if AMaxChars <= 0 then
    Exit('');
  I := 1;
  N := 0;
  while (I <= Length(S)) and (N < AMaxChars) do
  begin
    B := Ord(S[I]);
    if B < $80 then
      Step := 1
    else if B < $E0 then
      Step := 2
    else if B < $F0 then
      Step := 3
    else
      Step := 4;
    Inc(I, Step);
    Inc(N);
  end;
  if I > Length(S) then
    Result := S
  else
    Result := Copy(S, 1, I - 1);
end;

function CountCjkChars(const S: string): Integer;
{ 粗略统计 CJK 汉字数量：UTF-8 首字节 E4..E9 覆盖 U+4E00..U+9FFF 区间。 }
var
  I, Step, B: Integer;
begin
  Result := 0;
  I := 1;
  while I <= Length(S) do
  begin
    B := Ord(S[I]);
    if (B >= $E4) and (B <= $E9) then
      Inc(Result);
    if B < $80 then
      Step := 1
    else if B < $E0 then
      Step := 2
    else if B < $F0 then
      Step := 3
    else
      Step := 4;
    Inc(I, Step);
  end;
end;

end.