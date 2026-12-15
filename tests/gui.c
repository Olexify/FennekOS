/* argv: out-file [full]. A red-on-white window, 20 s; writes what the program thinks the screen is, and what it could paste. */
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int WINAPI WinMain(HINSTANCE h, HINSTANCE p, LPSTR c, int n) {
    int full = __argc > 2 && !strcmp(__argv[2], "full"), sw = GetSystemMetrics(SM_CXSCREEN), sh = GetSystemMetrics(SM_CYSCREEN);
    HWND w = full ? CreateWindowA("STATIC", "Fennek", WS_POPUP | WS_VISIBLE, 0, 0, sw, sh, 0, 0, h, 0)
                  : CreateWindowA("STATIC", "Fennek", WS_OVERLAPPEDWINDOW | WS_VISIBLE, 100, 100, 600, 400, 0, 0, h, 0);
    CreateWindowA("BUTTON", "A button with text 12345", WS_CHILD | WS_VISIBLE, 20, 20, 300, 40, w, 0, h, 0);
    SetTimer(w, 1, 20000, 0);
    MSG m; while (GetMessageA(&m, 0, 0, 0) > 0) { if (m.message == WM_TIMER) break; TranslateMessage(&m); DispatchMessageA(&m); }
    RECT r; GetWindowRect(w, &r); char clip[64] = "-"; HANDLE d;
    if (OpenClipboard(w)) { d = GetClipboardData(CF_TEXT); if (d) { strncpy(clip, GlobalLock(d), 63); GlobalUnlock(d); } CloseClipboard(); }
    HDC dc = GetDC(0); FILE *f = fopen(__argv[1], "w");
    if (f) { fprintf(f, "screen %dx%d dpi %d window %ld,%ld %ldx%ld focus %d clip %s", sw, sh, GetDeviceCaps(dc, LOGPIXELSX), r.left, r.top, r.right - r.left, r.bottom - r.top, GetForegroundWindow() == w, clip); fclose(f); }
    return 0;
}
