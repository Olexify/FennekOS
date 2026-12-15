#!/usr/bin/env bash
# Prototype only (throwaway branch): two sandboxed programs at once, and a private X screen each.
set -uo pipefail
useradd -m -d /var/home/tester tester 2>/dev/null || useradd -M -d /var/home/tester tester 2>/dev/null; mkdir -p /var/home/tester; chown -R tester: /var/home/tester
systemd-machine-id-setup
dnf -y -q install xwayland-satellite xwininfo xrdb xprop xdpyinfo wl-clipboard spectacle >/dev/null 2>&1; chmod 777 /out; rpm -q xwayland-satellite
mkdir -p /tmp/.X11-unix /tmp/stub; chmod 1777 /tmp/.X11-unix; printf '#!/bin/sh\nexit 0\n' >/tmp/stub/kdialog; chmod +x /tmp/stub/kdialog
cp /usr/bin/fennek-run-exe /tmp/run-old
sed -i 's#"--ro-bind-try", "/tmp/.X11-unix", "/tmp/.X11-unix"#"--ro-bind-try", "/tmp/.X11-unix/X" + display_env["DISPLAY"][1:], "/tmp/.X11-unix/X" + display_env["DISPLAY"][1:]#' /tmp/run-old
install -m755 /sf/usr/bin/fennek-run-exe /tmp/run-cur; install -m755 /sf/usr/libexec/fennek-wine-scale /usr/libexec/fennek-wine-scale; /tmp/run-cur --selftest
sed 's#"--unsetenv", "DBUS_SESSION_BUS_ADDRESS"#"--setenv", "DBUS_SESSION_BUS_ADDRESS", "disabled:"#' /tmp/run-cur >/tmp/run-fix
sed 's#"--ro-bind-try", "/tmp/.X11-unix", "/tmp/.X11-unix"#"--ro-bind-try", "/tmp/.X11-unix/X" + display_env["DISPLAY"][1:], "/tmp/.X11-unix/X" + display_env["DISPLAY"][1:]#' /tmp/run-fix >/tmp/run-own
chmod +x /tmp/run-*; diff /tmp/run-cur /tmp/run-own
cat >/tmp/t.sh <<'E2'
export XDG_RUNTIME_DIR=/tmp/xdg-tester LIBGL_ALWAYS_SOFTWARE=1 PATH=/tmp/stub:$PATH KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 QT_QPA_PLATFORM=wayland
mkdir -p ~/Downloads; cp /fixtures/gui.exe ~/Downloads/one.exe; say() { echo "[$(date +%T)] $*"; }
for scale in 2; do
  kwin_wayland --virtual --width 2560 --height 1600 --scale $scale --no-lockscreen --xwayland --socket wl-$scale >/tmp/kwin$scale.log 2>&1 & k=$!
  sleep 12; export WAYLAND_DISPLAY=wl-$scale
  timeout 20 kscreen-doctor output.1.scale.$scale 2>&1 | tail -2; sleep 3; timeout 20 kscreen-doctor -o 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E 'Output|Scale|Geometry'; echo "kwinrc scale now: $(kreadconfig6 --file kwinrc --group Xwayland --key Scale)"
  old=:$(pgrep -u tester -a Xwayland | grep -oE ' :[0-9]+ ' | tr -d ' :' | head -1); [ "$old" = : ] && old=:$(ls /tmp/.X11-unix | grep -vE 'X2.$' | sed 's/X//' | tail -1)
  xwayland-satellite :2$scale >/tmp/sat$scale.log 2>&1 & s=$!; sleep 3; say "scale $scale up, shared $old"; ls /tmp/.X11-unix | xargs
  { DISPLAY=:22 timeout -k 5 400 /tmp/run-old --sandbox ~/Downloads/one.exe 'Z:\var\home\tester\Shared\out.txt' </dev/null >/tmp/one.log 2>&1; say "warm up exit $?"; }
  auth=$(ls $XDG_RUNTIME_DIR/xauth_* 2>/dev/null | head -1)
  echo "kwinrc scale: $(kreadconfig6 --file kwinrc --group Xwayland --key Scale)"; grep -H LogPixels ~/.local/share/fennek/sandboxes/*/home/prefix/user.reg
  for d in :2$scale; do
    unset XA; [ "$d" = "$old" ] && XA=$auth; x() { XAUTHORITY=${XA:-/dev/null} DISPLAY=$d timeout 5 "$@"; }
    echo "Xft.dpi: $((96*scale))" | x xrdb -nocpp -merge; echo "$d: $(x xrdb -query | xargs)"
    for how in old-window window full; do
    run=/tmp/run-own; [ $how = old-window ] && run=/tmp/run-old
    printf secret-$scale | timeout 100 wl-copy 2>/dev/null &
    what=own; [ "$d" = "$old" ] && what=shared
    DISPLAY=$d timeout -k 5 200 $run --sandbox ~/Downloads/one.exe 'Z:\var\home\tester\Shared\out.txt' ${how#old-} </dev/null >/tmp/one.log 2>&1 & g=$!
    for i in $(seq 25); do x xwininfo -root -tree 2>/dev/null | grep -q '"Fennek"' && break; sleep 1; done; sleep 5
    say taking picture; timeout -k 2 20 spectacle -b -n -f -o /out/scale$scale-$what-$how.png >/tmp/spec.log 2>&1
    xw=$(x xwininfo -root -tree 2>/dev/null | grep '"Fennek"' | grep -oE '[0-9]+x[0-9]+[+-].*' | head -1); xd=$(x xdpyinfo 2>/dev/null | awk '/dimensions/{print $2}')
    wait $g; echo "RESULT scale=$scale $what($d) $how exit=$? X=$xd win=$xw | $(cat ~/Sandbox/one-*/out.txt 2>/dev/null || echo MISSING)"; rm -f ~/Sandbox/*/out.txt
  done; done
  cp ~/Downloads/one.exe ~/Downloads/two.exe; printf x >>~/Downloads/two.exe; DISPLAY=:22 timeout -k 5 200 /tmp/run-own --sandbox ~/Downloads/two.exe 'Z:\var\home\tester\Shared\out.txt' </dev/null >/tmp/two.log 2>&1
  echo "RESULT first start exit=$? | $(cat ~/Sandbox/two-*/out.txt)"; grep -H LogPixels ~/.local/share/fennek/sandboxes/*/home/prefix/user.reg
  kill $s $k; sleep 3
done
ls -l /out; tail -3 /tmp/spec.log; tail -5 /tmp/sat2.log | cut -c1-180
E2
install -d -m 700 -o tester /tmp/xdg-tester
su tester -c 'XDG_RUNTIME_DIR=/tmp/xdg-tester timeout -k 5 1500 dbus-run-session bash /tmp/t.sh </dev/null'; pkill -KILL -u tester; echo prototype done
