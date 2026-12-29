unit ZPromptStudio.UiKit;

{ Z-Prompt Studio 2.15 Flux Workbench 风格界面组件库：
  - TZPromptButton      圆角扁平按钮（主操作 / 次操作 / 幽灵图标 / 危险），带矢量图标与悬停/按下/焦点态
  - TZPromptCard        圆角卡片容器
  - TZPromptDialogHeader 84px 渐变图标弹窗头
  - TZPromptRail        76px 左侧深色导航轨
  - TZPromptGlyph / TZPromptLogoTile / TZPromptDivider / TZPromptPill 装饰控件
  所有控件都暴露 published 属性以便 .lfm 流式加载；绘制走自带的 GDI+ 抗锯齿表面。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, StdCtrls, ExtCtrls, Windows, LCLType, LMessages,
  ZPromptStudio.Theme, ZPromptStudio.Render;

type
  TPromptButtonKind = (pbkSecondary, pbkPrimary, pbkGhost, pbkDanger, pbkSubtle);
  TPromptCardRole = (pcrSurface, pcrInput, pcrAlt, pcrBg, pcrHero, pcrCustom);
  TPromptPillTone = (pptAccent, pptSuccess, pptMuted, pptWarning);

  TPromptListRow = record
    Title: string;
    Tags: string;
    UseCount: Integer;
    Fav: Boolean;
  end;

  TZPromptList = class(TCustomControl)
  private
    FRows: array of TPromptListRow;
    FRowCount: Integer;
    FRowHeight: Integer;
    FHeaderHeight: Integer;
    FRow: Integer;
    FHotRow: Integer;
    FSurface: TZSurface;
    FOnSelectionChange: TNotifyEvent;
    procedure SetRow(AValue: Integer);
    procedure SetRowHeight(AValue: Integer);
    procedure SetHeaderHeight(AValue: Integer);
    procedure CMMouseLeave(var Msg: TLMessage); message CM_MOUSELEAVE;
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ClearRows;
    procedure AddRow(const ATitle, ATags: string; AUses: Integer; AFav: Boolean);
    function HitRow(X, Y: Integer): Integer;
    function RowTitle(AIndex: Integer): string;
    function RowTags(AIndex: Integer): string;
    function RowUse(AIndex: Integer): Integer;
    function RowFavorite(AIndex: Integer): Boolean;
    property Count: Integer read FRowCount;
  published
    property Align;
    property Anchors;
    property TabOrder;
    property TabStop default True;
    property RowHeight: Integer read FRowHeight write SetRowHeight default 54;
    property HeaderHeight: Integer read FHeaderHeight write SetHeaderHeight default 32;
    property Row: Integer read FRow write SetRow default 0;
    property OnSelectionChange: TNotifyEvent read FOnSelectionChange write FOnSelectionChange;
  end;

  TZPromptButton = class(TCustomControl)
  private
    FKind: TPromptButtonKind;
    FGlyph: string;
    FIconSize: Integer;
    FRadius: Integer;
    FHover: Boolean;
    FDown: Boolean;
    FSurface: TZSurface;
    procedure SetKind(AValue: TPromptButtonKind);
    procedure SetGlyph(const AValue: string);
    procedure SetIconSize(AValue: Integer);
    procedure SetRadius(AValue: Integer);
    procedure CMMouseEnter(var Msg: TLMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Msg: TLMessage); message CM_MOUSELEAVE;
    procedure UpdateNativeText;
  protected
    procedure Paint; override;
    procedure CreateWnd; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Align;
    property Anchors;
    property TabOrder;
    property TabStop default True;
    property Caption;
    property Enabled;
    property Visible;
    property Hint;
    property ShowHint;
    property OnClick;
    property Kind: TPromptButtonKind read FKind write SetKind default pbkSecondary;
    property Glyph: string read FGlyph write SetGlyph;
    property IconSize: Integer read FIconSize write SetIconSize default 16;
    property Radius: Integer read FRadius write SetRadius default 10;
  end;

  TZPromptCard = class(TPanel)
  private
    FRadius: Integer;
    FRole: TPromptCardRole;
    FFillColor: TColor;
    FBorderColor: TColor;
    FShowBorder: Boolean;
    FSurface: TZSurface;
    procedure SetRadius(AValue: Integer);
    procedure SetRole(AValue: TPromptCardRole);
    procedure SetFillColor(AValue: TColor);
    procedure SetBorderColor(AValue: TColor);
    procedure SetShowBorder(AValue: Boolean);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Radius: Integer read FRadius write SetRadius default 12;
    property Role: TPromptCardRole read FRole write SetRole default pcrSurface;
    property FillColor: TColor read FFillColor write SetFillColor default clDefault;
    property BorderColor: TColor read FBorderColor write SetBorderColor default clDefault;
    property ShowBorder: Boolean read FShowBorder write SetShowBorder default True;
  end;

  TZPromptDialogHeader = class(TCustomControl)
  private
    FTitle: string;
    FSubtitle: string;
    FGlyph: string;
    FBadge: string;
    FSurface: TZSurface;
    procedure SetTitle(const AValue: string);
    procedure SetSubtitle(const AValue: string);
    procedure SetGlyph(const AValue: string);
    procedure SetBadge(const AValue: string);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Align;
    property Anchors;
    property Title: string read FTitle write SetTitle;
    property Subtitle: string read FSubtitle write SetSubtitle;
    property Glyph: string read FGlyph write SetGlyph;
    property Badge: string read FBadge write SetBadge;
  end;

  TZPromptRail = class(TCustomControl)
  private
    FActiveIndex: Integer;
    FLastHit: Integer;
    FSurface: TZSurface;
    procedure SetActiveIndex(AValue: Integer);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function HitTest(X, Y: Integer): Integer;
    property LastHit: Integer read FLastHit;
  published
    property Align;
    property Anchors;
    property ActiveIndex: Integer read FActiveIndex write SetActiveIndex default 0;
    property OnClick;
  end;

  TZPromptGlyph = class(TGraphicControl)
  private
    FGlyph: string;
    FGlyphColor: TColor;
    FGlyphBg: TColor;
    FGlyphSize: Integer;
    FSurface: TZSurface;
    procedure SetGlyph(const AValue: string);
    procedure SetGlyphColor(AValue: TColor);
    procedure SetGlyphBg(AValue: TColor);
    procedure SetGlyphSize(AValue: Integer);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Align;
    property Anchors;
    property Glyph: string read FGlyph write SetGlyph;
    property GlyphColor: TColor read FGlyphColor write SetGlyphColor default clDefault;
    property GlyphBg: TColor read FGlyphBg write SetGlyphBg default clDefault;
    property GlyphSize: Integer read FGlyphSize write SetGlyphSize default 16;
  end;

  TZPromptLogoTile = class(TGraphicControl)
  private
    FSurface: TZSurface;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Align;
    property Anchors;
  end;

  TZPromptDivider = class(TGraphicControl)
  protected
    procedure Paint; override;
  published
    property Align;
    property Anchors;
  end;

  TZPromptPill = class(TGraphicControl)
  private
    FCaption: string;
    FTone: TPromptPillTone;
    FSurface: TZSurface;
    procedure SetCaption(const AValue: string);
    procedure SetTone(AValue: TPromptPillTone);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Align;
    property Anchors;
    property Caption: string read FCaption write SetCaption;
    property Tone: TPromptPillTone read FTone write SetTone default pptAccent;
  end;

function PromptColor(C: TColor): TZColor;
function PromptRGB(R, G, B: Byte; A: Byte = 255): TZColor;
procedure DrawPromptGlyph(S: TZSurface; const AName: string; X, Y, ASize: Single;
  AColor, ABgColor: TZColor);
procedure RefreshPromptTree(AControl: TControl);

implementation

function PromptColor(C: TColor): TZColor;
var
  V: LongInt;
begin
  V := ColorToRGB(C);
  Result := PromptRGB(V and $FF, (V shr 8) and $FF, (V shr 16) and $FF);
end;

function PromptRGB(R, G, B: Byte; A: Byte = 255): TZColor;
begin
  Result := (TZColor(A) shl 24) or (TZColor(R) shl 16) or (TZColor(G) shl 8) or TZColor(B);
end;

function PromptAlpha(C: TColor; A: Byte): TZColor;
var
  Z: TZColor;
begin
  Z := PromptColor(C);
  Result := (Z and $00FFFFFF) or (TZColor(A) shl 24);
end;

procedure RefreshPromptTree(AControl: TControl);
var
  I: Integer;
begin
  if AControl = nil then
    Exit;
  AControl.Invalidate;
  if AControl is TWinControl then
    for I := 0 to TWinControl(AControl).ControlCount - 1 do
      RefreshPromptTree(TWinControl(AControl).Controls[I]);
end;

procedure DrawPromptGlyph(S: TZSurface; const AName: string; X, Y, ASize: Single;
  AColor, ABgColor: TZColor);
var
  U: Single;

  function UX(V: Single): Single; inline;
  begin
    Result := X + V * U;
  end;

  function UY(V: Single): Single; inline;
  begin
    Result := Y + V * U;
  end;

  procedure Ln(X1, Y1, X2, Y2: Single; AW: Single = 1.5);
  begin
    S.Line(UX(X1), UY(Y1), UX(X2), UY(Y2), AColor, AW * U);
  end;

  procedure RRect(X1, Y1, W1, H1, R1: Single; Filled: Boolean; AW: Single = 1.4);
  begin
    if Filled then
      S.FillRoundRect(UX(X1), UY(Y1), W1 * U, H1 * U, R1 * U, AColor)
    else
      S.StrokeRoundRect(UX(X1), UY(Y1), W1 * U, H1 * U, R1 * U, AColor, AW * U);
  end;

  procedure Disc(CX, CY, R1: Single; C: TZColor);
  begin
    S.FillCircle(UX(CX), UY(CY), R1 * U, C);
  end;

  procedure Ring(CX, CY, R1: Single; AW: Single = 1.5);
  begin
    S.StrokeCircle(UX(CX), UY(CY), R1 * U, AColor, AW * U);
  end;

  procedure Txt(const T: string; SizeFactor: Single);
  var
    W: Single;
    Px: Single;
  begin
    Px := ASize * SizeFactor;
    W := S.TextWidth(T, Px, False);
    S.Text(T, X + (ASize - W) / 2, Y + (ASize - Px) / 2 - Px * 0.04, W + 2, Px, AColor, False, zaLeft, False);
  end;

begin
  if (AName = '') or (ASize <= 0) then
    Exit;
  U := ASize / 16;
  if AName = 'grid' then
  begin
    RRect(2.2, 2.2, 5, 5, 1.4, True);
    RRect(8.8, 2.2, 5, 5, 1.4, True);
    RRect(2.2, 8.8, 5, 5, 1.4, True);
    RRect(8.8, 8.8, 5, 5, 1.4, True);
  end
  else if AName = 'star' then
    Txt('★', 0.96)
  else if AName = 'staro' then
    Txt('☆', 0.96)
  else if AName = 'plus' then
  begin
    Ln(3.2, 8, 12.8, 8, 1.9);
    Ln(8, 3.2, 8, 12.8, 1.9);
  end
  else if AName = 'clipboard' then
  begin
    RRect(3.2, 3.2, 9.6, 11.2, 2, False, 1.4);
    RRect(5.6, 1.6, 4.8, 2.8, 1.1, True);
    Ln(5.6, 7.4, 10.4, 7.4, 1.2);
    Ln(5.6, 10.2, 9, 10.2, 1.2);
  end
  else if AName = 'mic' then
  begin
    RRect(6, 1.8, 4, 8.2, 2, True);
    S.Arc(UX(8), UY(7.6), 3.4 * U, 0, 180, AColor, 1.4 * U);
    Ln(8, 11, 8, 14, 1.4);
    Ln(5.4, 14, 10.6, 14, 1.4);
  end
  else if AName = 'download' then
  begin
    Ln(8, 2.4, 8, 10.4, 1.7);
    Ln(4.8, 7.4, 8, 10.6, 1.7);
    Ln(11.2, 7.4, 8, 10.6, 1.7);
    Ln(3.4, 13.2, 12.6, 13.2, 1.7);
  end
  else if AName = 'upload' then
  begin
    Ln(8, 10.6, 8, 2.6, 1.7);
    Ln(4.8, 5.6, 8, 2.4, 1.7);
    Ln(11.2, 5.6, 8, 2.4, 1.7);
    Ln(3.4, 13.2, 12.6, 13.2, 1.7);
  end
  else if AName = 'settings' then
  begin
    Ln(2.4, 4.6, 13.6, 4.6, 1.4);
    Ln(2.4, 8, 13.6, 8, 1.4);
    Ln(2.4, 11.4, 13.6, 11.4, 1.4);
    Disc(6.2, 4.6, 1.9, AColor);
    Disc(10.2, 8, 1.9, AColor);
    Disc(5.2, 11.4, 1.9, AColor);
  end
  else if AName = 'theme' then
  begin
    Disc(8, 8, 5.8, AColor);
    Disc(10.6, 5.6, 4.9, ABgColor);
  end
  else if AName = 'search' then
  begin
    Ring(7, 7, 4.3, 1.6);
    Ln(10.2, 10.2, 13.6, 13.6, 1.9);
  end
  else if AName = 'check' then
  begin
    Ln(3.2, 8.4, 6.6, 11.8, 2);
    Ln(6.6, 11.8, 12.8, 4.6, 2);
  end
  else if AName = 'copy' then
  begin
    RRect(2.2, 5.2, 8.8, 9.6, 2, False, 1.4);
    S.FillRoundRect(UX(5.2), UY(2.2), 8.8 * U, 9.6 * U, 2 * U, ABgColor);
    RRect(5.2, 2.2, 8.8, 9.6, 2, False, 1.4);
  end
  else if AName = 'window' then
  begin
    RRect(1.8, 2.8, 12.4, 10.4, 2, False, 1.4);
    Ln(1.8, 6.2, 14.2, 6.2, 1.2);
    Disc(4.2, 4.5, 0.8, AColor);
    Disc(6.6, 4.5, 0.8, AColor);
  end
  else if AName = 'braces' then
    Txt('{}', 0.92)
  else if AName = 'trash' then
  begin
    Ln(2.8, 4.4, 13.2, 4.4, 1.5);
    Ln(6.2, 2.6, 9.8, 2.6, 1.5);
    RRect(4, 4.4, 8, 9.8, 1.8, False, 1.4);
    Ln(6.8, 6.8, 6.8, 11.6, 1.2);
    Ln(9.2, 6.8, 9.2, 11.6, 1.2);
  end
  else if AName = 'sparkles' then
  begin
    Ln(8, 2.2, 8, 13.8, 1.7);
    Ln(2.2, 8, 13.8, 8, 1.7);
    Disc(8, 8, 1.7, AColor);
    Disc(12.6, 3.6, 1.1, AColor);
    Disc(4.2, 12.2, 0.9, AColor);
  end
  else if AName = 'undo' then
  begin
    S.Arc(UX(8), UY(8.4), 5 * U, -50, 280, AColor, 1.6 * U);
    Ln(4.6, 1.8, 4.6, 4.6, 1.6);
    Ln(2.2, 4.6, 4.6, 4.6, 1.6);
  end
  else if AName = 'bolt' then
  begin
    Ln(9, 1.8, 4.4, 9, 1.4);
    Ln(4.4, 9, 8, 9, 1.4);
    Ln(8, 9, 7, 14.2, 1.4);
    Ln(7, 14.2, 11.6, 7, 1.4);
    Ln(11.6, 7, 8, 7, 1.4);
    Ln(8, 7, 9, 1.8, 1.4);
  end
  else if AName = 'close' then
  begin
    Ln(4, 4, 12, 12, 1.8);
    Ln(12, 4, 4, 12, 1.8);
  end
  else if AName = 'layers' then
  begin
    Ln(8, 2.4, 14, 5.8, 1.4);
    Ln(14, 5.8, 8, 9.2, 1.4);
    Ln(8, 9.2, 2, 5.8, 1.4);
    Ln(2, 5.8, 8, 2.4, 1.4);
    Ln(2, 8.6, 8, 12, 1.4);
    Ln(8, 12, 14, 8.6, 1.4);
    Ln(2, 11, 8, 14.2, 1.4);
    Ln(8, 14.2, 14, 11, 1.4);
  end
  else
  begin
    { 未知图标名：画一个柔和圆点，避免空绘 }
    Disc(8, 8, 2.6, AColor);
  end;
end;

{ TZPromptButton }

constructor TZPromptButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FKind := pbkSecondary;
  FGlyph := '';
  FIconSize := 16;
  FRadius := 10;
  FHover := False;
  FDown := False;
  TabStop := True;
  DoubleBuffered := True;
  Cursor := crHandPoint;
  ControlStyle := ControlStyle + [csOpaque];
end;

destructor TZPromptButton.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZPromptButton.UpdateNativeText;
var
  U: UnicodeString;
begin
  if HandleAllocated then
  begin
    U := UTF8Decode(Caption);
    SetWindowTextW(Handle, PWideChar(U));
  end;
end;

procedure TZPromptButton.CreateWnd;
begin
  inherited CreateWnd;
  UpdateNativeText;
end;

procedure TZPromptButton.SetKind(AValue: TPromptButtonKind);
begin
  if FKind = AValue then
    Exit;
  FKind := AValue;
  Invalidate;
end;

procedure TZPromptButton.SetGlyph(const AValue: string);
begin
  if FGlyph = AValue then
    Exit;
  FGlyph := AValue;
  Invalidate;
end;

procedure TZPromptButton.SetIconSize(AValue: Integer);
begin
  if FIconSize = AValue then
    Exit;
  FIconSize := AValue;
  Invalidate;
end;

procedure TZPromptButton.SetRadius(AValue: Integer);
begin
  if FRadius = AValue then
    Exit;
  FRadius := AValue;
  Invalidate;
end;

procedure TZPromptButton.CMMouseEnter(var Msg: TLMessage);
begin
  FHover := True;
  Invalidate;
end;

procedure TZPromptButton.CMMouseLeave(var Msg: TLMessage);
begin
  FHover := False;
  FDown := False;
  Invalidate;
end;

procedure TZPromptButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (Button = mbLeft) and Enabled then
  begin
    FDown := True;
    Invalidate;
  end;
end;

procedure TZPromptButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  { LCL 的 TControl.WMLButtonUp 在松开鼠标且指针仍在控件内时会自动触发 Click，
    这里只负责复位按下态；不要再手动 Click，否则一次点击会触发两次 OnClick。 }
  inherited MouseUp(Button, Shift, X, Y);
  FDown := False;
  Invalidate;
end;

procedure TZPromptButton.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Enabled and ((Key = VK_SPACE) or (Key = VK_RETURN)) then
  begin
    Click;
    Key := 0;
  end;
end;

procedure TZPromptButton.Paint;
var
  W, H, R: Integer;
  P: TPromptPalette;
  BgC, FgC, BdC, ParentC: TZColor;
  HasBorder: Boolean;
  TxtW, TotalW, TX, IX, IY, Px: Single;
  IconSizePx: Single;
  ShowIcon: Boolean;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;
  UpdateNativeText;
  P := GPromptPalette;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  if Parent <> nil then
    ParentC := PromptColor(Parent.Color)
  else
    ParentC := PromptColor(P.Bg);
  FSurface.Clear(ParentC);

  if not Enabled then
  begin
    BgC := PromptColor(P.Surface2);
    FgC := PromptColor(P.Muted);
    BdC := PromptColor(P.BorderSoft);
    HasBorder := True;
  end
  else
  begin
    case FKind of
      pbkPrimary:
        begin
          if FDown or FHover then
            BgC := PromptColor(P.AccentHover)
          else
            BgC := PromptColor(P.Accent);
          FgC := PromptColor(P.OnAccent);
          BdC := BgC;
          HasBorder := False;
        end;
      pbkDanger:
        begin
          BgC := PromptAlpha(P.DangerSoft, 235);
          FgC := PromptColor(P.Danger);
          BdC := PromptAlpha(P.Danger, 150);
          HasBorder := True;
          if FHover or FDown then
            BdC := PromptColor(P.Danger);
        end;
      pbkGhost:
        begin
          BgC := ParentC;
          FgC := PromptColor(P.Text2);
          BdC := BgC;
          HasBorder := False;
          if FDown then
            BgC := PromptAlpha(P.Accent, 40)
          else if FHover then
            BgC := PromptAlpha(P.Accent, 22);
        end;
      pbkSubtle:
        begin
          BgC := PromptColor(P.Surface2);
          FgC := PromptColor(P.Text);
          BdC := PromptColor(P.BorderSoft);
          HasBorder := True;
          if FHover then
            BgC := PromptAlpha(P.AccentSoft, 255);
        end;
    else
      begin
        BgC := PromptColor(P.Surface);
        FgC := PromptColor(P.Text);
        BdC := PromptColor(P.Border);
        HasBorder := True;
        if FDown then
        begin
          BgC := PromptColor(P.AccentSoft);
          BdC := PromptColor(P.Accent);
        end
        else if FHover then
        begin
          BgC := PromptColor(P.AccentSoft);
          BdC := PromptColor(P.Accent);
        end;
      end;
    end;
  end;

  R := FRadius;
  if R > H div 2 then
    R := H div 2;
  if HasBorder then
  begin
    FSurface.FillRoundRect(0.5, 0.5, W - 1, H - 1, R, BgC);
    FSurface.StrokeRoundRect(0.5, 0.5, W - 1, H - 1, R, BdC, 1);
  end
  else if FKind = pbkGhost then
  begin
    if (FHover or FDown) and Enabled then
      FSurface.FillRoundRect(0, 0, W, H, R, BgC);
  end
  else
    FSurface.FillRoundRect(0, 0, W, H, R, BgC);
  if Focused and Enabled then
    FSurface.StrokeRoundRect(2.5, 2.5, W - 5, H - 5, Max(3, R - 2), PromptAlpha(P.Accent, 150), 1.4);

  Px := 13;
  ShowIcon := FGlyph <> '';
  IconSizePx := FIconSize;
  TxtW := 0;
  if Caption <> '' then
    TxtW := FSurface.TextWidth(Caption, Px, True);
  TotalW := TxtW;
  if ShowIcon then
  begin
    if Caption <> '' then
      TotalW := TotalW + IconSizePx + 7
    else
      TotalW := IconSizePx;
  end;
  IX := (W - TotalW) / 2;
  TX := IX;
  if ShowIcon then
  begin
    IY := (H - IconSizePx) / 2;
    DrawPromptGlyph(FSurface, FGlyph, Round(IX), Round(IY), IconSizePx, FgC, BgC);
    TX := IX + IconSizePx + 7;
  end;
  if Caption <> '' then
    FSurface.Text(Caption, TX, (H - Px * 1.35) / 2, TxtW + 6, Px, FgC, True, zaLeft, False);

  FSurface.EndFrame(Canvas.Handle, 0, 0);
end;

{ TZPromptCard }

constructor TZPromptCard.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  BevelOuter := bvNone;
  BevelInner := bvNone;
  FRadius := 12;
  FRole := pcrSurface;
  FFillColor := clDefault;
  FBorderColor := clDefault;
  FShowBorder := True;
  DoubleBuffered := True;
end;

destructor TZPromptCard.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZPromptCard.SetRadius(AValue: Integer);
begin
  if FRadius = AValue then
    Exit;
  FRadius := AValue;
  Invalidate;
end;

procedure TZPromptCard.SetRole(AValue: TPromptCardRole);
begin
  if FRole = AValue then
    Exit;
  FRole := AValue;
  Invalidate;
end;

procedure TZPromptCard.SetFillColor(AValue: TColor);
begin
  if FFillColor = AValue then
    Exit;
  FFillColor := AValue;
  Invalidate;
end;

procedure TZPromptCard.SetBorderColor(AValue: TColor);
begin
  if FBorderColor = AValue then
    Exit;
  FBorderColor := AValue;
  Invalidate;
end;

procedure TZPromptCard.SetShowBorder(AValue: Boolean);
begin
  if FShowBorder = AValue then
    Exit;
  FShowBorder := AValue;
  Invalidate;
end;

procedure TZPromptCard.Paint;
var
  W, H: Integer;
  P: TPromptPalette;
  FillC, BorderC, CornerC: TZColor;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;
  P := GPromptPalette;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  if FRole = pcrCustom then
  begin
    if FFillColor = clDefault then
      FillC := PromptColor(P.Surface)
    else
      FillC := PromptColor(FFillColor);
  end
  else
  begin
    case FRole of
      pcrInput: FillC := PromptColor(P.Surface);
      pcrAlt: FillC := PromptColor(P.Surface2);
      pcrBg: FillC := PromptColor(P.Bg);
      pcrHero: FillC := PromptColor(P.Surface);
    else
      FillC := PromptColor(P.Surface);
    end;
  end;
  if FBorderColor = clDefault then
    BorderC := PromptColor(P.Border)
  else
    BorderC := PromptColor(FBorderColor);
  CornerC := PromptColor(Color);
  FSurface.Clear(CornerC);
  if (FRole = pcrBg) then
  begin
    if FShowBorder then
      FSurface.StrokeRoundRect(0.5, 0.5, W - 1, H - 1, FRadius, BorderC, 1);
  end
  else
  begin
    FSurface.FillRoundRect(0.5, 0.5, W - 1, H - 1, FRadius, FillC);
    if FShowBorder then
      FSurface.StrokeRoundRect(0.5, 0.5, W - 1, H - 1, FRadius, BorderC, 1);
  end;
  FSurface.EndFrame(Canvas.Handle, 0, 0);
end;

{ TZPromptDialogHeader }

constructor TZPromptDialogHeader.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FTitle := '';
  FSubtitle := '';
  FGlyph := 'grid';
  FBadge := 'Z-PROMPT 1.0';
  DoubleBuffered := True;
  Color := clBtnFace;
  ControlStyle := ControlStyle + [csOpaque];
end;

destructor TZPromptDialogHeader.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZPromptDialogHeader.SetTitle(const AValue: string);
var
  U: UnicodeString;
begin
  if FTitle = AValue then
    Exit;
  FTitle := AValue;
  if HandleAllocated then
  begin
    U := UTF8Decode(FTitle);
    SetWindowTextW(Handle, PWideChar(U));
  end;
  Invalidate;
end;

procedure TZPromptDialogHeader.SetSubtitle(const AValue: string);
begin
  if FSubtitle = AValue then
    Exit;
  FSubtitle := AValue;
  Invalidate;
end;

procedure TZPromptDialogHeader.SetGlyph(const AValue: string);
begin
  if FGlyph = AValue then
    Exit;
  FGlyph := AValue;
  Invalidate;
end;

procedure TZPromptDialogHeader.SetBadge(const AValue: string);
begin
  if FBadge = AValue then
    Exit;
  FBadge := AValue;
  Invalidate;
end;

procedure TZPromptDialogHeader.Paint;
var
  W, H, BadgeW, I: Integer;
  P: TPromptPalette;
  C1, C2, DecoC, TitleC, SubC, BadgeBg, BadgeFg, LineC, TileC1, TileC2: TZColor;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;
  P := GPromptPalette;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  if not P.Dark then
  begin
    C1 := PromptRGB($FF, $FF, $FF);
    C2 := PromptRGB($EE, $F2, $FF);
    DecoC := PromptRGB($C7, $D2, $FE, 70);
    BadgeBg := PromptColor(P.AccentSoft);
    BadgeFg := PromptColor(P.Accent);
    LineC := PromptColor(P.Border);
  end
  else
  begin
    C1 := PromptRGB($11, $1C, $32);
    C2 := PromptRGB($1B, $2A, $4A);
    DecoC := PromptRGB($81, $8C, $F8, 40);
    BadgeBg := PromptColor(P.AccentSoft);
    BadgeFg := PromptColor(P.Accent);
    LineC := PromptColor(P.Border);
  end;
  TitleC := PromptColor(P.Text);
  SubC := PromptColor(P.Muted);

  FSurface.Clear(C1);
  FSurface.FillRoundRectGradient(0, 0, W, H, 0, C1, C2, False);
  FSurface.PushClipRect(0, 0, W, H);
  for I := 0 to 2 do
    FSurface.StrokeCircle(W - 54, H div 2, 34 + I * 24, DecoC, 1.4);
  FSurface.FillCircle(W - 54, H div 2, 26, PromptRGB($43, $38, $CA, 16));
  FSurface.ResetClip;
  FSurface.Line(0, H - 0.5, W, H - 0.5, LineC, 1);

  TileC1 := PromptRGB($43, $38, $CA);
  TileC2 := PromptRGB($0D, $94, $88);
  FSurface.FillRoundRectGradient(22, (H - 44) div 2, 44, 44, 13, TileC1, TileC2, False);
  DrawPromptGlyph(FSurface, FGlyph, 34, (H - 20) div 2, 20, PromptRGB($FF, $FF, $FF), TileC1);

  FSurface.Text(FTitle, 80, 15, W - 270, 20, TitleC, True, zaLeft, True);
  FSurface.Text(FSubtitle, 80, 44, W - 190, 12, SubC, False, zaLeft, True);

  if FBadge <> '' then
  begin
    BadgeW := Round(FSurface.TextWidth(FBadge, 9.5, True)) + 20;
    FSurface.FillRoundRect(W - BadgeW - 22, (H - 24) div 2, BadgeW, 24, 12, BadgeBg);
    FSurface.Text(FBadge, W - BadgeW - 22, (H - 24) div 2 + 6, BadgeW, 9.5, BadgeFg, True, zaCenter, False);
  end;
  FSurface.EndFrame(Canvas.Handle, 0, 0);
end;

{ TZPromptRail }

constructor TZPromptRail.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FActiveIndex := 0;
  FLastHit := -1;
  DoubleBuffered := True;
  ControlStyle := ControlStyle + [csOpaque];
  Cursor := crHandPoint;
end;

destructor TZPromptRail.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZPromptRail.SetActiveIndex(AValue: Integer);
begin
  if FActiveIndex = AValue then
    Exit;
  FActiveIndex := AValue;
  Invalidate;
end;

function TZPromptRail.HitTest(X, Y: Integer): Integer;
begin
  Result := -1;
  if (X < 0) or (X >= ClientWidth) then
    Exit;
  if (Y >= 96) and (Y < 96 + 4 * 64) then
    Result := (Y - 96) div 64;
end;

procedure TZPromptRail.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button = mbLeft then
    FLastHit := HitTest(X, Y);
  { OnClick 由 TControl.WMLButtonUp 自动触发，避免一次点击触发两次 }
end;

procedure TZPromptRail.Paint;
const
  ItemLabels: array[0..3] of string = ('资料库', '收藏', '设置', '主题');
  ItemGlyphs: array[0..3] of string = ('grid', 'star', 'settings', 'theme');
var
  W, H, I, Y, IW: Integer;
  P: TPromptPalette;
  C1, C2, White, Dim, ActiveBg, AccentBar, TileC1, TileC2: TZColor;
  Px: Single;
  TW: Single;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;
  P := GPromptPalette;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  C1 := PromptColor(P.RailTop);
  C2 := PromptColor(P.RailBottom);
  FSurface.Clear(C2);
  FSurface.FillRoundRectGradient(0, 0, W, H, 0, C1, C2, True);

  White := PromptRGB($FF, $FF, $FF);
  Dim := PromptRGB($CB, $D5, $E1, 175);
  ActiveBg := PromptRGB($FF, $FF, $FF, 30);
  AccentBar := PromptRGB($A5, $B4, $FC);

  { 品牌瓦片 }
  TileC1 := PromptRGB($43, $38, $CA);
  TileC2 := PromptRGB($0D, $94, $88);
  FSurface.FillRoundRectGradient((W - 44) div 2, 18, 44, 44, 13, TileC1, TileC2, False);
  Px := 22;
  TW := FSurface.TextWidth('Z', Px, True);
  FSurface.Text('Z', (W - TW) / 2, 18 + (44 - Px * 1.32) / 2, TW + 4, Px, White, True, zaLeft, False);

  for I := 0 to 3 do
  begin
    Y := 96 + I * 64;
    if I = FActiveIndex then
    begin
      FSurface.FillRoundRect(10, Y + 8, W - 20, 48, 12, ActiveBg);
      FSurface.FillRoundRect(0, Y + 19, 3, 26, 1.5, AccentBar);
    end;
    IW := 20;
    if I = FActiveIndex then
      DrawPromptGlyph(FSurface, ItemGlyphs[I], (W - IW) / 2, Y + 14, IW, White, PromptRGB($33, $30, $6B))
    else
      DrawPromptGlyph(FSurface, ItemGlyphs[I], (W - IW) / 2, Y + 14, IW, Dim, PromptRGB($22, $23, $4E));
    Px := 11;
    TW := FSurface.TextWidth(ItemLabels[I], Px, I = FActiveIndex);
    if I = FActiveIndex then
      FSurface.Text(ItemLabels[I], (W - TW) / 2, Y + 37, TW + 4, Px, White, True, zaLeft, False)
    else
      FSurface.Text(ItemLabels[I], (W - TW) / 2, Y + 37, TW + 4, Px, Dim, False, zaLeft, False);
  end;

  { 底部分隔线与版本号 }
  FSurface.Line(16, H - 44.5, W - 16, H - 44.5, PromptRGB($FF, $FF, $FF, 30), 1);
  Px := 10;
  TW := FSurface.TextWidth('v1.0', Px, False);
  FSurface.Text('v1.0', (W - TW) / 2, H - 32, TW + 4, Px, Dim, False, zaLeft, False);
  FSurface.EndFrame(Canvas.Handle, 0, 0);
end;

{ TZPromptGlyph }

constructor TZPromptGlyph.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FGlyph := '';
  FGlyphColor := clDefault;
  FGlyphBg := clDefault;
  FGlyphSize := 16;
end;

destructor TZPromptGlyph.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZPromptGlyph.SetGlyph(const AValue: string);
begin
  if FGlyph = AValue then
    Exit;
  FGlyph := AValue;
  Invalidate;
end;

procedure TZPromptGlyph.SetGlyphColor(AValue: TColor);
begin
  if FGlyphColor = AValue then
    Exit;
  FGlyphColor := AValue;
  Invalidate;
end;

procedure TZPromptGlyph.SetGlyphBg(AValue: TColor);
begin
  if FGlyphBg = AValue then
    Exit;
  FGlyphBg := AValue;
  Invalidate;
end;

procedure TZPromptGlyph.SetGlyphSize(AValue: Integer);
begin
  if FGlyphSize = AValue then
    Exit;
  FGlyphSize := AValue;
  Invalidate;
end;

procedure TZPromptGlyph.Paint;
var
  W, H: Integer;
  P: TPromptPalette;
  FgC, BgC: TZColor;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;
  P := GPromptPalette;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  if FGlyphColor = clDefault then
    FgC := PromptColor(P.Muted)
  else
    FgC := PromptColor(FGlyphColor);
  if FGlyphBg = clDefault then
  begin
    if Parent <> nil then
      BgC := PromptColor(Parent.Color)
    else
      BgC := PromptColor(P.Surface);
  end
  else
    BgC := PromptColor(FGlyphBg);
  FSurface.Clear(BgC);
  DrawPromptGlyph(FSurface, FGlyph, (W - FGlyphSize) / 2, (H - FGlyphSize) / 2, FGlyphSize, FgC, BgC);
  FSurface.EndFrame(Canvas.Handle, 0, 0);
end;

{ TZPromptLogoTile }

constructor TZPromptLogoTile.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
end;

destructor TZPromptLogoTile.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZPromptLogoTile.Paint;
var
  W, H: Integer;
  P: TPromptPalette;
  C1, C2, White: TZColor;
  Px, TW: Single;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;
  P := GPromptPalette;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  if Parent <> nil then
    FSurface.Clear(PromptColor(Parent.Color))
  else
    FSurface.Clear(PromptColor(P.HeaderBg));
  C1 := PromptRGB($43, $38, $CA);
  C2 := PromptRGB($0D, $94, $88);
  White := PromptRGB($FF, $FF, $FF);
  FSurface.FillRoundRectGradient(0, 0, W, H, Min(W, H) * 0.3, C1, C2, False);
  Px := H * 0.56;
  TW := FSurface.TextWidth('Z', Px, True);
  FSurface.Text('Z', (W - TW) / 2, (H - Px * 1.32) / 2, TW + 4, Px, White, True, zaLeft, False);
  FSurface.EndFrame(Canvas.Handle, 0, 0);
end;

{ TZPromptDivider }

procedure TZPromptDivider.Paint;
var
  W: Integer;
begin
  W := ClientWidth;
  if (W <= 0) or (ClientHeight <= 0) then
    Exit;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Width := 1;
  Canvas.Pen.Color := GPromptPalette.BorderSoft;
  Canvas.MoveTo(0, 0);
  Canvas.LineTo(W, 0);
end;

{ TZPromptPill }

constructor TZPromptPill.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FCaption := '';
  FTone := pptAccent;
end;

destructor TZPromptPill.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZPromptPill.SetCaption(const AValue: string);
begin
  if FCaption = AValue then
    Exit;
  FCaption := AValue;
  Invalidate;
end;

procedure TZPromptPill.SetTone(AValue: TPromptPillTone);
begin
  if FTone = AValue then
    Exit;
  FTone := AValue;
  Invalidate;
end;

procedure TZPromptPill.Paint;
var
  W, H: Integer;
  P: TPromptPalette;
  BgC, FgC, ParentC: TZColor;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;
  P := GPromptPalette;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  if Parent <> nil then
    ParentC := PromptColor(Parent.Color)
  else
    ParentC := PromptColor(P.Surface);
  FSurface.Clear(ParentC);
  case FTone of
    pptSuccess:
      begin
        BgC := PromptRGB($E7, $F7, $F0);
        FgC := PromptColor(P.Success);
        if P.Dark then
          BgC := PromptRGB($12, $2E, $27);
      end;
    pptMuted:
      begin
        BgC := PromptColor(P.Surface2);
        FgC := PromptColor(P.Muted);
      end;
    pptWarning:
      begin
        BgC := PromptRGB($FE, $F3, $C7);
        FgC := PromptColor(P.Warning);
        if P.Dark then
          BgC := PromptRGB($3A, $2C, $10);
      end;
  else
    begin
      BgC := PromptColor(P.AccentSoft);
      FgC := PromptColor(P.Accent);
    end;
  end;
  FSurface.FillRoundRect(0, 0, W, H, H / 2, BgC);
  if FCaption <> '' then
    FSurface.Text(FCaption, 0, (H - 12 * 1.32) / 2, W, 12, FgC, True, zaCenter, False);
  FSurface.EndFrame(Canvas.Handle, 0, 0);
end;

{ TZPromptList }

constructor TZPromptList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSurface := TZSurface.Create;
  FRowCount := 0;
  FRowHeight := 54;
  FHeaderHeight := 32;
  FRow := 0;
  FHotRow := -1;
  TabStop := True;
  DoubleBuffered := True;
  Cursor := crHandPoint;
  ControlStyle := ControlStyle + [csOpaque];
end;

destructor TZPromptList.Destroy;
begin
  FSurface.Free;
  inherited Destroy;
end;

procedure TZPromptList.ClearRows;
begin
  FRowCount := 0;
  SetLength(FRows, 0);
  FRow := 0;
  FHotRow := -1;
  Invalidate;
end;

procedure TZPromptList.AddRow(const ATitle, ATags: string; AUses: Integer; AFav: Boolean);
begin
  if FRowCount >= Length(FRows) then
    SetLength(FRows, Max(8, Length(FRows) * 2));
  FRows[FRowCount].Title := ATitle;
  FRows[FRowCount].Tags := ATags;
  FRows[FRowCount].UseCount := AUses;
  FRows[FRowCount].Fav := AFav;
  Inc(FRowCount);
end;

function TZPromptList.RowTitle(AIndex: Integer): string;
begin
  if (AIndex >= 1) and (AIndex <= FRowCount) then
    Result := FRows[AIndex - 1].Title
  else
    Result := '';
end;

function TZPromptList.RowTags(AIndex: Integer): string;
begin
  if (AIndex >= 1) and (AIndex <= FRowCount) then
    Result := FRows[AIndex - 1].Tags
  else
    Result := '';
end;

function TZPromptList.RowUse(AIndex: Integer): Integer;
begin
  if (AIndex >= 1) and (AIndex <= FRowCount) then
    Result := FRows[AIndex - 1].UseCount
  else
    Result := 0;
end;

function TZPromptList.RowFavorite(AIndex: Integer): Boolean;
begin
  if (AIndex >= 1) and (AIndex <= FRowCount) then
    Result := FRows[AIndex - 1].Fav
  else
    Result := False;
end;

procedure TZPromptList.SetRow(AValue: Integer);
begin
  if AValue < 0 then
    AValue := 0;
  if AValue > FRowCount then
    AValue := FRowCount;
  if FRow = AValue then
    Exit;
  FRow := AValue;
  Invalidate;
end;

procedure TZPromptList.SetRowHeight(AValue: Integer);
begin
  if FRowHeight = AValue then
    Exit;
  FRowHeight := AValue;
  Invalidate;
end;

procedure TZPromptList.SetHeaderHeight(AValue: Integer);
begin
  if FHeaderHeight = AValue then
    Exit;
  FHeaderHeight := AValue;
  Invalidate;
end;

function TZPromptList.HitRow(X, Y: Integer): Integer;
var
  Idx: Integer;
begin
  Result := -1;
  if (X < 0) or (X >= ClientWidth) or (Y < FHeaderHeight) then
    Exit;
  Idx := (Y - FHeaderHeight) div FRowHeight;
  if (Idx >= 0) and (Idx < FRowCount) then
    Result := Idx;
end;

procedure TZPromptList.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  H: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  H := HitRow(X, Y);
  if H <> FHotRow then
  begin
    FHotRow := H;
    Invalidate;
  end;
end;

procedure TZPromptList.CMMouseLeave(var Msg: TLMessage);
begin
  if FHotRow <> -1 then
  begin
    FHotRow := -1;
    Invalidate;
  end;
end;

procedure TZPromptList.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Idx: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button <> mbLeft then
    Exit;
  SetFocus;
  Idx := HitRow(X, Y);
  if Idx >= 0 then
  begin
    SetRow(Idx + 1);
    if Assigned(FOnSelectionChange) then
      FOnSelectionChange(Self);
  end;
end;

procedure TZPromptList.KeyDown(var Key: Word; Shift: TShiftState);
var
  NewRow: Integer;
begin
  inherited KeyDown(Key, Shift);
  if FRowCount = 0 then
    Exit;
  NewRow := FRow;
  if Key = VK_DOWN then
    Inc(NewRow)
  else if Key = VK_UP then
    Dec(NewRow)
  else if Key = VK_HOME then
    NewRow := 1
  else if Key = VK_END then
    NewRow := FRowCount
  else
    Exit;
  if NewRow < 1 then
    NewRow := 1;
  if NewRow > FRowCount then
    NewRow := FRowCount;
  if NewRow <> FRow then
  begin
    SetRow(NewRow);
    if Assigned(FOnSelectionChange) then
      FOnSelectionChange(Self);
  end;
  Key := 0;
end;

procedure TZPromptList.Paint;
const
  ColUseW = 66;
  ColFavW = 74;
var
  W, H, I, Y, VisH, CX: Integer;
  P: TPromptPalette;
  BgC, TxtC, SubC, MutedC, AccentC, SoftC, BdgC: TZColor;
  Selected, Hovered: Boolean;
  TagsS, StarGlyph: string;
  TitleW: Single;
  SurfaceC: TZColor;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;
  P := GPromptPalette;
  FSurface.Resize(W, H);
  FSurface.BeginFrame;
  SurfaceC := PromptColor(P.Surface);
  FSurface.Clear(SurfaceC);

  { 表头 }
  TxtC := PromptColor(P.Text);
  SubC := PromptColor(P.Text2);
  MutedC := PromptColor(P.Muted);
  AccentC := PromptColor(P.Accent);
  SoftC := PromptColor(P.BorderSoft);
  FSurface.Text('提示词', 14, 9, W - ColUseW - ColFavW - 20, 11, MutedC, True, zaLeft, False);
  FSurface.Text('使用', W - ColFavW - ColUseW, 9, ColUseW, 11, MutedC, True, zaCenter, False);
  FSurface.Text('收藏', W - ColFavW, 9, ColFavW, 11, MutedC, True, zaCenter, False);
  FSurface.Line(0, FHeaderHeight - 0.5, W, FHeaderHeight - 0.5, SoftC, 1);

  if FRowCount = 0 then
  begin
    TitleW := FSurface.TextWidth('没有匹配的提示词', 13, True);
    FSurface.Text('没有匹配的提示词', (W - TitleW) / 2, (H + FHeaderHeight) / 2 - 26, TitleW + 4, 13, SubC, True, zaLeft, False);
    TitleW := FSurface.TextWidth('试试清空搜索词或切换标签筛选', 11.5, False);
    FSurface.Text('试试清空搜索词或切换标签筛选', (W - TitleW) / 2, (H + FHeaderHeight) / 2 + 2, TitleW + 4, 11.5, MutedC, False, zaLeft, False);
    FSurface.EndFrame(Canvas.Handle, 0, 0);
    Exit;
  end;

  VisH := H - FHeaderHeight;
  FSurface.PushClipRect(0, FHeaderHeight, W, H);
  for I := 0 to FRowCount - 1 do
  begin
    Y := FHeaderHeight + I * FRowHeight;
    if Y >= H then
      Break;
    Selected := (I + 1) = FRow;
    Hovered := (I + 1) = FHotRow;
    if Selected then
      BgC := PromptColor(P.Selection)
    else if Hovered then
      BgC := PromptColor(P.Hover)
    else
      BgC := SurfaceC;
    FSurface.FillRect(0, Y, W, FRowHeight, BgC);
    if Selected then
      FSurface.FillRect(0, Y, 3, FRowHeight, AccentC);

    { 标题 + 标签 }
    FSurface.Text(FRows[I].Title, 14, Y + 8, W - ColUseW - ColFavW - 22, 13, TxtC, True, zaLeft, True);
    TagsS := StringReplace(FRows[I].Tags, ',', ' · ', [rfReplaceAll]);
    if Trim(TagsS) = '' then
      TagsS := '无标签';
    FSurface.Text(TagsS, 14, Y + 30, W - ColUseW - ColFavW - 22, 11, MutedC, False, zaLeft, True);

    { 使用次数 }
    CX := W - ColFavW - ColUseW;
    if FRows[I].UseCount > 0 then
    begin
      BdgC := PromptColor(P.AccentSoft);
      FSurface.FillRoundRect(CX + (ColUseW - 34) / 2, Y + (FRowHeight - 22) / 2, 34, 22, 11, BdgC);
      FSurface.Text(IntToStr(FRows[I].UseCount), CX, Y + (FRowHeight - 12 * 1.32) / 2, ColUseW, 12, AccentC, True, zaCenter, False);
    end
    else
      FSurface.Text('0', CX, Y + (FRowHeight - 12 * 1.32) / 2, ColUseW, 12, MutedC, False, zaCenter, False);

    { 收藏星标 }
    CX := W - ColFavW;
    if FRows[I].Fav then
    begin
      StarGlyph := 'star';
      DrawPromptGlyph(FSurface, StarGlyph, CX + (ColFavW - 18) / 2, Y + (FRowHeight - 18) / 2, 18, AccentC, BgC);
    end
    else
      DrawPromptGlyph(FSurface, 'staro', CX + (ColFavW - 18) / 2, Y + (FRowHeight - 18) / 2, 18, MutedC, BgC);

    if not Selected then
      FSurface.Line(12, Y + FRowHeight - 0.5, W - 12, Y + FRowHeight - 0.5, SoftC, 1);
  end;
  FSurface.ResetClip;
  FSurface.EndFrame(Canvas.Handle, 0, 0);
end;

initialization
  RegisterClasses([TZPromptButton, TZPromptCard, TZPromptDialogHeader, TZPromptRail,
    TZPromptGlyph, TZPromptLogoTile, TZPromptDivider, TZPromptPill, TZPromptList]);
end.
