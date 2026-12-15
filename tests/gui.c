/* A window for 25 seconds, then a file, then the end. */
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
int WINAPI WinMain(HINSTANCE h, HINSTANCE p, LPSTR c, int n) {
    HWND w = CreateWindowA("STATIC", "Fennek", WS_OVERLAPPEDWINDOW | WS_VISIBLE, 50, 50, 400, 300, 0, 0, h, 0);
    SetTimer(w, 1, 25000, 0);
    MSG m; while (GetMessageA(&m, 0, 0, 0) > 0) { if (m.message == WM_TIMER) break; DispatchMessageA(&m); }
    FILE *f = fopen(__argv[1], "w"); if (f) { fprintf(f, "window %d\n", w != 0); fclose(f); }
    return 0;
}
