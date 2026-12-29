# -*- coding: utf-8 -*-
"""Z-Prompt Studio 真机键鼠端到端验收脚本。
真实鼠标点击 + 真实键盘输入（SendInput Unicode），配合 SQLite 数据核对与单窗口截图。
每一步都用 GetGUIThreadInfo/WM_GETTEXT 校验输入确实进入目标控件，遇到前台被抢会重试。
用法：python scripts/gui_e2e.py
"""
import ctypes
import ctypes.wintypes as wt
import os
import shutil
import sqlite3
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import winscan  # noqa: E402

ROOT = os.path.dirname(HERE)
EXE = os.path.join(ROOT, 'build', 'bin', 'laz', 'ZPromptStudio.exe')
DEMO = os.path.join(ROOT, 'build', 'demo_data')
E2E = os.path.join(ROOT, 'build', 'e2e_data')
OUT = os.path.join(ROOT, 'build', 'e2e')
DB = os.path.join(E2E, 'prompts.db')

user32 = ctypes.windll.user32
kernel32 = ctypes.windll.kernel32
ULONG_PTR = ctypes.c_size_t
MAIN = 0


class KEYBDINPUT(ctypes.Structure):
    _fields_ = [('wVk', wt.WORD), ('wScan', wt.WORD), ('dwFlags', wt.DWORD),
                ('time', wt.DWORD), ('dwExtraInfo', ULONG_PTR)]


class MOUSEINPUT(ctypes.Structure):
    _fields_ = [('dx', wt.LONG), ('dy', wt.LONG), ('mouseData', wt.DWORD),
                ('dwFlags', wt.DWORD), ('time', wt.DWORD), ('dwExtraInfo', ULONG_PTR)]


class HARDWAREINPUT(ctypes.Structure):
    _fields_ = [('uMsg', wt.DWORD), ('wParamL', wt.WORD), ('wParamH', wt.WORD)]


class _INPUTUNION(ctypes.Union):
    _fields_ = [('ki', KEYBDINPUT), ('mi', MOUSEINPUT), ('hi', HARDWAREINPUT)]


class INPUT(ctypes.Structure):
    _fields_ = [('type', wt.DWORD), ('u', _INPUTUNION)]


class GUITHREADINFO(ctypes.Structure):
    _fields_ = [('cbSize', wt.DWORD), ('flags', wt.DWORD), ('hwndActive', wt.HWND),
                ('hwndFocus', wt.HWND), ('hwndCapture', wt.HWND), ('hwndMenuOwner', wt.HWND),
                ('hwndMoveSize', wt.HWND), ('hwndCaret', wt.HWND), ('rcCaret', wt.RECT)]


RESULTS = []


def check(name, ok, detail=''):
    RESULTS.append((name, bool(ok), detail))
    print(('PASS ' if ok else 'FAIL ') + name + ((' | ' + str(detail)) if detail else ''))
    sys.stdout.flush()


def send_key(vk, up=False):
    inp = INPUT(type=1, u=_INPUTUNION(ki=KEYBDINPUT(vk, 0, 2 if up else 0, 0, 0)))
    user32.SendInput(1, ctypes.byref(inp), ctypes.sizeof(INPUT))


def send_char(ch):
    if ch == '\n':
        press(0x0D)
        return
    code = ord(ch)
    inp = INPUT(type=1, u=_INPUTUNION(ki=KEYBDINPUT(0, code, 4, 0, 0)))
    user32.SendInput(1, ctypes.byref(inp), ctypes.sizeof(INPUT))
    inp2 = INPUT(type=1, u=_INPUTUNION(ki=KEYBDINPUT(0, code, 6, 0, 0)))
    user32.SendInput(1, ctypes.byref(inp2), ctypes.sizeof(INPUT))
    time.sleep(0.015)


def type_text(s):
    for ch in s:
        send_char(ch)
    time.sleep(0.15)


def press(vk):
    send_key(vk)
    time.sleep(0.03)
    send_key(vk, True)
    time.sleep(0.06)


def ctrl_key(vk):
    send_key(0x11)
    time.sleep(0.03)
    send_key(vk)
    time.sleep(0.03)
    send_key(vk, True)
    time.sleep(0.03)
    send_key(0x11, True)
    time.sleep(0.12)


def title_of(h):
    n = user32.GetWindowTextLengthW(h)
    buf = ctypes.create_unicode_buffer(n + 2)
    user32.GetWindowTextW(h, buf, n + 2)
    return buf.value


def ensure_focus(hwnd, tries=10):
    for _ in range(tries):
        if user32.GetForegroundWindow() == hwnd:
            return True
        user32.ShowWindow(hwnd, 5)
        fg = user32.GetForegroundWindow()
        fg_thread = user32.GetWindowThreadProcessId(fg, None)
        cur_thread = kernel32.GetCurrentThreadId()
        user32.AttachThreadInput(cur_thread, fg_thread, True)
        user32.BringWindowToTop(hwnd)
        user32.SetForegroundWindow(hwnd)
        user32.AttachThreadInput(cur_thread, fg_thread, False)
        time.sleep(0.2)
    return user32.GetForegroundWindow() == hwnd


def click_screen(x, y, settle=0.25):
    user32.SetCursorPos(int(x), int(y))
    time.sleep(0.06)
    user32.mouse_event(2, 0, 0, 0, 0)
    time.sleep(0.04)
    user32.mouse_event(4, 0, 0, 0, 0)
    time.sleep(settle)


def click_client(hwnd, cx, cy, settle=0.3):
    ensure_focus(hwnd)
    pt = wt.POINT(0, 0)
    user32.ClientToScreen(hwnd, ctypes.byref(pt))
    click_screen(pt.x + cx, pt.y + cy, settle)


def click_until(hwnd, cx, cy, cond, tries=5, wait=0.5, what=''):
    """反复真实点击，直到 cond() 成立（前台可能被别的程序短暂抢走）。"""
    for i in range(tries):
        click_client(hwnd, cx, cy)
        time.sleep(wait)
        if cond():
            return True
        print('click retry %d %s' % (i, what))
        sys.stdout.flush()
        time.sleep(0.3)
    return False


def child_texts(hwnd):
    res = []
    handles = []
    EnumProc = ctypes.WINFUNCTYPE(ctypes.c_bool, wt.HWND, wt.LPARAM)

    def cb(h, lp):
        handles.append(h)
        return True

    user32.EnumChildWindows(hwnd, EnumProc(cb), 0)
    for h in handles:
        t = control_text(h)
        if t:
            res.append(t)
    return res


def clear_clipboard():
    user32.OpenClipboard.argtypes = [wt.HWND]
    if user32.OpenClipboard(None):
        try:
            user32.EmptyClipboard()
        finally:
            user32.CloseClipboard()


def focus_control(hwnd):
    tid = user32.GetWindowThreadProcessId(hwnd, None)
    gti = GUITHREADINFO()
    gti.cbSize = ctypes.sizeof(gti)
    if not user32.GetGUIThreadInfo(tid, ctypes.byref(gti)):
        return 0
    return gti.hwndFocus


def control_text(h):
    if not h:
        return ''
    n = user32.SendMessageW(h, 0x000E, 0, 0)
    if n <= 0:
        return ''
    buf = ctypes.create_unicode_buffer(n + 2)
    user32.SendMessageW(h, 0x000D, n + 1, buf)
    return buf.value


def fill_field(hwnd, cx, cy, text, clear=True, tries=4):
    """真实点击输入框 -> 键盘输入 -> 回读控件文本确认。"""
    for attempt in range(tries):
        if not ensure_focus(hwnd):
            time.sleep(0.3)
            continue
        click_client(hwnd, cx, cy, 0.2)
        if clear:
            ctrl_key(0x41)
            press(0x08)      # Delete
        type_text(text)
        time.sleep(0.2)
        cur = control_text(focus_control(hwnd))
        if cur == text:
            return True
        print('fill_field retry %d got=%r' % (attempt, cur[:30]))
        time.sleep(0.3)
    return False


def find_windows(substr):
    res = []
    EnumProc = ctypes.WINFUNCTYPE(ctypes.c_bool, wt.HWND, wt.LPARAM)

    def cb(hwnd, lp):
        if user32.IsWindowVisible(hwnd):
            n = user32.GetWindowTextLengthW(hwnd)
            if n > 0:
                buf = ctypes.create_unicode_buffer(n + 2)
                user32.GetWindowTextW(hwnd, buf, n + 2)
                if substr in buf.value:
                    res.append((hwnd, buf.value))
        return True

    user32.EnumWindows(EnumProc(cb), 0)
    return res


def wait_window(substr, timeout=6.0):
    t0 = time.time()
    while time.time() - t0 < timeout:
        w = find_windows(substr)
        if w:
            return w[0][0]
        time.sleep(0.15)
    return None


def shot(hwnd, name):
    path = os.path.join(OUT, name)
    try:
        winscan.capture_client(hwnd, path)
    except Exception as e:  # noqa: BLE001
        print('shot failed', name, e)


def db_query(sql, args=()):
    con = sqlite3.connect(DB, timeout=5)
    try:
        cur = con.execute(sql, args)
        rows = cur.fetchall()
    finally:
        con.close()
    return rows


def dialog_children(hwnd):
    res = []
    EnumProc = ctypes.WINFUNCTYPE(ctypes.c_bool, wt.HWND, wt.LPARAM)

    def cb(h, lp):
        n = user32.GetWindowTextLengthW(h)
        if n > 0:
            buf = ctypes.create_unicode_buffer(n + 2)
            user32.GetWindowTextW(h, buf, n + 2)
            res.append((h, buf.value))
        return True

    user32.EnumChildWindows(hwnd, EnumProc(cb), 0)
    return res


def click_child_by_text(hwnd, keys):
    for h, text in dialog_children(hwnd):
        if any(k in text for k in keys):
            r = wt.RECT()
            user32.GetWindowRect(h, ctypes.byref(r))
            ensure_focus(hwnd)
            click_screen((r.left + r.right) // 2, (r.top + r.bottom) // 2, 0.35)
            return text
    return None


def get_clipboard():
    CF_UNICODETEXT = 13
    user32.OpenClipboard.argtypes = [wt.HWND]
    user32.OpenClipboard.restype = wt.BOOL
    user32.CloseClipboard.restype = wt.BOOL
    user32.GetClipboardData.argtypes = [wt.UINT]
    user32.GetClipboardData.restype = wt.HANDLE
    kernel32.GlobalLock.argtypes = [wt.HANDLE]
    kernel32.GlobalLock.restype = ctypes.c_void_p
    kernel32.GlobalUnlock.argtypes = [wt.HANDLE]
    kernel32.GlobalUnlock.restype = wt.BOOL
    if not user32.OpenClipboard(None):
        return ''
    try:
        h = user32.GetClipboardData(CF_UNICODETEXT)
        if not h:
            return ''
        p = kernel32.GlobalLock(h)
        try:
            return ctypes.wstring_at(p) if p else ''
        finally:
            kernel32.GlobalUnlock(h)
    finally:
        user32.CloseClipboard()


def main():
    global MAIN
    os.makedirs(OUT, exist_ok=True)
    subprocess.run(['taskkill', '/IM', 'ZPromptStudio.exe', '/F'],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.6)
    if os.path.isdir(E2E):
        shutil.rmtree(E2E)
    shutil.copytree(DEMO, E2E)
    for junk in ('startup_trace.txt', 'store_trace.txt', 'core_trace.txt', 'last_error.txt'):
        p = os.path.join(E2E, junk)
        if os.path.exists(p):
            os.remove(p)

    proc = subprocess.Popen([EXE, '--data=' + E2E])
    hwnd = wait_window('本地提示词资产工作台', 12)
    check('window_open', hwnd is not None, hwnd)
    if not hwnd:
        return
    MAIN = hwnd
    ensure_focus(hwnd)
    time.sleep(1.2)
    shot(hwnd, 'e2e_01_start.png')
    base_count = db_query('SELECT COUNT(*) FROM prompts')[0][0]
    check('start_count_5', base_count == 5, base_count)

    # ---------- 1) 新建：真实点击 + 中文输入 + 保存 ----------
    click_client(hwnd, 404, 105)         # 新建
    time.sleep(0.2)
    ok1 = fill_field(hwnd, 700, 136, 'E2E测试标题')
    ok2 = fill_field(hwnd, 560, 181, '测试,自动化')
    ok3 = fill_field(hwnd, 700, 380, 'E2E验收：请把 {{原文}} 改写成 {{风格}} 风格，输出三版。')
    check('typed_title', ok1)
    check('typed_tags', ok2)
    check('typed_body', ok3)
    shot(hwnd, 'e2e_02_typed.png')

    def saved_rows():
        return db_query('SELECT id,title,body,tags,source FROM prompts WHERE title=?', ('E2E测试标题',))

    click_client(hwnd, 538, 226)         # 保存
    time.sleep(0.5)
    if not saved_rows():
        click_until(hwnd, 538, 226, lambda: len(saved_rows()) == 1, what='保存')
    rows = saved_rows()
    check('new_saved', len(rows) == 1, (rows[0][2][:24] if rows else 'missing'))
    if rows:
        check('new_body', 'E2E验收' in rows[0][2] and '{{原文}}' in rows[0][2], rows[0][2][:30])
        check('new_tags', rows[0][3] == '测试,自动化', rows[0][3])
    new_id = rows[0][0] if rows else 0
    check('count_6', db_query('SELECT COUNT(*) FROM prompts')[0][0] == 6)
    shot(hwnd, 'e2e_03_saved.png')

    # ---------- 2) 收藏 ----------
    def fav_val():
        r = db_query('SELECT favorite FROM prompts WHERE id=?', (new_id,))
        return r[0][0] if r else -1

    click_until(hwnd, 644, 226, lambda: fav_val() == 1, what='收藏')
    check('favorite_on', fav_val() == 1, fav_val())
    click_until(hwnd, 644, 226, lambda: fav_val() == 0, what='取消收藏')
    check('favorite_off', fav_val() == 0, fav_val())

    # ---------- 3) 复制到剪贴板 ----------
    clear_clipboard()
    ok = click_until(hwnd, 748, 226, lambda: 'E2E验收' in get_clipboard(), what='复制')
    check('copy_clipboard', ok, get_clipboard()[:30])

    # ---------- 4) 填充变量对话框 ----------
    dlg = None
    for i in range(4):
        click_client(hwnd, 984, 226)     # 填充变量
        dlg = wait_window('填充变量', 2.5)
        if dlg:
            break
    check('vars_dialog_open', dlg is not None, dlg)
    if dlg:
        ensure_focus(dlg)
        time.sleep(0.4)
        shot(dlg, 'e2e_04_vars.png')
        user32.PostMessageW(dlg, 0x0010, 0, 0)  # WM_CLOSE
        time.sleep(0.5)

    # ---------- 5) 搜索 ----------
    ok = fill_field(hwnd, 560, 32, '周报')
    check('search_typed', ok)
    time.sleep(0.5)
    shot(hwnd, 'e2e_06_search.png')
    click_client(hwnd, 200, 196)         # 点第一条搜索结果
    time.sleep(0.4)
    shot(hwnd, 'e2e_07_search_selected.png')
    check('search_result_loaded', any('项目周报' in t for t in child_texts(hwnd)))

    # ---------- 6) 选“小红书文案”，规则润色 → 应用结果 → 保存 ----------
    fill_field(hwnd, 560, 32, '小红书')
    time.sleep(0.5)
    click_client(hwnd, 200, 196)
    time.sleep(0.4)
    check('row_selected_xhs', any(t == '小红书文案' for t in child_texts(hwnd)))
    before = db_query('SELECT body FROM prompts WHERE title=?', ('小红书文案',))
    before_body = before[0][0] if before else ''
    before_texts = child_texts(hwnd)

    def polished():
        cur = child_texts(hwnd)
        return len([t for t in cur if t not in before_texts and len(t) > 20]) > 0

    click_until(hwnd, 718, 595, polished, tries=4, wait=0.6, what='润色')
    shot(hwnd, 'e2e_08_polish.png')
    click_client(hwnd, 823, 595)         # 应用结果
    time.sleep(0.4)

    def body_changed():
        r = db_query('SELECT body FROM prompts WHERE title=?', ('小红书文案',))
        return bool(r) and r[0][0] != before_body

    click_client(hwnd, 538, 226)         # 保存
    time.sleep(0.5)
    if not body_changed():
        click_until(hwnd, 538, 226, body_changed, what='保存润色结果')
    after_res = db_query('SELECT body FROM prompts WHERE title=?', ('小红书文案',))
    after_body = after_res[0][0] if after_res else ''
    check('polish_applied_saved', after_body != before_body and len(after_body) > 0,
          (len(before_body), len(after_body)))
    shot(hwnd, 'e2e_09_polished_saved.png')

    # ---------- 7) 删除 + 确认弹窗 ----------
    conf = None
    for i in range(4):
        click_client(hwnd, 1098, 226)    # 删除
        conf = wait_window('删除提示词', 2.5)
        if conf:
            break
    check('delete_confirm_open', conf is not None, conf)
    if conf:
        okf = ensure_focus(conf)
        print('conf focus=%s fg=%s want=%s title=%r' % (okf, user32.GetForegroundWindow(), conf, title_of(user32.GetForegroundWindow())))
        time.sleep(0.4)
        shot(conf, 'e2e_10_confirm.png')
        # 自研中文确认对话框：主按钮（删除）在客户区约 (322,219)
        pt = wt.POINT(0, 0)
        user32.ClientToScreen(conf, ctypes.byref(pt))
        print('conf origin', pt.x, pt.y)
        for i in range(3):
            click_screen(pt.x + 322, pt.y + 219, 0.4)
            if not user32.IsWindowVisible(conf):
                break
        if user32.IsWindowVisible(conf):
            ensure_focus(conf)
            press(0x0D)                  # Enter → 默认按钮（删除）
            time.sleep(0.4)
        check('delete_confirm_closed', not user32.IsWindowVisible(conf))
        if user32.IsWindowVisible(conf):
            shot(conf, 'e2e_10_confirm_stuck.png')
    left = db_query('SELECT COUNT(*) FROM prompts WHERE title=?', ('小红书文案',))[0][0]
    check('deleted_from_db', left == 0, left)
    # 清空搜索看全量
    fill_field(hwnd, 560, 32, '', clear=True)
    time.sleep(0.5)
    total = db_query('SELECT COUNT(*) FROM prompts')[0][0]
    check('count_after_delete', total == 5, total)
    shot(hwnd, 'e2e_11_after_delete.png')

    # ---------- 8) 深色主题切换 ----------
    ini = os.path.join(E2E, 'settings.ini')

    def theme_is(val):
        if not os.path.exists(ini):
            return False
        return ('theme=' + val) in open(ini, 'r', encoding='utf-8', errors='ignore').read().lower()

    click_until(hwnd, 1114, 32, lambda: theme_is('dark'), what='深色主题')
    time.sleep(0.3)
    shot(hwnd, 'e2e_12_dark.png')
    ini_text = open(ini, 'r', encoding='utf-8', errors='ignore').read() if os.path.exists(ini) else ''
    check('theme_saved_dark', 'theme=dark' in ini_text.lower(), ini_text.replace('\n', ' | ')[:100])
    click_until(hwnd, 1114, 32, lambda: theme_is('light'), what='浅色主题')

    # ---------- 9) 设置对话框 ----------
    sd = None
    for i in range(4):
        click_client(hwnd, 1156, 32)     # 设置
        sd = wait_window('设置', 2.5)
        if sd:
            break
    check('settings_dialog_open', sd is not None, sd)
    if sd:
        ensure_focus(sd)
        time.sleep(0.5)
        shot(sd, 'e2e_13_settings.png')
        user32.PostMessageW(sd, 0x0010, 0, 0)
        time.sleep(0.5)

    # ---------- 10) 关闭窗口，确认程序退出且数据落盘 ----------
    ensure_focus(hwnd)
    user32.PostMessageW(hwnd, 0x0010, 0, 0)   # WM_CLOSE
    t0 = time.time()
    while proc.poll() is None and time.time() - t0 < 6:
        time.sleep(0.2)
    alive = proc.poll() is None
    if alive:
        proc.kill()
    check('app_exited', not alive)
    check('db_intact_after_exit', db_query('SELECT COUNT(*) FROM prompts')[0][0] == 5)

    fails = sum(1 for _, ok, _ in RESULTS if not ok)
    print('---')
    print('TOTAL=%d FAILS=%d' % (len(RESULTS), fails))
    print('E2E_OK' if fails == 0 else 'E2E_FAILED')


if __name__ == '__main__':
    main()