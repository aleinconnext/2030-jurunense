# -*- coding: utf-8 -*-
import ctypes
import subprocess
from ctypes import wintypes

user32 = ctypes.windll.user32
pids = set()
out = subprocess.check_output(
    'tasklist /FI "IMAGENAME eq chrome.exe" /FO CSV /NH',
    shell=True, text=True)
for line in out.strip().splitlines():
    parts = [p.strip('"') for p in line.split('","')]
    if len(parts) >= 2:
        try:
            pids.add(int(parts[1]))
        except ValueError:
            pass
print('chrome pids', len(pids))
WNDENUMPROC = ctypes.WINFUNCTYPE(ctypes.c_bool, wintypes.HWND, wintypes.LPARAM)


def cb(hwnd, lparam):
    p = wintypes.DWORD()
    user32.GetWindowThreadProcessId(hwnd, ctypes.byref(p))
    if p.value in pids and user32.IsWindowVisible(hwnd):
        user32.ShowWindow(hwnd, 6)  # SW_MINIMIZE
    return True


user32.EnumWindows(WNDENUMPROC(cb), 0)
print('ok')
