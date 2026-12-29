# -*- coding: utf-8 -*-
"""列出可见顶层窗口（标题/类名/进程/位置），可选按标题子串截取单窗口客户区。
用法：
  python winscan.py
  python winscan.py --shot "Z-Prompt Studio" out.png
"""
import ctypes, ctypes.wintypes as wt, sys, os

user32 = ctypes.windll.user32
gdi32 = ctypes.windll.gdi32
PROCESS_QUERY = 0x0400


def enum_windows():
    res = []
    EnumProc = ctypes.WINFUNCTYPE(ctypes.c_bool, wt.HWND, wt.LPARAM)

    def cb(hwnd, lparam):
        if not user32.IsWindowVisible(hwnd):
            return True
        n = user32.GetWindowTextLengthW(hwnd)
        buf = ctypes.create_unicode_buffer(n + 2)
        user32.GetWindowTextW(hwnd, buf, n + 2)
        cls = ctypes.create_unicode_buffer(256)
        user32.GetClassNameW(hwnd, cls, 256)
        pid = wt.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
        r = wt.RECT()
        user32.GetWindowRect(hwnd, ctypes.byref(r))
        res.append((hwnd, buf.value, cls.value, pid.value, (r.left, r.top, r.right, r.bottom)))
        return True

    user32.EnumWindows(EnumProc(cb), 0)
    return res


def find_window(substr):
    cands = [w for w in enum_windows() if substr in w[1]]
    if not cands:
        return None
    cands.sort(key=lambda w: (w[3] != os.getpid()))
    return cands[0][0]


def capture_client(hwnd, path):
    from PIL import Image
    r = wt.RECT()
    user32.GetClientRect(hwnd, ctypes.byref(r))
    w, h = r.right - r.left, r.bottom - r.top
    if w <= 0 or h <= 0:
        return False
    hdc = user32.GetDC(hwnd)
    mem = gdi32.CreateCompatibleDC(hdc)
    bmp = gdi32.CreateCompatibleBitmap(hdc, w, h)
    gdi32.SelectObject(mem, bmp)
    # PrintWindow with PW_CLIENTONLY|PW_RENDERFULLCONTENT
    ok = user32.PrintWindow(hwnd, mem, 3)
    class BITMAPINFOHEADER(ctypes.Structure):
        _fields_ = [("biSize", wt.DWORD), ("biWidth", wt.LONG), ("biHeight", wt.LONG),
                    ("biPlanes", wt.WORD), ("biBitCount", wt.WORD), ("biCompression", wt.DWORD),
                    ("biSizeImage", wt.DWORD), ("biXPelsPerMeter", wt.LONG),
                    ("biYPelsPerMeter", wt.LONG), ("biClrUsed", wt.DWORD), ("biClrImportant", wt.DWORD)]
    bi = BITMAPINFOHEADER()
    bi.biSize = ctypes.sizeof(BITMAPINFOHEADER)
    bi.biWidth = w
    bi.biHeight = -h
    bi.biPlanes = 1
    bi.biBitCount = 32
    buf = ctypes.create_string_buffer(w * h * 4)
    got = gdi32.GetDIBits(mem, bmp, 0, h, buf, ctypes.byref(bi), 0)
    gdi32.DeleteObject(bmp)
    gdi32.DeleteDC(mem)
    user32.ReleaseDC(hwnd, hdc)
    if not got and not ok:
        return False
    img = Image.frombuffer("RGBA", (w, h), buf, "raw", "BGRA", 0, 1).convert("RGB")
    img.save(path)
    return ok, got, w, h


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "--shot":
        sub, out = sys.argv[2], sys.argv[3]
        h = find_window(sub)
        if not h:
            print("window_not_found")
            sys.exit(2)
        print("capture", capture_client(h, out))
    else:
        for hwnd, title, cls, pid, rect in enum_windows():
            if title.strip():
                print(f"{hwnd} | pid={pid} | {cls} | {rect} | {title}")
