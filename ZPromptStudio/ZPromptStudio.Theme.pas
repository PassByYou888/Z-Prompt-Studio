unit ZPromptStudio.Theme;

{ Z-Prompt Studio 语义色板（浅色 / 深色），对齐 Z-Studio 2.15 Flux Workbench 视觉令牌：
  浅色：浅蓝灰底 + 白卡片 + 靛蓝主色 + 青绿辅色；深色：午夜蓝层次 + 浅色文字 + 亮靛蓝强调。
  所有窗体与自绘控件只引用这里的语义色，不散落裸色值。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  SysUtils, Graphics, Controls, StdCtrls, ExtCtrls, ComCtrls, Grids;

type
  TPromptPalette = record
    Dark: Boolean;
    Bg: TColor;
    Surface: TColor;
    Surface2: TColor;
    Border: TColor;
    BorderSoft: TColor;
    Text: TColor;
    Text2: TColor;
    Muted: TColor;
    Accent: TColor;
    AccentHover: TColor;
    AccentSoft: TColor;
    Teal: TColor;
    OnAccent: TColor;
    Success: TColor;
    Warning: TColor;
    Danger: TColor;
    DangerSoft: TColor;
    Hover: TColor;
    Selection: TColor;
    InputBg: TColor;
    HeaderBg: TColor;
    GridLine: TColor;
    RailTop: TColor;
    RailBottom: TColor;
  end;

var
  GPromptPalette: TPromptPalette;

function LightPromptPalette: TPromptPalette;
function DarkPromptPalette: TPromptPalette;
function PromptPalette(ADark: Boolean): TPromptPalette;
procedure SetPromptTheme(ADark: Boolean);
function PromptThemeDark: Boolean;

procedure StyleEdit(AEdit: TCustomEdit; const P: TPromptPalette; AReadOnly: Boolean = False);
procedure StyleMemo(AMemo: TCustomMemo; const P: TPromptPalette; AReadOnly: Boolean = False);
procedure StyleCombo(ACombo: TCustomComboBox; const P: TPromptPalette);
procedure StyleGrid(AGrid: TStringGrid; const P: TPromptPalette);
procedure StyleStatusBar(ABar: TStatusBar; const P: TPromptPalette);
procedure SetLabelTone(ALabel: TLabel; AColor: TColor);

implementation

function C(R, G, B: Byte): TColor; inline;
begin
  Result := TColor(R or (G shl 8) or (B shl 16));
end;

function LightPromptPalette: TPromptPalette;
begin
  Result.Dark := False;
  Result.Bg := C($F3, $F5, $FB);
  Result.Surface := C($FF, $FF, $FF);
  Result.Surface2 := C($F1, $F4, $FA);
  Result.Border := C($DC, $E3, $EF);
  Result.BorderSoft := C($EB, $EF, $F7);
  Result.Text := C($0F, $17, $2A);
  Result.Text2 := C($33, $41, $55);
  Result.Muted := C($64, $74, $8B);
  Result.Accent := C($43, $38, $CA);
  Result.AccentHover := C($37, $30, $A3);
  Result.AccentSoft := C($EE, $F2, $FF);
  Result.Teal := C($0D, $94, $88);
  Result.OnAccent := clWhite;
  Result.Success := C($15, $80, $3D);
  Result.Warning := C($B4, $53, $09);
  Result.Danger := C($BE, $12, $3C);
  Result.DangerSoft := C($FE, $E8, $EC);
  Result.Hover := C($F3, $F6, $FC);
  Result.Selection := C($E6, $EC, $FF);
  Result.InputBg := clWhite;
  Result.HeaderBg := C($FF, $FF, $FF);
  Result.GridLine := C($EC, $F0, $F6);
  Result.RailTop := C($1E, $1B, $4B);
  Result.RailBottom := C($0F, $17, $2A);
end;

function DarkPromptPalette: TPromptPalette;
begin
  Result.Dark := True;
  Result.Bg := C($0B, $11, $20);
  Result.Surface := C($11, $1A, $2E);
  Result.Surface2 := C($17, $23, $3C);
  Result.Border := C($2A, $3A, $55);
  Result.BorderSoft := C($1F, $2C, $45);
  Result.Text := C($E6, $EE, $F9);
  Result.Text2 := C($CB, $D5, $E1);
  Result.Muted := C($94, $A3, $B8);
  Result.Accent := C($81, $8C, $F8);
  Result.AccentHover := C($A5, $B4, $FC);
  Result.AccentSoft := C($1E, $2A, $4F);
  Result.Teal := C($2D, $D4, $BF);
  Result.OnAccent := C($0B, $11, $20);
  Result.Success := C($34, $D3, $99);
  Result.Warning := C($FB, $BF, $24);
  Result.Danger := C($FB, $71, $85);
  Result.DangerSoft := C($3E, $1A, $27);
  Result.Hover := C($1B, $29, $44);
  Result.Selection := C($1E, $2C, $56);
  Result.InputBg := C($0E, $17, $2A);
  Result.HeaderBg := C($0E, $17, $2A);
  Result.GridLine := C($1F, $2C, $45);
  Result.RailTop := C($17, $1A, $3D);
  Result.RailBottom := C($08, $0E, $1C);
end;

function PromptPalette(ADark: Boolean): TPromptPalette;
begin
  if ADark then
    Result := DarkPromptPalette
  else
    Result := LightPromptPalette;
end;

procedure SetPromptTheme(ADark: Boolean);
begin
  GPromptPalette := PromptPalette(ADark);
end;

function PromptThemeDark: Boolean;
begin
  Result := GPromptPalette.Dark;
end;

procedure StyleEdit(AEdit: TCustomEdit; const P: TPromptPalette; AReadOnly: Boolean = False);
begin
  if AEdit = nil then
    Exit;
  if AReadOnly then
    AEdit.Color := P.Surface2
  else
    AEdit.Color := P.Surface;
  AEdit.Font.Color := P.Text;
  AEdit.Font.Name := 'Microsoft YaHei UI';
end;

procedure StyleMemo(AMemo: TCustomMemo; const P: TPromptPalette; AReadOnly: Boolean = False);
begin
  if AMemo = nil then
    Exit;
  if AReadOnly then
    AMemo.Color := P.Surface2
  else
    AMemo.Color := P.Surface;
  { 正文区（正文 / 润色对比 / 模板说明 / 变量预览）统一 12 号字，满足中文正文不小于 12pt }
  AMemo.Font.Name := 'Microsoft YaHei UI';
  AMemo.Font.Size := 12;
  AMemo.Font.Color := P.Text;
  AMemo.BorderStyle := bsNone;
end;

procedure StyleCombo(ACombo: TCustomComboBox; const P: TPromptPalette);
begin
  if ACombo = nil then
    Exit;
  ACombo.Color := P.Surface;
  ACombo.Font.Color := P.Text;
  ACombo.Font.Name := 'Microsoft YaHei UI';
  ACombo.Font.Height := -13;
end;

procedure StyleGrid(AGrid: TStringGrid; const P: TPromptPalette);
begin
  if AGrid = nil then
    Exit;
  AGrid.Color := P.Surface;
  AGrid.FixedColor := P.Surface2;
  AGrid.Font.Color := P.Text;
  AGrid.Font.Name := 'Microsoft YaHei UI';
  AGrid.Font.Height := -13;
  AGrid.GridLineColor := P.GridLine;
end;

procedure StyleStatusBar(ABar: TStatusBar; const P: TPromptPalette);
begin
  if ABar = nil then
    Exit;
  ABar.Color := P.Surface2;
  ABar.Font.Color := P.Text2;
end;

procedure SetLabelTone(ALabel: TLabel; AColor: TColor);
begin
  if ALabel <> nil then
    ALabel.Font.Color := AColor;
end;

initialization
  SetPromptTheme(False);

end.
