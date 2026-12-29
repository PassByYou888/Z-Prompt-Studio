unit ZPromptStudio.ConfirmForm;

{ 通用确认对话框：界面与按钮均为中文（确定 / 取消），
  用来替代 LCL MessageDlg 在中文界面里显示英文 Yes/No 按钮的问题。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls,
  ZPromptStudio.Theme;

type
  TZPromptConfirmForm = class(TForm)
    LblMsg: TLabel;
    BtnOk: TButton;
    BtnCancel: TButton;
    procedure FormShow(Sender: TObject);
    procedure BtnOkClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
  public
    MsgText: string;
    OkCaption: string;
    DangerAction: Boolean;
  end;

function ConfirmDialog(const ACaption, AMsg: string; const AOkCaption: string = '确定';
  ADanger: Boolean = False): Boolean;

implementation

{$R *.lfm}

function ConfirmDialog(const ACaption, AMsg, AOkCaption: string; ADanger: Boolean): Boolean;
var
  F: TZPromptConfirmForm;
begin
  Result := False;
  F := TZPromptConfirmForm.Create(nil);
  try
    F.Caption := ACaption;
    F.MsgText := AMsg;
    F.OkCaption := AOkCaption;
    F.DangerAction := ADanger;
    Result := F.ShowModal = mrOk;
  finally
    F.Free;
  end;
end;

procedure TZPromptConfirmForm.FormShow(Sender: TObject);
var
  P: TPromptPalette;
begin
  P := PromptPalette(False);
  Color := P.Surface;
  LblMsg.Caption := MsgText;
  LblMsg.Font.Color := P.Text;
  BtnOk.Caption := OkCaption;
  if DangerAction then
    StyleButton(BtnOk, P, False, True)
  else
    StyleButton(BtnOk, P, True);
  StyleButton(BtnCancel, P);
  BtnOk.Font.Style := [fsBold];
end;

procedure TZPromptConfirmForm.BtnOkClick(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TZPromptConfirmForm.BtnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

end.