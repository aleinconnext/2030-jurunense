# -*- coding: utf-8 -*-
import ctypes
import subprocess
from ctypes import wintypes

user32 = ctypes.windll.user32

out = subprocess.check_output(
    'tasklist /FI "IMAGENAME eq PDV2030.exe" /FO CSV /NH',
    shell=True, text=True)
print('tasklist:', out.strip())
pid = None
for line in out.strip().splitlines():
    parts = [p.strip('"') for p in line.split('","')]
    if len(parts) >= 2:
        pid = int(parts[1])
print('pid', pid)
if not pid:
    raise SystemExit(1)

WNDENUMPROC = ctypes.WINFUNCTYPE(ctypes.c_bool, wintypes.HWND, wintypes.LPARAM)
results = []


def cb(hwnd, lparam):
    p = wintypes.DWORD()
    user32.GetWindowThreadProcessId(hwnd, ctypes.byref(p))
    if p.value == pid:
        vis = bool(user32.IsWindowVisible(hwnd))
        title = ctypes.create_unicode_buffer(512)
        user32.GetWindowTextW(hwnd, title, 512)
        cls = ctypes.create_unicode_buffer(256)
        user32.GetClassNameW(hwnd, cls, 256)
        rect = wintypes.RECT()
        user32.GetWindowRect(hwnd, ctypes.byref(rect))
        w = rect.right - rect.left
        h = rect.bottom - rect.top
        results.append((int(hwnd), vis, title.value, cls.value, w, h, rect.left, rect.top))
        if vis and (w >= 50 or h >= 50 or title.value):
            user32.ShowWindow(hwnd, 9)
            nw = max(w, 500) if w > 0 else 500
            nh = max(h, 450) if h > 0 else 450
            user32.MoveWindow(hwnd, 80, 60, nw, nh, True)
            user32.SetForegroundWindow(hwnd)
            print('MOVED', title.value, cls.value, nw, nh)
    return True


user32.EnumWindows(WNDENUMPROC(cb), 0)
for r in results:
    print(r)
