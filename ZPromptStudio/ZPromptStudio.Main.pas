unit ZPromptStudio.Main;

{ Z-Prompt Studio 主窗口：
  - 左侧提示词库列表（搜索 / 标签筛选 / 只看收藏）
  - 右侧标题、标签、正文编辑，润色 4 模板（精简 / 结构化 / 角色设定 / 转英文）对比与恢复原文
  - 三种记录入口：抓取剪贴板、语音听写（调 zASR-Studio）、手动输入
  - 复制 / 回填（可选，默认关闭）/ 变量占位符生成 / 导入导出 JSON
  - 浅色 / 深色主题，本地 SQLite，默认不上传。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, StrUtils, Types, Forms, Controls, Graphics, Dialogs, StdCtrls,
  ExtCtrls, Grids, Clipbrd, ComCtrls, Menus, LCLType, LMessages, Math,
  ZPrompt.Core, ZPrompt.Store, ZPrompt.Settings, ZPrompt.Polish, ZPrompt.ASR,
  ZPrompt.Capture, ZPromptStudio.Theme, ZPromptStudio.Render, ZPromptStudio.UiKit,
  ZPromptStudio.SettingsForm, ZPromptStudio.VarsForm, ZPromptStudio.ConfirmForm
  {$IFDEF MSWINDOWS}, Windows{$ENDIF};

type
  TZPromptStudioForm = class(TForm)
    Rail: TZPromptRail;
    PanelRight: TPanel;
    PanelTop: TPanel;
    LogoTile: TZPromptLogoTile;
    LblBrand: TLabel;
    LblSub: TLabel;
    CardSearch: TZPromptCard;
    GlyphSearch: TZPromptGlyph;
    EditSearch: TEdit;
    ComboTag: TComboBox;
    BtnClip: TZPromptButton;
    BtnVoice: TZPromptButton;
    BtnTheme: TZPromptButton;
    BtnSettings: TZPromptButton;
    BtnExport: TZPromptButton;
    BtnImport: TZPromptButton;
    PanelStatus: TPanel;
    LblStatus: TLabel;
    LblAsr: TLabel;
    PanelMain: TPanel;
    PanelList: TZPromptCard;
    LblListTitle: TLabel;
    PillCount: TZPromptPill;
    ChkFav: TCheckBox;
    BtnNew: TZPromptButton;
    DividerList: TZPromptDivider;
    GridPrompts: TZPromptList;
    Splitter: TSplitter;
    PanelDetail: TZPromptCard;
    PanelMeta: TPanel;
    LblMeta: TLabel;
    LblActionsHint: TLabel;
    CardTitle: TZPromptCard;
    EditTitle: TEdit;
    CardTags: TZPromptCard;
    EditTags: TEdit;
    LblTagsHint: TLabel;
    BtnSave: TZPromptButton;
    BtnFavorite: TZPromptButton;
    BtnCopy: TZPromptButton;
    BtnRoute: TZPromptButton;
    BtnVariables: TZPromptButton;
    BtnDelete: TZPromptButton;
    PanelPolish: TPanel;
    DividerPolish: TZPromptDivider;
    LblPolishTitle: TLabel;
    LblPolishStatus: TLabel;
    LblStyle: TLabel;
    ComboStyle: TComboBox;
    BtnPolish: TZPromptButton;
    BtnApplyPolish: TZPromptButton;
    BtnRestore: TZPromptButton;
    CardPolishBody: TZPromptCard;
    MemoPolish: TMemo;
    PanelBody: TPanel;
    LblBody: TLabel;
    CardBody: TZPromptCard;
    MemoBody: TMemo;
    OpenDialogImport: TOpenDialog;
    SaveDialogExport: TSaveDialog;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormShow(Sender: TObject);
    procedure RailClick(Sender: TObject);
    procedure BtnThemeClick(Sender: TObject);
    procedure BtnSettingsClick(Sender: TObject);
    procedure BtnExportClick(Sender: TObject);
    procedure BtnImportClick(Sender: TObject);
    procedure EditSearchChange(Sender: TObject);
    procedure ComboTagChange(Sender: TObject);
    procedure ChkFavChange(Sender: TObject);
    procedure BtnNewClick(Sender: TObject);
    procedure BtnClipClick(Sender: TObject);
    procedure BtnVoiceClick(Sender: TObject);
    procedure GridPromptsClick(Sender: TObject);
    procedure BtnSaveClick(Sender: TObject);
    procedure BtnFavoriteClick(Sender: TObject);
    procedure BtnCopyClick(Sender: TObject);
    procedure BtnRouteClick(Sender: TObject);
    procedure BtnVariablesClick(Sender: TObject);
    procedure BtnDeleteClick(Sender: TObject);
    procedure BtnPolishClick(Sender: TObject);
    procedure BtnApplyPolishClick(Sender: TObject);
    procedure BtnRestoreClick(Sender: TObject);
  private
    FStore: TPromptStore;
    FSettings: TPromptSettings;
    FItems: TPromptArray;
    FRowIds: array of Integer;
    FCurrentId: Integer;
    FCurrentSource: string;
    FOriginalBody: string;
    FPolishedText: string;
    FLoading: Boolean;
    FShown: Boolean;
    FShotFile: string;
    FShotDialog: string;
    FSmokeFile: string;
    FTimer: TTimer;
    FTrayIcon: TTrayIcon;
    FTrayMenu: TPopupMenu;
    procedure DoStartupCheck;
    procedure SetupTray;
    procedure TrayShowClick(Sender: TObject);
    procedure TrayVoiceClick(Sender: TObject);
    procedure TrayExitClick(Sender: TObject);
    procedure TimerTick(Sender: TObject);
    procedure RunSmoke;
    procedure HandleAppException(Sender: TObject; E: Exception);
    procedure ApplyTheme;
    procedure RefreshTags;
    procedure LoadList(ASelectId: Integer);
    procedure SelectPrompt(ASelectId: Integer);
    procedure ClearEditor;
    procedure UpdateStatus(const S: string);
    function CurrentStyle: string;
    procedure DoPolish;
    procedure RunDemoState;
    procedure CloseForShot;
    function GetCurrentBodyForUse: string;
    {$IFDEF MSWINDOWS}
    procedure WndProc(var TheMessage: TLMessage); override;
    {$ENDIF}
  public
  end;

var
  MainForm: TZPromptStudioForm;

implementation

{$R *.lfm}

function SourceLabel(const S: string): string;
begin
  if S = 'clipboard' then
    Result := '剪贴板'
  else if S = 'voice' then
    Result := '语音听写'
  else if S = 'import' then
    Result := '导入'
  else if S = 'manual' then
    Result := '手动输入'
  else
    Result := S;
end;

procedure TZPromptStudioForm.FormCreate(Sender: TObject);
var
  I: Integer;
  Arg, ThemeArg: string;
begin
  FLoading := True;
  FShown := False;
  FCurrentId := 0;
  FCurrentSource := 'manual';
  FOriginalBody := '';
  FPolishedText := '';
  FShotFile := '';
  FShotDialog := '';
  FSmokeFile := '';
  ThemeArg := '';

  for I := 1 to ParamCount do
  begin
    Arg := ParamStr(I);
    if Copy(Arg, 1, 7) = '--data=' then
      GDataDirOverride := Copy(Arg, 8, MaxInt)
    else if Copy(Arg, 1, 7) = '--shot=' then
      FShotFile := Copy(Arg, 8, MaxInt)
    else if Copy(Arg, 1, 14) = '--shot-dialog=' then
      FShotDialog := Copy(Arg, 15, MaxInt)
    else if Copy(Arg, 1, 8) = '--smoke=' then
      FSmokeFile := Copy(Arg, 9, MaxInt)
    else if Copy(Arg, 1, 8) = '--theme=' then
      ThemeArg := Copy(Arg, 9, 20);
  end;

  FSettings := TPromptSettings.Create;
  FSettings.Load;
  if (ThemeArg = 'dark') or (ThemeArg = 'light') then
    FSettings.Theme := ThemeArg;

  FStore := TPromptStore.Create(DataFilePath('prompts.db'));
  FStore.Open;

  ComboStyle.ItemIndex := 0;
  GridPrompts.Row := 0;
  GridPrompts.ClearRows;

  SetupTray;

  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 450;
  FTimer.OnTimer := @TimerTick;
  if (FShotFile <> '') or (FSmokeFile <> '') then
    FTimer.Enabled := True;

  FLoading := False;
end;

procedure TZPromptStudioForm.FormDestroy(Sender: TObject);
begin
  {$IFDEF MSWINDOWS}
  if HandleAllocated then
    UnregisterHotKey(Handle, 1);
  {$ENDIF}
  if FTrayIcon <> nil then
    FTrayIcon.Visible := False;
  FStore.Free;
  FSettings.Free;
end;

procedure TZPromptStudioForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := True;
end;

procedure TZPromptStudioForm.SetupTray;
var
  MI: TMenuItem;
begin
  FTrayMenu := TPopupMenu.Create(Self);
  MI := TMenuItem.Create(FTrayMenu);
  MI.Caption := '显示主窗口';
  MI.OnClick := @TrayShowClick;
  FTrayMenu.Items.Add(MI);
  MI := TMenuItem.Create(FTrayMenu);
  MI.Caption := '开始听写';
  MI.OnClick := @TrayVoiceClick;
  FTrayMenu.Items.Add(MI);
  MI := TMenuItem.Create(FTrayMenu);
  MI.Caption := '-';
  FTrayMenu.Items.Add(MI);
  MI := TMenuItem.Create(FTrayMenu);
  MI.Caption := '退出';
  MI.OnClick := @TrayExitClick;
  FTrayMenu.Items.Add(MI);
  try
    FTrayIcon := TTrayIcon.Create(Self);
    FTrayIcon.Icon := Application.Icon;
    if (FTrayIcon.Icon = nil) or (FTrayIcon.Icon.Handle = 0) then
    begin
      {$IFDEF MSWINDOWS}
      FTrayIcon.Icon.Handle := LoadIcon(0, IDI_APPLICATION);
      {$ENDIF}
    end;
    FTrayIcon.PopUpMenu := FTrayMenu;
    FTrayIcon.Hint := 'Z-Prompt Studio';
    FTrayIcon.OnClick := @TrayShowClick;
    FTrayIcon.Visible := True;
  except
    FTrayIcon := nil;
  end;
end;

procedure TZPromptStudioForm.TrayShowClick(Sender: TObject);
begin
  Show;
  if WindowState = wsMinimized then
    WindowState := wsNormal;
  BringToFront;
  Application.ProcessMessages;
end;

procedure TZPromptStudioForm.TrayVoiceClick(Sender: TObject);
begin
  TrayShowClick(Sender);
  BtnVoiceClick(Sender);
end;

procedure TZPromptStudioForm.TrayExitClick(Sender: TObject);
begin
  Close;
end;

{$IFDEF MSWINDOWS}
procedure TZPromptStudioForm.WndProc(var TheMessage: TLMessage);
begin
  if TheMessage.msg = WM_HOTKEY then
  begin
    TrayShowClick(Self);
    Exit;
  end;
  inherited WndProc(TheMessage);
end;
{$ENDIF}

procedure TZPromptStudioForm.FormShow(Sender: TObject);
begin
  if FShown then
    Exit;
  FShown := True;
  {$IFDEF MSWINDOWS}
  RegisterHotKey(Handle, 1, MOD_CONTROL or MOD_ALT, Ord('P'));
  {$ENDIF}
  ApplyTheme;
  RefreshTags;
  LoadList(0);
  DoStartupCheck;
  UpdateStatus('就绪 · 数据保存在本地 data 文件夹（默认不上传）');
end;

procedure TZPromptStudioForm.DoStartupCheck;
var
  Info: string;
  P: TPromptPalette;
begin
  P := PromptPalette(FSettings.Theme = 'dark');
  if ASRHealth(FSettings.ASRUrl, 1200, Info) then
  begin
    LblAsr.Caption := '听写服务：已连接';
    LblAsr.Font.Color := P.Success;
  end
  else
  begin
    LblAsr.Caption := '听写服务：未检测到（仅文本可用）';
    LblAsr.Font.Color := P.Muted;
  end;
end;

procedure TZPromptStudioForm.HandleAppException(Sender: TObject; E: Exception);
var
  TF: TextFile;
  Msg: string;
begin
  Msg := 'EXCEPTION ' + E.ClassName + ': ' + E.Message + LineEnding;
  try
    AssignFile(TF, DataFilePath('last_error.txt'));
    Rewrite(TF);
    try
      Write(TF, Msg);
      DumpExceptionBackTrace(TF);
    finally
      CloseFile(TF);
    end;
  except
  end;
  if Trim(FSmokeFile) = '' then
    ShowMessage('发生错误：' + E.Message);
end;

procedure TZPromptStudioForm.ApplyTheme;
var
  P: TPromptPalette;
begin
  SetPromptTheme(FSettings.Theme = 'dark');
  P := GPromptPalette;
  Color := P.Bg;

  PanelRight.Color := P.Bg;
  PanelTop.Color := P.HeaderBg;
  PanelStatus.Color := P.Surface;

  LblBrand.Font.Color := P.Text;
  LblSub.Font.Color := P.Muted;
  LblListTitle.Font.Color := P.Text;
  LblMeta.Font.Color := P.Muted;
  LblActionsHint.Font.Color := P.Muted;
  LblTagsHint.Font.Color := P.Muted;
  LblPolishTitle.Font.Color := P.Text;
  LblStyle.Font.Color := P.Text2;
  LblPolishStatus.Font.Color := P.Muted;
  LblBody.Font.Color := P.Text2;
  ChkFav.Font.Color := P.Text;
  LblStatus.Font.Color := P.Text2;
  LblStatus.Font.Name := 'Microsoft YaHei UI';
  LblStatus.Font.Height := -12;

  { 卡片：Color 为圆角外的父背景色，圆角内填色由 Role 决定 }
  CardSearch.Color := P.HeaderBg;
  PanelMain.Color := P.Bg;
  PanelList.Color := P.Bg;
  PanelDetail.Color := P.Bg;
  PanelMeta.Color := P.Surface;
  PanelPolish.Color := P.Surface;
  PanelBody.Color := P.Surface;
  CardTitle.Color := P.Surface;
  CardTags.Color := P.Surface;
  CardBody.Color := P.Surface;
  CardPolishBody.Color := P.Surface;

  StyleEdit(EditSearch, P);
  StyleEdit(EditTitle, P);
  StyleEdit(EditTags, P);
  StyleMemo(MemoBody, P);
  StyleMemo(MemoPolish, P, True);
  StyleCombo(ComboTag, P);
  StyleCombo(ComboStyle, P);
  Splitter.Color := P.Bg;

  if FSettings.Theme = 'dark' then
    BtnTheme.Hint := '切换到浅色主题'
  else
    BtnTheme.Hint := '切换到深色主题';
  if ChkFav.Checked then
    Rail.ActiveIndex := 1
  else
    Rail.ActiveIndex := 0;
  RefreshPromptTree(Self);
end;

procedure TZPromptStudioForm.UpdateStatus(const S: string);
begin
  LblStatus.Caption := S;
end;

procedure TZPromptStudioForm.RefreshTags;
var
  Tags: TStringList;
  I, Sel: Integer;
  Cur: string;
begin
  Sel := ComboTag.ItemIndex;
  Cur := '';
  if (Sel > 0) and (Sel < ComboTag.Items.Count) then
    Cur := ComboTag.Items[Sel];
  ComboTag.Items.Clear;
  ComboTag.Items.Add('全部标签');
  Tags := FStore.ListTags;
  try
    for I := 0 to Tags.Count - 1 do
      ComboTag.Items.Add(Tags[I]);
  finally
    Tags.Free;
  end;
  ComboTag.ItemIndex := 0;
  if Cur <> '' then
    for I := 0 to ComboTag.Items.Count - 1 do
      if ComboTag.Items[I] = Cur then
      begin
        ComboTag.ItemIndex := I;
        Break;
      end;
  if ComboTag.ItemIndex < 0 then
    ComboTag.ItemIndex := 0;
end;

function TZPromptStudioForm.CurrentStyle: string;
begin
  if ComboStyle.ItemIndex < 0 then
    Result := STYLE_SIMPLIFY
  else
    Result := StyleFromDisplayName(ComboStyle.Items[ComboStyle.ItemIndex]);
end;

procedure TZPromptStudioForm.LoadList(ASelectId: Integer);
var
  I, SelRow: Integer;
  TagFilter: string;
begin
  FLoading := True;
  try
    TagFilter := '';
    if ComboTag.ItemIndex > 0 then
      TagFilter := ComboTag.Items[ComboTag.ItemIndex];
    FStore.ListPrompts(EditSearch.Text, TagFilter, ChkFav.Checked, FItems);
    GridPrompts.ClearRows;
    for I := 0 to High(FItems) do
      GridPrompts.AddRow(FItems[I].Title, FItems[I].Tags, FItems[I].UseCount, FItems[I].Favorite);
    PillCount.Caption := IntToStr(Length(FItems));
    SetLength(FRowIds, Length(FItems));
    for I := 0 to Length(FRowIds) - 1 do
      FRowIds[I] := FItems[I].Id;
    SelRow := -1;
    if ASelectId > 0 then
      for I := 0 to High(FRowIds) do
        if FRowIds[I] = ASelectId then
        begin
          SelRow := I + 1;
          Break;
        end;
    if (SelRow < 0) and (Length(FItems) > 0) then
      SelRow := 1;
    if SelRow > 0 then
    begin
      GridPrompts.Row := SelRow;
      SelectPrompt(FRowIds[SelRow - 1]);
    end
    else
      ClearEditor;
  finally
    FLoading := False;
  end;
end;

procedure TZPromptStudioForm.ClearEditor;
begin
  FCurrentId := 0;
  FCurrentSource := 'manual';
  FOriginalBody := '';
  FPolishedText := '';
  EditTitle.Text := '';
  EditTags.Text := '';
  MemoBody.Text := '';
  MemoPolish.Text := '';
  LblMeta.Caption := '新建提示词（尚未保存）';
  LblPolishStatus.Caption := '选择一个模板后点击“润色”';
  BtnFavorite.Caption := '收藏';
end;

procedure TZPromptStudioForm.SelectPrompt(ASelectId: Integer);
var
  P: TPromptItem;
begin
  if not FStore.GetPrompt(ASelectId, P) then
  begin
    ClearEditor;
    Exit;
  end;
  FCurrentId := P.Id;
  FCurrentSource := P.Source;
  EditTitle.Text := P.Title;
  EditTags.Text := P.Tags;
  MemoBody.Text := P.Body;
  FOriginalBody := P.Body;
  FPolishedText := '';
  MemoPolish.Text := '';
  LblMeta.Caption := Format('来源：%s · 使用 %d 次 · 更新 %s', [SourceLabel(P.Source), P.UseCount, StringReplace(Copy(P.UpdatedAt, 1, 16), 'T', ' ', [])]);
  if P.Favorite then
    BtnFavorite.Caption := '取消收藏'
  else
    BtnFavorite.Caption := '收藏';
  LblPolishStatus.Caption := '选择一个模板后点击“润色”';
end;

procedure TZPromptStudioForm.GridPromptsClick(Sender: TObject);
var
  Row: Integer;
begin
  if FLoading then
    Exit;
  Row := GridPrompts.Row;
  if (Row >= 1) and (Row <= Length(FRowIds)) and (FRowIds[Row - 1] > 0) then
  begin
    SelectPrompt(FRowIds[Row - 1]);
    UpdateStatus('已打开：' + EditTitle.Text);
  end;
end;

procedure TZPromptStudioForm.RailClick(Sender: TObject);
begin
  case Rail.LastHit of
    0:
      begin
        FLoading := True;
        EditSearch.Text := '';
        ComboTag.ItemIndex := 0;
        ChkFav.Checked := False;
        FLoading := False;
        ApplyTheme;
        LoadList(FCurrentId);
        UpdateStatus('已显示全部提示词');
      end;
    1:
      begin
        ChkFav.Checked := not ChkFav.Checked;
        if ChkFav.Checked then
          UpdateStatus('只看收藏')
        else
          UpdateStatus('已取消只看收藏');
      end;
    2: BtnSettingsClick(Sender);
    3: BtnThemeClick(Sender);
  end;
end;

procedure TZPromptStudioForm.EditSearchChange(Sender: TObject);
begin
  if not FLoading then
    LoadList(FCurrentId);
end;

procedure TZPromptStudioForm.ComboTagChange(Sender: TObject);
begin
  if not FLoading then
    LoadList(FCurrentId);
end;

procedure TZPromptStudioForm.ChkFavChange(Sender: TObject);
begin
  if FLoading then
    Exit;
  if ChkFav.Checked then
    Rail.ActiveIndex := 1
  else
    Rail.ActiveIndex := 0;
  LoadList(FCurrentId);
end;

procedure TZPromptStudioForm.BtnNewClick(Sender: TObject);
begin
  GridPrompts.Row := 0;
  ClearEditor;
  EditTitle.SetFocus;
  UpdateStatus('新建提示词：填写标题与正文后点击“保存”');
end;

procedure TZPromptStudioForm.BtnClipClick(Sender: TObject);
var
  S: string;
begin
  S := '';
  try
    if Clipboard.HasFormat(CF_TEXT) then
      S := Clipboard.AsText;
  except
    S := '';
  end;
  if Trim(S) = '' then
  begin
    ShowMessage('剪贴板里没有文本。请先复制一段提示词，再点击“抓取剪贴板”。');
    UpdateStatus('剪贴板为空');
    Exit;
  end;
  MemoBody.Text := S;
  if FCurrentId = 0 then
    FCurrentSource := 'clipboard';
  if Trim(EditTitle.Text) = '' then
  begin
    EditTitle.Text := Trim(S);
    if Length(EditTitle.Text) > 20 then
      EditTitle.Text := Utf8Truncate(EditTitle.Text, 20);
  end;
  UpdateStatus('已抓取剪贴板文本（来源：剪贴板），可先润色再保存');
end;

procedure TZPromptStudioForm.BtnVoiceClick(Sender: TObject);
var
  Info, TransText, Err: string;
  Dlg: TOpenDialog;
  P: TPromptPalette;
begin
  P := PromptPalette(FSettings.Theme = 'dark');
  if not ASRHealth(FSettings.ASRUrl, 1500, Info) then
  begin
    LblAsr.Caption := '听写服务：未连接（仅文本可用）';
    LblAsr.Font.Color := P.Muted;
    ShowMessage('听写服务未连接：' + Info + #10 +
      '请在“设置”里确认 zASR-Studio 地址并启动服务；服务未启动时仍可直接粘贴文本使用。');
    UpdateStatus('语音听写不可用：zASR-Studio 未连接（已降级为文本）');
    Exit;
  end;
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Title := '选择要听写的音频文件（wav / mp3 / m4a 等）';
    Dlg.Filter := '音频文件|*.wav;*.mp3;*.m4a;*.flac;*.ogg|所有文件|*.*';
    if not Dlg.Execute then
    begin
      UpdateStatus('已取消语音听写');
      Exit;
    end;
    UpdateStatus('正在听写，请稍候…');
    Application.ProcessMessages;
    if ASRTranscribePath(FSettings.ASRUrl, Dlg.FileName, 'zh', FSettings.ASRTimeoutMs, TransText, Err) then
    begin
      MemoBody.Text := TransText;
      if FCurrentId = 0 then
        FCurrentSource := 'voice';
      if Trim(EditTitle.Text) = '' then
      begin
        EditTitle.Text := TransText;
        if Length(EditTitle.Text) > 20 then
          EditTitle.Text := Utf8Truncate(EditTitle.Text, 20);
      end;
      UpdateStatus('听写完成，文本已填入正文（来源：语音）');
    end
    else
    begin
      ShowMessage('听写失败：' + Err + #10 + '可以改用剪贴板或手动粘贴文本。');
      UpdateStatus('听写失败：' + Err);
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TZPromptStudioForm.DoPolish;
var
  InputText, OutS: string;
  LLMOut, LLMErr: string;
  Style: string;
begin
  InputText := Trim(MemoBody.Text);
  if InputText = '' then
  begin
    ShowMessage('正文为空，请先输入或抓取一段提示词。');
    UpdateStatus('润色取消：正文为空');
    Exit;
  end;
  Style := CurrentStyle;
  UpdateStatus('正在润色（' + StyleDisplayName(Style) + '）…');
  Application.ProcessMessages;
  OutS := RulePolish(Style, InputText);
  LblPolishStatus.Caption := '规则润色完成：' + StyleDisplayName(Style);
  if (Trim(FSettings.LLMUrl) <> '') then
  begin
    if CallLLM(FSettings.LLMUrl, FSettings.LLMModel,
      '请按「' + StyleDisplayName(Style) + '」风格改写下面的提示词，只输出改写后的正文：' + #10 + InputText,
      20000, LLMOut, LLMErr) then
    begin
      OutS := LLMOut;
      LblPolishStatus.Caption := 'LLM 润色完成：' + StyleDisplayName(Style);
    end
    else
      LblPolishStatus.Caption := 'LLM 不可用，已回退规则润色（' + Copy(LLMErr, 1, 40) + '）';
  end;
  MemoPolish.Text := OutS;
  FPolishedText := OutS;
  UpdateStatus('润色完成：' + StyleDisplayName(Style) + '（原文已保留，可点“恢复原文”）');
end;

procedure TZPromptStudioForm.BtnPolishClick(Sender: TObject);
begin
  DoPolish;
end;

procedure TZPromptStudioForm.BtnApplyPolishClick(Sender: TObject);
begin
  if Trim(FPolishedText) = '' then
  begin
    ShowMessage('还没有润色结果。请先点击“润色”。');
    Exit;
  end;
  MemoBody.Text := FPolishedText;
  UpdateStatus('已将润色结果写入正文（可点“恢复原文”撤回）');
end;

procedure TZPromptStudioForm.BtnRestoreClick(Sender: TObject);
begin
  if FCurrentId = 0 then
  begin
    ShowMessage('当前没有已保存的原文可恢复。');
    Exit;
  end;
  MemoBody.Text := FOriginalBody;
  MemoPolish.Text := '';
  FPolishedText := '';
  UpdateStatus('已恢复原文');
end;

procedure TZPromptStudioForm.BtnSaveClick(Sender: TObject);
var
  P: TPromptItem;
  NewId: Integer;
begin
  if Trim(MemoBody.Text) = '' then
  begin
    ShowMessage('正文不能为空：请输入或抓取一段提示词再保存。');
    MemoBody.SetFocus;
    Exit;
  end;
  if Trim(EditTitle.Text) = '' then
    EditTitle.Text := Utf8Truncate(Trim(MemoBody.Text), 20);
  try
    if FCurrentId = 0 then
    begin
      NewId := FStore.AddPrompt(EditTitle.Text, MemoBody.Text, EditTags.Text, FCurrentSource);
      FCurrentId := NewId;
      UpdateStatus('已保存 #' + IntToStr(NewId) + '：' + EditTitle.Text);
    end
    else
    begin
      FStore.GetPrompt(FCurrentId, P);
      P.Title := Trim(EditTitle.Text);
      P.Body := MemoBody.Text;
      P.Tags := EditTags.Text;
      FStore.UpdatePrompt(P);
      UpdateStatus('已更新 #' + IntToStr(FCurrentId) + '：' + EditTitle.Text);
    end;
  except
    on E: Exception do
    begin
      ShowMessage('保存失败：' + E.Message);
      Exit;
    end;
  end;
  FOriginalBody := MemoBody.Text;
  RefreshTags;
  LoadList(FCurrentId);
end;

procedure TZPromptStudioForm.BtnFavoriteClick(Sender: TObject);
var
  P: TPromptItem;
begin
  if FCurrentId = 0 then
  begin
    ShowMessage('请先保存这条提示词，再收藏。');
    Exit;
  end;
  if not FStore.GetPrompt(FCurrentId, P) then
    Exit;
  FStore.SetFavorite(FCurrentId, not P.Favorite);
  if P.Favorite then
    UpdateStatus('已取消收藏')
  else
    UpdateStatus('已收藏');
  LoadList(FCurrentId);
end;

function TZPromptStudioForm.GetCurrentBodyForUse: string;
begin
  Result := MemoBody.Text;
end;

procedure TZPromptStudioForm.BtnCopyClick(Sender: TObject);
var
  S: string;
begin
  S := GetCurrentBodyForUse;
  if Trim(S) = '' then
  begin
    ShowMessage('正文为空，没有可复制的内容。');
    Exit;
  end;
  try
    Clipboard.AsText := S;
  except
    on E: Exception do
    begin
      ShowMessage('复制到剪贴板失败：' + E.Message);
      Exit;
    end;
  end;
  if FCurrentId > 0 then
  begin
    FStore.IncrementUse(FCurrentId);
    LoadList(FCurrentId);
  end;
  UpdateStatus('已复制到剪贴板（使用次数 +1）');
end;

procedure TZPromptStudioForm.BtnRouteClick(Sender: TObject);
var
  Info: string;
begin
  if not FSettings.EnableRoute then
  begin
    ShowMessage('聚焦投递默认关闭。请先在“设置”中勾选“允许聚焦投递”，再使用“回填窗口”。' + #10 +
      '也可以直接点击“复制”后到 AI 窗口粘贴。');
    Exit;
  end;
  if Trim(MemoBody.Text) = '' then
  begin
    ShowMessage('正文为空，没有可回填的内容。');
    Exit;
  end;
  UpdateStatus('正在通过 zASR-Studio 回填到当前焦点窗口…');
  Application.ProcessMessages;
  if ASRRouteText(FSettings.ASRUrl, MemoBody.Text, 8000, Info) then
  begin
    if FCurrentId > 0 then
    begin
      FStore.IncrementUse(FCurrentId);
      LoadList(FCurrentId);
    end;
    UpdateStatus(Info);
  end
  else
  begin
    ShowMessage('回填失败：' + Info + #10 + '可以改用“复制”后手动粘贴。');
    UpdateStatus('回填失败：' + Info);
  end;
end;

procedure TZPromptStudioForm.BtnVariablesClick(Sender: TObject);
var
  Vars: TStringList;
  Dlg: TZPromptVarsForm;
  Names, Values: TStringList;
  I: Integer;
begin
  Vars := ExtractVariables(MemoBody.Text);
  try
    if Vars.Count = 0 then
    begin
      ShowMessage('当前正文没有 {{变量}} 占位符。' + #10 + '示例：请把 {{原文}} 改写成 {{风格}} 风格。');
      Exit;
    end;
    Dlg := TZPromptVarsForm.Create(Self);
    try
      Dlg.TemplateBody := MemoBody.Text;
      if Dlg.ShowModal = mrOk then
      begin
        MemoBody.Text := Dlg.ResultText;
        UpdateStatus('已按变量生成最终文本（共 ' + IntToStr(Vars.Count) + ' 个变量）');
      end;
    finally
      Dlg.Free;
    end;
  finally
    Vars.Free;
  end;
end;

procedure TZPromptStudioForm.BtnDeleteClick(Sender: TObject);
begin
  if FCurrentId = 0 then
  begin
    ShowMessage('当前是未保存的新提示词，无需删除。');
    Exit;
  end;
  if not ConfirmDialog('删除提示词', '确定删除“' + EditTitle.Text + '”吗？' + LineEnding + '该操作不可恢复。', '删除', True) then
    Exit;
  FStore.DeletePrompt(FCurrentId);
  UpdateStatus('已删除：' + EditTitle.Text);
  FCurrentId := 0;
  RefreshTags;
  LoadList(0);
end;

procedure TZPromptStudioForm.BtnImportClick(Sender: TObject);
var
  Added, Skipped: Integer;
begin
  if not OpenDialogImport.Execute then
    Exit;
  if FStore.ImportJson(OpenDialogImport.FileName, Added, Skipped) then
  begin
    RefreshTags;
    LoadList(FCurrentId);
    ShowMessage(Format('导入完成：新增 %d 条，跳过重复 %d 条。', [Added, Skipped]));
    UpdateStatus(Format('导入完成：新增 %d 条，跳过 %d 条', [Added, Skipped]));
  end
  else
    ShowMessage('导入失败：文件不是有效的 Z-Prompt Studio JSON。');
end;

procedure TZPromptStudioForm.BtnExportClick(Sender: TObject);
var
  Count: Integer;
begin
  if FStore.CountPrompts = 0 then
  begin
    ShowMessage('提示词库为空，没有可导出的内容。');
    Exit;
  end;
  SaveDialogExport.FileName := 'z-prompt-studio-export.json';
  if not SaveDialogExport.Execute then
    Exit;
  try
    Count := FStore.ExportJson(SaveDialogExport.FileName);
    ShowMessage(Format('已导出 %d 条提示词（含标签与模板）到 JSON 文件。', [Count]));
    UpdateStatus(Format('已导出 %d 条提示词', [Count]));
  except
    on E: Exception do
      ShowMessage('导出失败：' + E.Message);
  end;
end;

procedure TZPromptStudioForm.BtnSettingsClick(Sender: TObject);
var
  OldASR, OldLLM, OldModel: string;
  OldRoute: Boolean;
begin
  OldASR := FSettings.ASRUrl;
  OldLLM := FSettings.LLMUrl;
  OldModel := FSettings.LLMModel;
  OldRoute := FSettings.EnableRoute;
  with TZPromptSettingsForm.Create(Self) do
  try
    Store := FStore;
    Settings := FSettings;
    if ShowModal = mrOk then
    begin
      ApplyTheme;
      RefreshTags;
      LoadList(FCurrentId);
      DoStartupCheck;
      UpdateStatus('设置已保存');
    end
    else
    begin
      { 取消：恢复原设置，避免内存里已被改动 }
      FSettings.ASRUrl := OldASR;
      FSettings.LLMUrl := OldLLM;
      FSettings.LLMModel := OldModel;
      FSettings.EnableRoute := OldRoute;
    end;
  finally
    Free;
  end;
end;

procedure TZPromptStudioForm.BtnThemeClick(Sender: TObject);
begin
  if FSettings.Theme = 'dark' then
    FSettings.Theme := 'light'
  else
    FSettings.Theme := 'dark';
  FSettings.Save;
  ApplyTheme;
  if FSettings.Theme = 'dark' then
    UpdateStatus('已切换到深色主题')
  else
    UpdateStatus('已切换到浅色主题');
end;

procedure TZPromptStudioForm.TimerTick(Sender: TObject);
begin
  FTimer.Enabled := False;
  RunDemoState;
end;

procedure TZPromptStudioForm.RunDemoState;
var
  DialogForm: TZPromptSettingsForm;
  VarsDlg: TZPromptVarsForm;
  Target: THandle;
  I: Integer;
  EndTick: QWord;
  Arg: string;
begin
  { 等界面稳定 }
  EndTick := GetTickCount64 + 500;
  while GetTickCount64 < EndTick do
  begin
    Application.ProcessMessages;
    Sleep(15);
  end;

  Arg := '';
  for I := 1 to ParamCount do
    if Copy(ParamStr(I), 1, 7) = '--demo=' then
      Arg := Copy(ParamStr(I), 8, MaxInt);

  if Arg = 'polish' then
  begin
    ComboStyle.ItemIndex := 1;
    if Length(FItems) > 0 then
      GridPrompts.Row := 1;
    SelectPrompt(FRowIds[0]);
    DoPolish;
  end
  else if Arg = 'polished-applied' then
  begin
    ComboStyle.ItemIndex := 0;
    if Length(FItems) > 0 then
      GridPrompts.Row := 1;
    SelectPrompt(FRowIds[0]);
    DoPolish;
    BtnApplyPolishClick(nil);
  end
  else if Arg = 'settings' then
  begin
    DialogForm := TZPromptSettingsForm.Create(Self);
    DialogForm.Store := FStore;
    DialogForm.Settings := FSettings;
    DialogForm.Show;
  end
  else if Arg = 'vars' then
  begin
    VarsDlg := TZPromptVarsForm.Create(Self);
    VarsDlg.TemplateBody := MemoBody.Text;
    VarsDlg.Show;
  end;

  EndTick := GetTickCount64 + 350;
  while GetTickCount64 < EndTick do
  begin
    Application.ProcessMessages;
    Sleep(15);
  end;

  if FShotFile <> '' then
  begin
    Target := Handle;
    if (FShotDialog <> '') and (Screen.ActiveForm <> nil) and (Screen.ActiveForm <> Self) then
      Target := Screen.ActiveForm.Handle;
    if CaptureClientToPng(Target, FShotFile) then
      WriteUtf8TextFile(FShotFile + '.status.txt', 'shot_ok=' + ExtractFileName(FShotFile))
    else
      WriteUtf8TextFile(FShotFile + '.status.txt', 'shot_failed');
  end;

  if FSmokeFile <> '' then
    RunSmoke;

  CloseForShot;
end;

procedure TZPromptStudioForm.CloseForShot;
begin
  if FTrayIcon <> nil then
    FTrayIcon.Visible := False;
  Close;
end;

procedure TZPromptStudioForm.RunSmoke;
var
  Lines: TStringList;
  Fails: Integer;
  Before: Integer;

  procedure Check(const Name: string; OK: Boolean);
  begin
    if OK then
      Lines.Add('PASS ' + Name)
    else
    begin
      Lines.Add('FAIL ' + Name);
      Inc(Fails);
    end;
  end;

var
  P: TPromptItem;
  Items: TPromptArray;
  Id: Integer;
  OutS: string;
begin
  Fails := 0;
  Lines := TStringList.Create;
  try
    Lines.Add('=== Z-Prompt Studio UI smoke ===');
    Lines.Add('version=' + ZPROMPT_VERSION);
    Check('form_visible', Visible);
    Check('title_caption', Caption <> '');
    Check('list_rows', (GridPrompts.Count = Length(FItems)) and (GridPrompts.Row >= 0));
    Check('style_items', ComboStyle.Items.Count = 4);
    Check('rail_items', Rail.ActiveIndex >= 0);
    Check('store_open', FStore.IsOpen);

    Before := FStore.CountPrompts;
    Id := FStore.AddPrompt('冒烟测试提示词', '请把 {{原文}} 改写成 {{风格}} 风格，要求分三点。', '测试,冒烟', 'selftest');
    Check('store_add', (Id > 0) and (FStore.CountPrompts = Before + 1));
    FStore.GetPrompt(Id, P);
    Check('store_fields', (P.Title = '冒烟测试提示词') and (P.Tags = '测试,冒烟'));

    { UI 搜索与筛选 }
    EditSearch.Text := '冒烟测试';
    Application.ProcessMessages;
    Check('ui_search_hit', Length(FItems) >= 1);
    EditSearch.Text := '';
    Application.ProcessMessages;

    { 主题切换往返 }
    FSettings.Theme := 'dark';
    ApplyTheme;
    Check('theme_dark', (Color = DarkPromptPalette.Bg) and (Pos('浅色', BtnTheme.Hint) > 0));
    FSettings.Theme := 'light';
    ApplyTheme;
    Check('theme_light', (Color = LightPromptPalette.Bg) and (Pos('深色', BtnTheme.Hint) > 0));

    { 润色四种模板 }
    OutS := RulePolish(STYLE_SIMPLIFY, '');
    Check('polish_empty_safe', OutS = '');
    ComboStyle.ItemIndex := 1;
    Check('style_structured_selected', CurrentStyle = STYLE_STRUCTURED);
    MemoBody.Text := '帮我分析一下日志。背景是服务昨天开始变慢。要求：列出三个最可能原因，输出格式为分点列表。';
    DoPolish;
    Check('ui_polish_structured', (Pos('【目标】', MemoPolish.Text) > 0) and (FPolishedText <> ''));
    BtnApplyPolishClick(nil);
    Check('ui_apply_polish', (Pos('【目标】', MemoBody.Text) > 0) and (Pos('【要求】', MemoBody.Text) > 0));

    { 变量 }
    MemoBody.Text := '请把 {{原文}} 改写成 {{风格}} 风格。';
    Check('vars_detect', ExtractVariables(MemoBody.Text).Count = 2);

    { 清理 }
    FStore.DeletePrompt(Id);
    Check('store_delete', FStore.CountPrompts = Before);
    LoadList(0);

    if Fails = 0 then
      Lines.Add('Z_PROMPT_STUDIO_UI_SMOKE_OK')
    else
      Lines.Add('Z_PROMPT_STUDIO_UI_SMOKE_FAIL');
    Lines.Add('fails=' + IntToStr(Fails));
    WriteUtf8TextFile(FSmokeFile, Lines.Text);
  finally
    Lines.Free;
  end;
end;

end.