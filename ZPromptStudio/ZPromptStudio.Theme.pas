unit ZPromptStudio.Theme;

{ Z-Prompt Studio 语义色板（浅色 / 深色），复用 Z 系 Flux 系列配色口径：
  浅色：浅蓝灰底 + 白卡 + 靛蓝强调；深色：午夜蓝 + 浅色文字 + 亮靛蓝强调。
  所有窗体只引用这里的语义色，不散落裸色值。 }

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
  end;

function LightPromptPalette: TPromptPalette;
function DarkPromptPalette: TPromptPalette;
function PromptPalette(ADark: Boolean): TPromptPalette;

procedure StyleButton(ABtn: TButton; const P: TPromptPalette; APrimary: Boolean = False;
  ADanger: Boolean = False);
procedure StyleEdit(AEdit: TCustomEdit; const P: TPromptPalette; AReadOnly: Boolean = False);
procedure StyleMemo(AMemo: TCustomMemo; const P: TPromptPalette; AReadOnly: Boolean = False);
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
  Result.Bg := C($F3, $F5, $F9);
  Result.Surface := C($FF, $FF, $FF);
  Result.Surface2 := C($F8, $FA, $FC);
  Result.Border := C($CB, $D5, $E1);
  Result.BorderSoft := C($E2, $E8, $F0);
  Result.Text := C($0F, $17, $2A);
  Result.Text2 := C($33, $41, $55);
  Result.Muted := C($5B, $6B, $80);
  Result.Accent := C($4F, $46, $E5);
  Result.AccentHover := C($43, $38, $CA);
  Result.AccentSoft := C($E0, $E7, $FF);
  Result.OnAccent := clWhite;
  Result.Success := C($15, $80, $3D);
  Result.Warning := C($B4, $53, $09);
  Result.Danger := C($B9, $1C, $1C);
  Result.DangerSoft := C($FE, $E2, $E2);
  Result.Hover := C($EE, $F2, $FF);
  Result.Selection := C($E0, $E7, $FF);
  Result.InputBg := clWhite;
  Result.HeaderBg := C($F1, $F5, $F9);
  Result.GridLine := C($E2, $E8, $F0);
end;

function DarkPromptPalette: TPromptPalette;
begin
  Result.Dark := True;
  Result.Bg := C($0B, $11, $20);
  Result.Surface := C($11, $1A, $2E);
  Result.Surface2 := C($17, $23, $3C);
  Result.Border := C($33, $41, $55);
  Result.BorderSoft := C($24, $32, $4A);
  Result.Text := C($F1, $F5, $F9);
  Result.Text2 := C($CB, $D5, $E1);
  Result.Muted := C($94, $A3, $B8);
  Result.Accent := C($81, $8C, $F8);
  Result.AccentHover := C($A5, $B4, $FC);
  Result.AccentSoft := C($1E, $2A, $4F);
  Result.OnAccent := C($0B, $11, $20);
  Result.Success := C($4A, $DE, $80);
  Result.Warning := C($FB, $BF, $24);
  Result.Danger := C($F8, $71, $71);
  Result.DangerSoft := C($3B, $16, $16);
  Result.Hover := C($1B, $29, $44);
  Result.Selection := C($26, $3B, $67);
  Result.InputBg := C($0F, $19, $2C);
  Result.HeaderBg := C($17, $23, $3C);
  Result.GridLine := C($24, $32, $4A);
end;

function PromptPalette(ADark: Boolean): TPromptPalette;
begin
  if ADark then
    Result := DarkPromptPalette
  else
    Result := LightPromptPalette;
end;

procedure StyleButton(ABtn: TButton; const P: TPromptPalette; APrimary: Boolean = False;
  ADanger: Boolean = False);
begin
  ABtn.Font.Name := 'Microsoft YaHei UI';
  ABtn.Font.Height := -13;
  if ABtn.Font.Height < -19 then
    ABtn.Font.Height := -13;
  if APrimary then
  begin
    ABtn.Color := P.Accent;
    ABtn.Font.Color := P.OnAccent;
  end
  else if ADanger then
  begin
    ABtn.Color := P.DangerSoft;
    ABtn.Font.Color := P.Danger;
  end
  else
  begin
    ABtn.Color := P.Surface2;
    ABtn.Font.Color := P.Text;
  end;
end;

procedure StyleEdit(AEdit: TCustomEdit; const P: TPromptPalette; AReadOnly: Boolean = False);
begin
  AEdit.Color := P.InputBg;
  if AReadOnly then
    AEdit.Color := P.Surface2;
  AEdit.Font.Color := P.Text;
  AEdit.Font.Name := 'Microsoft YaHei UI';
  AEdit.Font.Height := -13;
end;

procedure StyleMemo(AMemo: TCustomMemo; const P: TPromptPalette; AReadOnly: Boolean = False);
begin
  AMemo.Color := P.InputBg;
  if AReadOnly then
    AMemo.Color := P.Surface2;
  { 正文区（正文 / 润色对比 / 模板说明 / 变量预览）统一 12 号字，满足中文正文不小于 12pt }
  AMemo.Font.Name := 'Microsoft YaHei UI';
  AMemo.Font.Size := 12;
  AMemo.Font.Color := P.Text;
end;

procedure StyleGrid(AGrid: TStringGrid; const P: TPromptPalette);
begin
  AGrid.Color := P.Surface;
  AGrid.FixedColor := P.HeaderBg;
  AGrid.Font.Color := P.Text;
  AGrid.Font.Name := 'Microsoft YaHei UI';
  AGrid.Font.Height := -13;
  AGrid.GridLineColor := P.GridLine;
end;

procedure StyleStatusBar(ABar: TStatusBar; const P: TPromptPalette);
begin
  ABar.Color := P.Surface2;
  ABar.Font.Color := P.Text2;
end;

procedure SetLabelTone(ALabel: TLabel; AColor: TColor);
begin
  ALabel.Font.Color := AColor;
end;

end.