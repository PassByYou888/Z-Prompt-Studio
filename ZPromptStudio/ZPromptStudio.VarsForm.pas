unit ZPromptStudio.VarsForm;

{ 变量占位符填充对话框：读取双花括号变量，用户在网格“值”列填值，实时预览最终文本。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, Grids,
  ZPrompt.Core, ZPromptStudio.Theme, ZPromptStudio.ConfirmForm;

type
  TZPromptVarsForm = class(TForm)
    LblTitle: TLabel;
    LblHint: TLabel;
    PanelFooter: TPanel;
    BtnOk: TButton;
    BtnCancel: TButton;
    GridVars: TStringGrid;
    LblPreview: TLabel;
    MemoPreview: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure BtnOkClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
    procedure GridVarsEditingDone(Sender: TObject);
  private
    FTemplate: string;
    FNames: TStringList;
    FValues: TStringList;
    FResult: string;
    procedure ApplyTheme;
    procedure UpdatePreview;
  public
    property TemplateBody: string read FTemplate write FTemplate;
    property ResultText: string read FResult;
  end;

implementation

{$R *.lfm}

procedure TZPromptVarsForm.FormCreate(Sender: TObject);
begin
  FNames := TStringList.Create;
  FValues := TStringList.Create;
  FResult := '';
end;

procedure TZPromptVarsForm.ApplyTheme;
var
  P: TPromptPalette;
begin
  P := PromptPalette(False);
  Color := P.Bg;
  LblTitle.Font.Color := P.Text;
  LblHint.Font.Color := P.Text2;
  LblPreview.Font.Color := P.Text;
  PanelFooter.Color := P.Surface;
  StyleGrid(GridVars, P);
  StyleMemo(MemoPreview, P, True);
  StyleButton(BtnOk, P, True);
  StyleButton(BtnCancel, P);
end;

procedure TZPromptVarsForm.FormShow(Sender: TObject);
var
  Vars: TStringList;
  I: Integer;
begin
  Vars := ExtractVariables(FTemplate);
  try
    FNames.Clear;
    FValues.Clear;
    for I := 0 to Vars.Count - 1 do
    begin
      FNames.Add(Vars[I]);
      FValues.Add('');
    end;
  finally
    Vars.Free;
  end;
  GridVars.ColCount := 2;
  GridVars.RowCount := FNames.Count + 1;
  GridVars.FixedRows := 1;
  GridVars.Cells[0, 0] := '变量';
  GridVars.Cells[1, 0] := '值';
  GridVars.ColWidths[0] := 220;
  GridVars.ColWidths[1] := 360;
  for I := 0 to FNames.Count - 1 do
  begin
    GridVars.Cells[0, I + 1] := '{{' + FNames[I] + '}}';
    GridVars.Cells[1, I + 1] := '';
  end;
  ApplyTheme;
  UpdatePreview;
end;

procedure TZPromptVarsForm.UpdatePreview;
var
  I: Integer;
begin
  for I := 0 to FNames.Count - 1 do
  begin
    if GridVars.RowCount > I + 1 then
      FValues[I] := GridVars.Cells[1, I + 1];
    if Trim(FValues[I]) = '' then
      FValues[I] := '{{' + FNames[I] + '}}';
  end;
  FResult := ApplyVariables(FTemplate, FNames, FValues);
  MemoPreview.Text := FResult;
end;

procedure TZPromptVarsForm.GridVarsEditingDone(Sender: TObject);
begin
  UpdatePreview;
end;

procedure TZPromptVarsForm.BtnOkClick(Sender: TObject);
var
  I: Integer;
  Missing: string;
begin
  Missing := '';
  for I := 0 to FNames.Count - 1 do
  begin
    FValues[I] := Trim(GridVars.Cells[1, I + 1]);
    if FValues[I] = '' then
      Missing := Missing + ' {{' + FNames[I] + '}}';
  end;
  if Missing <> '' then
  begin
    if not ConfirmDialog('仍有变量未填写', '以下变量未填写：' + Missing + #10 +
      '未填写的占位符会原样保留。仍然生成吗？', '仍然生成') then
      Exit;
    UpdatePreview;
  end
  else
    UpdatePreview;
  ModalResult := mrOk;
end;

procedure TZPromptVarsForm.BtnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

end.