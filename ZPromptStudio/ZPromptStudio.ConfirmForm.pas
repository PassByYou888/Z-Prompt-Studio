unit ZPromptStudio.ConfirmForm;

{ 通用确认对话框：界面与按钮均为中文（确定 / 取消），
  用来替代 LCL MessageDlg 在中文界面里显示英文 Yes/No 按钮的问题。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, LCLType,
  ZPromptStudio.Theme, ZPromptStudio.UiKit;

type
  TZPromptConfirmForm = class(TForm)
    Header: TZPromptDialogHeader;
    LblMsg: TLabel;
    BtnOk: TZPromptButton;
    BtnCancel: TZPromptButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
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
  P := GPromptPalette;
  Color := P.Bg;
  Header.Title := Caption;
  Header.Badge := 'CONFIRM';
  if DangerAction then
  begin
    Header.Glyph := 'trash';
    Header.Subtitle := '此操作无法撤销，请再次确认';
    BtnOk.Kind := pbkDanger;
    BtnOk.Glyph := 'trash';
  end
  else
  begin
    Header.Glyph := 'bolt';
    Header.Subtitle := '请确认是否继续';
    BtnOk.Kind := pbkPrimary;
    BtnOk.Glyph := 'check';
  end;
  Header.Invalidate;
  LblMsg.Caption := MsgText;
  LblMsg.Font.Color := P.Text;
  BtnOk.Caption := OkCaption;
  BtnOk.Invalidate;
  RefreshPromptTree(Self);
  BtnOk.SetFocus;
end;

procedure TZPromptConfirmForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    ModalResult := mrCancel;
    Key := 0;
  end;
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