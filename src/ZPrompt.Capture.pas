unit ZPrompt.Capture;

{ 单窗口客户区截图：只截取指定窗口自身的客户区，不截桌面、不截其他窗口。
  做法：把窗口 PrintWindow(客户区) 渲染到自建 32 位 DIB 内存位图，再写 PNG；
  全程不读取屏幕 DC，因此不会把覆盖在窗口上的其他程序画面带进截图。 }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  SysUtils, Classes, Graphics, Windows, Forms;

function CaptureClientToPng(AHandle: THandle; const AFileName: string): Boolean;

implementation

const
  PW_CLIENTONLY_ = $1;
  PW_RENDERFULLCONTENT_ = $2;
  PW_FLAGS_FULL = PW_CLIENTONLY_ or PW_RENDERFULLCONTENT_;
  PW_FLAGS_BASIC = PW_CLIENTONLY_;

function PrintWindow(hwnd: HWND; hdcBlt: HDC; nFlags: UINT): BOOL; stdcall; external 'user32' name 'PrintWindow';

function CaptureClientToPng(AHandle: THandle; const AFileName: string): Boolean;
var
  R: TRect;
  W, H, Y: Integer;
  Bmp: Graphics.TBitmap;
  Png: TPortableNetworkGraphic;
  RefDC, MemDC: HDC;
  MemBmp, OldObj: HGDIOBJ;
  Bits: Pointer;
  BI: TBitmapInfo;
  OK: BOOL;
  OutFile: string;
  Row: PByte;
begin
  Result := False;
  Bits := nil;
  if AHandle = 0 then
    Exit;
  if not IsWindow(AHandle) then
    Exit;
  if not Windows.GetClientRect(AHandle, R) then
    Exit;
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  if (W <= 0) or (H <= 0) then
    Exit;
  OutFile := ExpandFileName(AFileName);
  ForceDirectories(ExtractFileDir(OutFile));
  RefDC := GetDC(0);
  if RefDC = 0 then
    Exit;
  MemDC := CreateCompatibleDC(RefDC);
  if MemDC = 0 then
  begin
    ReleaseDC(0, RefDC);
    Exit;
  end;
  try
    FillChar(BI, SizeOf(BI), 0);
    BI.bmiHeader.biSize := SizeOf(TBitmapInfoHeader);
    BI.bmiHeader.biWidth := W;
    BI.bmiHeader.biHeight := -H;
    BI.bmiHeader.biPlanes := 1;
    BI.bmiHeader.biBitCount := 32;
    BI.bmiHeader.biCompression := BI_RGB;
    MemBmp := CreateDIBSection(RefDC, BI, DIB_RGB_COLORS, Bits, 0, 0);
    if (MemBmp = 0) or (Bits = nil) then
      Exit;
    try
      OldObj := SelectObject(MemDC, MemBmp);
      OK := PrintWindow(AHandle, MemDC, PW_FLAGS_FULL);
      if not OK then
        OK := PrintWindow(AHandle, MemDC, PW_FLAGS_BASIC);
      GdiFlush;
      SelectObject(MemDC, OldObj);
      if not OK then
        Exit;
      Bmp := Graphics.TBitmap.Create;
      try
        Bmp.PixelFormat := pf32bit;
        Bmp.SetSize(W, H);
        for Y := 0 to H - 1 do
        begin
          Row := PByte(PByte(Bits) + PtrUInt(Y) * PtrUInt(W) * 4);
          Move(Row^, Bmp.ScanLine[Y]^, W * 4);
        end;
        Png := TPortableNetworkGraphic.Create;
        try
          Png.Assign(Bmp);
          Png.SaveToFile(OutFile);
        finally
          Png.Free;
        end;
        Result := FileExists(OutFile);
      finally
        Bmp.Free;
      end;
    finally
      DeleteObject(MemBmp);
    end;
  finally
    DeleteDC(MemDC);
    ReleaseDC(0, RefDC);
  end;
end;

end.