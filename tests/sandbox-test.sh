#!/usr/bin/env bash
# Prototype only (throwaway branch): a private X screen per sandboxed program.
set -uo pipefail
useradd -m -d /var/home/tester tester 2>/dev/null || useradd -M -d /var/home/tester tester 2>/dev/null; mkdir -p /var/home/tester; chown -R tester: /var/home/tester
systemd-machine-id-setup
dnf -y -q install xwayland-satellite xwininfo xprop xdpyinfo 2>&1 | tail -3; rpm -q xwayland-satellite xorg-x11-server-Xwayland; rpm -q --qf '%{SIZE} bytes\n' xwayland-satellite
mkdir -p /tmp/.X11-unix /tmp/stub; chmod 1777 /tmp/.X11-unix; printf '#!/bin/sh\nexit 0\n' >/tmp/stub/kdialog; chmod +x /tmp/stub/kdialog
# the sandbox gets only its own screen's socket
sed 's#"--ro-bind-try", "/tmp/.X11-unix", "/tmp/.X11-unix"#"--ro-bind-try", "/tmp/.X11-unix/X21", "/tmp/.X11-unix/X21"#' /usr/bin/fennek-run-exe >/tmp/run-own; chmod +x /tmp/run-own; diff /usr/bin/fennek-run-exe /tmp/run-own
cat >/tmp/t.sh <<'E2'
export XDG_RUNTIME_DIR=/tmp/xdg-tester LIBGL_ALWAYS_SOFTWARE=1 PATH=/tmp/stub:$PATH; mkdir -p -m 700 $XDG_RUNTIME_DIR
dbus-run-session kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen --xwayland --socket wayland-fennek >/tmp/kwin.log 2>&1 &
sleep 12; export WAYLAND_DISPLAY=wayland-fennek
for n in 21 22; do s=$(date +%s%N); xwayland-satellite :$n >/tmp/sat$n.log 2>&1 & for i in $(seq 100); do DISPLAY=:$n xdpyinfo >/dev/null 2>&1 && break; sleep .1; done; echo "screen :$n ready after $(( ($(date +%s%N)-s)/1000000 )) ms (tries $i)"; done
ls -l /tmp/.X11-unix; ps -u tester -o rss,args | grep -iE 'satellite|Xwayland' | grep -v grep | cut -c1-160
mkdir -p ~/Downloads; cp /fixtures/gui.exe /fixtures/probe.exe ~/Downloads/
DISPLAY=:21 timeout -k 5 420 /tmp/run-own --sandbox ~/Downloads/gui.exe 'Z:\var\home\tester\Shared\out.txt' </dev/null >/tmp/gui.log 2>&1 & g=$!
for i in $(seq 200); do DISPLAY=:21 xwininfo -root -tree 2>/dev/null | grep -q '"Fennek"' && break; kill -0 $g 2>/dev/null || break; sleep 2; done
for d in 21 22 $(ls /tmp/.X11-unix | sed 's/X//' | grep -v '^2[12]$'); do echo "== windows on :$d"; DISPLAY=:$d timeout 10 xwininfo -root -tree 2>&1 | grep -E '"|error|unable' | cut -c1-140 | head -12; done
wait $g; echo "sandboxed window program: exit $?"; cat ~/Sandbox/gui-*/out.txt || echo "FAIL: no output"
for f in gui sat21 kwin; do echo "== $f.log"; tail -12 /tmp/$f.log | cut -c1-200; done
kill $(jobs -p) 2>/dev/null
E2
su tester -c 'timeout -k 5 900 bash /tmp/t.sh </dev/null'; pkill -KILL -u tester; echo prototype done
