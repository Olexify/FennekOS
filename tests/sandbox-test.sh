#!/usr/bin/env bash
# Prototype only (throwaway branch): two sandboxed programs at once, and a private X screen each.
set -uo pipefail
useradd -m -d /var/home/tester tester 2>/dev/null || useradd -M -d /var/home/tester tester 2>/dev/null; mkdir -p /var/home/tester; chown -R tester: /var/home/tester
systemd-machine-id-setup
dnf -y -q install xwayland-satellite xwininfo xprop xdpyinfo >/dev/null 2>&1; rpm -q xwayland-satellite
mkdir -p /tmp/.X11-unix /tmp/stub; chmod 1777 /tmp/.X11-unix; printf '#!/bin/sh\nexit 0\n' >/tmp/stub/kdialog; chmod +x /tmp/stub/kdialog
cp /usr/bin/fennek-run-exe /tmp/run-cur
sed 's#"--unsetenv", "DBUS_SESSION_BUS_ADDRESS"#"--setenv", "DBUS_SESSION_BUS_ADDRESS", "disabled:"#' /tmp/run-cur >/tmp/run-fix
sed 's#"--ro-bind-try", "/tmp/.X11-unix", "/tmp/.X11-unix"#"--ro-bind-try", "/tmp/.X11-unix/X" + display_env["DISPLAY"][1:], "/tmp/.X11-unix/X" + display_env["DISPLAY"][1:]#' /tmp/run-fix >/tmp/run-own
chmod +x /tmp/run-*; diff /tmp/run-cur /tmp/run-own
cat >/tmp/t.sh <<'E2'
export XDG_RUNTIME_DIR=/tmp/xdg-tester LIBGL_ALWAYS_SOFTWARE=1 PATH=/tmp/stub:$PATH
echo "outside bus: ${DBUS_SESSION_BUS_ADDRESS%%,*}"
kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen --xwayland --socket wayland-fennek >/tmp/kwin.log 2>&1 &
sleep 12; export WAYLAND_DISPLAY=wayland-fennek
for n in 21 22 23 24; do xwayland-satellite :$n >/tmp/sat$n.log 2>&1 & done; sleep 3
mkdir -p ~/Downloads; cp /fixtures/gui.exe ~/Downloads/one.exe; cp /fixtures/gui.exe ~/Downloads/two.exe; printf x >>~/Downloads/two.exe
go() { # script display program
  DISPLAY=:$2 timeout -k 5 300 $1 --sandbox ~/Downloads/$3.exe 'Z:\var\home\tester\Shared\out.txt' </dev/null >/tmp/$3.log 2>&1; echo "   $3 on :$2 exit $? out=$(cat ~/Sandbox/$3-*/out.txt 2>/dev/null || echo MISSING) $(grep -m1 -o "bwrap: .*" /tmp/$3.log)"; rm -f ~/Sandbox/*/out.txt; }
see() { for d in "$@"; do echo "   windows on :$d: $(DISPLAY=:$d timeout 10 xwininfo -root -tree 2>&1 | grep -cE '"Fennek"')"; done; }
bus() { echo "   bus on :$1: $(DISPLAY=:$1 xprop -root 2>/dev/null | grep -ciE 'dbus|AT_SPI') props, $(DISPLAY=:$1 xwininfo -root -tree | grep -ci dbus) windows; daemons: $(pgrep -u tester -c dbus-daemon)"; }
echo "== warm up, each alone, current script"; go /tmp/run-cur 21 one; go /tmp/run-cur 21 two
for s in cur fix; do for round in 1 2; do echo "== $s: both at once on one screen (round $round)"; go /tmp/run-$s 23 one & a=$!; sleep 12; bus 23; go /tmp/run-$s 23 two & b=$!; sleep 10; see 23; wait $a $b; done; done
echo "== own: each its own screen"; go /tmp/run-own 21 one & a=$!; go /tmp/run-own 22 two & b=$!; for i in 1 2 3; do sleep 7; see 21 22 0 1; done; wait $a $b
for f in one two; do echo "== $f.log"; tail -6 /tmp/$f.log | cut -c1-200; done
kill $(jobs -p) 2>/dev/null
E2
install -d -m 700 -o tester /tmp/xdg-tester
su tester -c 'XDG_RUNTIME_DIR=/tmp/xdg-tester timeout -k 5 1500 dbus-run-session bash /tmp/t.sh </dev/null'; pkill -KILL -u tester; echo prototype done
