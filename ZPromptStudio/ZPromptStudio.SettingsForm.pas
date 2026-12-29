unit ZPromptStudio.SettingsForm;

{ Z-Prompt Studio 设置对话框：服务地址、聚焦投递开关、模板管理、清空全部提示词。
  界面沿用 Z 系 Flux Workbench 风格：渐变图标头 + 圆角卡片 + 扁平按钮。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  ZPrompt.Core, ZPrompt.Store, ZPrompt.Settings, ZPrompt.ASR, ZPrompt.Polish,
  ZPromptStudio.Theme, ZPromptStudio.UiKit;

type
  TZPromptSettingsForm = class(TForm)
    Header: TZPromptDialogHeader;
    PanelFooter: TPanel;
    DividerFoot: TZPromptDivider;
    LblFooterHint: TLabel;
    BtnSave: TZPromptButton;
    BtnCancel: TZPromptButton;
    PanelBody: TPanel;
    CardService: TZPromptCard;
    LblService: TLabel;
    LblAsr: TLabel;
    CardEditAsr: TZPromptCard;
    EditAsr: TEdit;
    BtnTestAsr: TZPromptButton;
    LblAsrState: TLabel;
    LblLlm: TLabel;
    CardEditLlm: TZPromptCard;
    EditLlm: TEdit;
    LblLlmHint: TLabel;
    LblModel: TLabel;
    CardEditModel: TZPromptCard;
    EditModel: TEdit;
    ChkRoute: TCheckBox;
    CardTemplates: TZPromptCard;
    LblTplTitle: TLabel;
    CardTplList: TZPromptCard;
    ListBoxTemplates: TListBox;
    CardTplName: TZPromptCard;
    EditTplName: TEdit;
    CardTplBody: TZPromptCard;
    MemoTplBody: TMemo;
    BtnTplAdd: TZPromptButton;
    BtnTplSave: TZPromptButton;
    BtnTplDelete: TZPromptButton;
    LblTplHint: TLabel;
    CardData: TZPromptCard;
    LblData: TLabel;
    BtnClearAll: TZPromptButton;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure BtnTestAsrClick(Sender: TObject);
    procedure BtnSaveClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
    procedure BtnTplAddClick(Sender: TObject);
    procedure BtnTplSaveClick(Sender: TObject);
    procedure BtnTplDeleteClick(Sender: TObject);
    procedure ListBoxTemplatesClick(Sender: TObject);
    procedure BtnClearAllClick(Sender: TObject);
  private
    FStore: TPromptStore;
    FSettings: TPromptSettings;
    FTemplateIds: array of Integer;
    FBuiltinFlags: array of Boolean;
    FLoading: Boolean;
    procedure LoadTemplates(ASelectIndex: Integer);
    procedure ApplyTheme;
  public
    property Store: TPromptStore read FStore write FStore;
    property Settings: TPromptSettings read FSettings write FSettings;
  end;

implementation

{$R *.lfm}

procedure TZPromptSettingsForm.FormCreate(Sender: TObject);
begin
  FLoading := False;
end;

procedure TZPromptSettingsForm.ApplyTheme;
var
  P: TPromptPalette;
begin
  SetPromptTheme((FSettings <> nil) and (FSettings.Theme = 'dark'));
  P := GPromptPalette;
  Color := P.Bg;
  PanelFooter.Color := P.Surface;
  PanelBody.Color := P.Bg;
  CardService.Color := P.Bg;
  CardTemplates.Color := P.Bg;
  CardData.Color := P.Bg;
  CardEditAsr.Color := P.Surface;
  CardEditLlm.Color := P.Surface;
  CardEditModel.Color := P.Surface;
  CardTplName.Color := P.Surface;
  CardTplList.Color := P.Surface;
  CardTplBody.Color := P.Surface;

  LblService.Font.Color := P.Text;
  LblTplTitle.Font.Color := P.Text;
  LblAsr.Font.Color := P.Text2;
  LblLlm.Font.Color := P.Text2;
  LblModel.Font.Color := P.Text2;
  LblLlmHint.Font.Color := P.Muted;
  LblTplHint.Font.Color := P.Muted;
  LblFooterHint.Font.Color := P.Muted;
  LblData.Font.Color := P.Text2;
  LblAsrState.Font.Color := P.Muted;
  ChkRoute.Font.Color := P.Text;

  StyleEdit(EditAsr, P);
  StyleEdit(EditLlm, P);
  StyleEdit(EditModel, P);
  StyleEdit(EditTplName, P);
  StyleMemo(MemoTplBody, P);
  ListBoxTemplates.Color := P.Surface;
  ListBoxTemplates.Font.Color := P.Text;
  ListBoxTemplates.Font.Name := 'Microsoft YaHei UI';
  ListBoxTemplates.Font.Height := -13;
  RefreshPromptTree(Self);
end;

procedure TZPromptSettingsForm.FormShow(Sender: TObject);
begin
  if (FStore = nil) or (FSettings = nil) then
    Exit;
  FLoading := True;
  try
    EditAsr.Text := FSettings.ASRUrl;
    EditLlm.Text := FSettings.LLMUrl;
    EditModel.Text := FSettings.LLMModel;
    ChkRoute.Checked := FSettings.EnableRoute;
    LblData.Caption := '数据保存在 data 文件夹（' + IntToStr(FStore.CountPrompts) + ' 条提示词，本地优先，默认不上传）';
    LblAsrState.Caption := '状态：未检测';
    LoadTemplates(0);
  finally
    FLoading := False;
  end;
  ApplyTheme;
end;

procedure TZPromptSettingsForm.LoadTemplates(ASelectIndex: Integer);
var
  Tpls: TPromptTemplateArray;
  I: Integer;
begin
  ListBoxTemplates.Items.BeginUpdate;
  try
    ListBoxTemplates.Items.Clear;
    FStore.ListTemplates(Tpls);
    SetLength(FTemplateIds, Length(Tpls));
    SetLength(FBuiltinFlags, Length(Tpls));
    for I := 0 to High(Tpls) do
    begin
      FTemplateIds[I] := Tpls[I].Id;
      FBuiltinFlags[I] := Tpls[I].Builtin;
      if Tpls[I].Builtin then
        ListBoxTemplates.Items.Add(Tpls[I].Name + '（内置）')
      else
        ListBoxTemplates.Items.Add(Tpls[I].Name);
    end;
  finally
    ListBoxTemplates.Items.EndUpdate;
  end;
  if ListBoxTemplates.Items.Count > 0 then
  begin
    if (ASelectIndex < 0) or (ASelectIndex >= ListBoxTemplates.Items.Count) then
      ASelectIndex := 0;
    ListBoxTemplates.ItemIndex := ASelectIndex;
    ListBoxTemplatesClick(nil);
  end
  else
  begin
    EditTplName.Text := '';
    MemoTplBody.Text := '';
  end;
end;

procedure TZPromptSettingsForm.ListBoxTemplatesClick(Sender: TObject);
var
  I: Integer;
  Tpls: TPromptTemplateArray;
begin
  I := ListBoxTemplates.ItemIndex;
  if I < 0 then
    Exit;
  FStore.ListTemplates(Tpls);
  if I <= High(Tpls) then
  begin
    EditTplName.Text := Tpls[I].Name;
    MemoTplBody.Text := Tpls[I].Body;
  end;
end;

procedure TZPromptSettingsForm.BtnTestAsrClick(Sender: TObject);
var
  Info: string;
  P: TPromptPalette;
begin
  P := GPromptPalette;
  LblAsrState.Caption := '状态：正在连接…';
  Application.ProcessMessages;
  if ASRHealth(EditAsr.Text, 3000, Info) then
  begin
    LblAsrState.Caption := '状态：' + Info;
    LblAsrState.Font.Color := P.Success;
  end
  else
  begin
    LblAsrState.Caption := '状态：未连接（' + Info + '）';
    LblAsrState.Font.Color := P.Warning;
  end;
end;

procedure TZPromptSettingsForm.BtnSaveClick(Sender: TObject);
begin
  if Trim(EditAsr.Text) = '' then
  begin
    ShowMessage('zASR-Studio 地址不能为空。可以保留默认地址，暂不使用听写。');
    EditAsr.SetFocus;
    Exit;
  end;
  FSettings.ASRUrl := Trim(EditAsr.Text);
  FSettings.LLMUrl := Trim(EditLlm.Text);
  FSettings.LLMModel := Trim(EditModel.Text);
  FSettings.EnableRoute := ChkRoute.Checked;
  try
    FSettings.Save;
  except
    on E: Exception do
    begin
      ShowMessage('保存设置失败：' + E.Message);
      Exit;
    end;
  end;
  ModalResult := mrOk;
end;

procedure TZPromptSettingsForm.BtnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TZPromptSettingsForm.BtnTplAddClick(Sender: TObject);
var
  NewId, I: Integer;
begin
  if Trim(EditTplName.Text) = '' then
  begin
    ShowMessage('请先填写模板名称。');
    EditTplName.SetFocus;
    Exit;
  end;
  try
    NewId := FStore.AddTemplate(Trim(EditTplName.Text), MemoTplBody.Text);
  except
    on E: Exception do
    begin
      ShowMessage('新增模板失败：' + E.Message);
      Exit;
    end;
  end;
  for I := 0 to ListBoxTemplates.Items.Count - 1 do
    if FTemplateIds[I] = NewId then
    begin
      LoadTemplates(I);
      Break;
    end;
  ShowMessage('已新增模板：' + Trim(EditTplName.Text));
end;

procedure TZPromptSettingsForm.BtnTplSaveClick(Sender: TObject);
var
  I: Integer;
begin
  I := ListBoxTemplates.ItemIndex;
  if I < 0 then
  begin
    ShowMessage('请先在左侧选择一个模板。');
    Exit;
  end;
  if Trim(EditTplName.Text) = '' then
  begin
    ShowMessage('模板名称不能为空。');
    Exit;
  end;
  try
    FStore.SaveTemplate(FTemplateIds[I], Trim(EditTplName.Text), MemoTplBody.Text);
  except
    on E: Exception do
    begin
      ShowMessage('保存模板失败：' + E.Message);
      Exit;
    end;
  end;
  LoadTemplates(I);
  ShowMessage('模板已保存。');
end;

procedure TZPromptSettingsForm.BtnTplDeleteClick(Sender: TObject);
var
  I: Integer;
begin
  I := ListBoxTemplates.ItemIndex;
  if I < 0 then
  begin
    ShowMessage('请先在左侧选择一个模板。');
    Exit;
  end;
  if FBuiltinFlags[I] then
  begin
    ShowMessage('内置模板不可删除。可以新增自己的模板。');
    Exit;
  end;
  if MessageDlg('删除模板', '确定删除模板“' + ListBoxTemplates.Items[I] + '”吗？', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  FStore.DeleteTemplate(FTemplateIds[I]);
  LoadTemplates(0);
end;

procedure TZPromptSettingsForm.BtnClearAllClick(Sender: TObject);
begin
  if MessageDlg('清空全部提示词',
    '确定清空本地提示词库吗？该操作不可恢复，建议先导出 JSON 备份。', mtWarning, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  FStore.ClearPrompts;
  LblData.Caption := '数据保存在 data 文件夹（0 条提示词，本地优先，默认不上传）';
  ShowMessage('已清空全部提示词。');
end;

end.