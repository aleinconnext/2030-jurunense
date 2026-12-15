# -*- coding: utf-8 -*-
"""Login F6 e bipa EANs no PDV (SendInput)."""
import ctypes
import subprocess
import time
from ctypes import wintypes

user32 = ctypes.windll.user32

INPUT_KEYBOARD = 1
KEYEVENTF_KEYUP = 0x0002
KEYEVENTF_UNICODE = 0x0004
VK_RETURN = 0x0D
VK_F6 = 0x75
VK_TAB = 0x09


class KEYBDINPUT(ctypes.Structure):
    _fields_ = (
        ('wVk', wintypes.WORD),
        ('wScan', wintypes.WORD),
        ('dwFlags', wintypes.DWORD),
        ('time', wintypes.DWORD),
        ('dwExtraInfo', ctypes.POINTER(ctypes.c_ulong)),
    )


class INPUT(ctypes.Structure):
    class _U(ctypes.Union):
        _fields_ = (('ki', KEYBDINPUT),)
    _anonymous_ = ('u',)
    _fields_ = (('type', wintypes.DWORD), ('u', _U))


def send_vk(vk, up=False):
    inp = INPUT()
    inp.type = INPUT_KEYBOARD
    inp.ki = KEYBDINPUT(vk, 0, KEYEVENTF_KEYUP if up else 0, 0, None)
    user32.SendInput(1, ctypes.byref(inp), ctypes.sizeof(INPUT))


def tap_vk(vk):
    send_vk(vk, False)
    send_vk(vk, True)


def type_unicode(text):
    for ch in text:
        inp = INPUT()
        inp.type = INPUT_KEYBOARD
        inp.ki = KEYBDINPUT(0, ord(ch), KEYEVENTF_UNICODE, 0, None)
        user32.SendInput(1, ctypes.byref(inp), ctypes.sizeof(INPUT))
        inp.ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP
        user32.SendInput(1, ctypes.byref(inp), ctypes.sizeof(INPUT))
        time.sleep(0.02)


def focus_pdv_title_contains(part):
    out = subprocess.check_output(
        'tasklist /FI "IMAGENAME eq PDV2030.exe" /FO CSV /NH',
        shell=True, text=True)
    pid = None
    for line in out.strip().splitlines():
        parts = [p.strip('"') for p in line.split('","')]
        if len(parts) >= 2:
            pid = int(parts[1])
    if not pid:
        raise SystemExit('PDV nao rodando')
    found = []
    WNDENUMPROC = ctypes.WINFUNCTYPE(ctypes.c_bool, wintypes.HWND, wintypes.LPARAM)

    def cb(hwnd, lparam):
        p = wintypes.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(p))
        if p.value == pid and user32.IsWindowVisible(hwnd):
            title = ctypes.create_unicode_buffer(512)
            user32.GetWindowTextW(hwnd, title, 512)
            rect = wintypes.RECT()
            user32.GetWindowRect(hwnd, ctypes.byref(rect))
            w = rect.right - rect.left
            h = rect.bottom - rect.top
            if w > 100 and h > 100:
                found.append((hwnd, title.value, w, h))
        return True

    user32.EnumWindows(WNDENUMPROC(cb), 0)
    for hwnd, title, w, h in found:
        if part.lower() in title.lower() or not part:
            user32.ShowWindow(hwnd, 9)
            user32.MoveWindow(hwnd, 80, 40, w, h, True)
            user32.SetForegroundWindow(hwnd)
            print('focus', title, w, h)
            return True
    print('janelas', found)
    return False


def main():
    if not focus_pdv_title_contains('Login'):
        focus_pdv_title_contains('')
    time.sleep(0.3)
    # Matricula ja pode estar 50; Tab para senha, senha vazia, F6
    tap_vk(VK_TAB)
    time.sleep(0.1)
    tap_vk(VK_F6)
    print('F6 enviado')
    time.sleep(4)
    # Tentar focar tela principal
    focus_pdv_title_contains('JURUNENSE')
    time.sleep(0.5)
    eans = [
        '7897547272129',
        '7896003821079',
        '7899811602502',
        '7898585360700',
        '7898411534725',
    ]
    for ean in eans:
        type_unicode(ean)
        time.sleep(0.1)
        tap_vk(VK_RETURN)
        print('bip', ean)
        time.sleep(1.2)


if __name__ == '__main__':
    main()
