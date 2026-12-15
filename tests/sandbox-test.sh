#!/usr/bin/env bash
# Integration test for fennek-run-exe auto-containment. Runs inside the Fennek OS image (privileged, for bwrap):
#   docker run --rm --privileged -v fennek-umu-test:/var/home -v <dir with probe.exe>:/fixtures:ro \
#     -v ./tests/sandbox-test.sh:/t.sh:ro fennek:dev bash /t.sh
# First run downloads the Proton runtime (~1-2 GB) into the volume.
set -euo pipefail
id tester >/dev/null 2>&1 || useradd -m -d /var/home/tester tester 2>/dev/null || useradd -M -d /var/home/tester tester
chown -R tester: /var/home/tester

# A screen, as on a real PC: without one, Proton 11 never opens a window and never ends.
command -v Xvfb >/dev/null || dnf -y -q install xorg-x11-server-Xvfb >/dev/null 2>&1 || true
mkdir -p /tmp/.X11-unix && chmod 1777 /tmp/.X11-unix
su tester -c 'exec Xvfb :9 -ac -screen 0 1280x800x24' >/tmp/xvfb.log 2>&1 &
for _ in $(seq 20); do [ -S /tmp/.X11-unix/X9 ] && break; sleep 1; done
[ -S /tmp/.X11-unix/X9 ] || { echo "FAIL: the test's own screen didn't start"; tail -5 /tmp/xvfb.log; exit 1; }
mkdir -p /tmp/stub && printf '#!/bin/sh\nexit 0\n' >/tmp/stub/kdialog && chmod +x /tmp/stub/kdialog   # nobody here to click a message away

# In a file, not on stdin: a program it starts could read the rest of the script, and it would end without a word.
cat >/tmp/inner.sh <<'EOF'
set -euo pipefail
export DISPLAY=:9 PATH=/tmp/stub:$PATH XDG_RUNTIME_DIR=/tmp/xdg-tester UMU_LOG=debug; mkdir -p -m 700 "$XDG_RUNTIME_DIR"   # umu says what it does when a setup fails
win() { echo "Z:$(echo "$1" | tr / '\\')"; }   # Linux path -> Wine path
echo "top secret" > ~/secret.txt
mkdir -p ~/Downloads && cp /fixtures/probe.exe ~/Downloads/probe.exe
rm -rf ~/Sandbox ~/trusted-result.txt ~/.config/fennek/offline-exes ~/.config/fennek/old-exe-records
id=$(sha256sum ~/Downloads/probe.exe | cut -c1-16)   # each program gets ~/Sandbox/<name>-<id>

# A program on record from before the long names keeps its files: ~/Sandbox/probe-<first 8> moves to the long name,
# a link stays at the old one.
old=~/Sandbox/probe-${id:0:8}
mkdir -p "$old" ~/.config/fennek && echo mine > "$old/mine.txt"
printf '%s\t%s\n' "$(sha256sum ~/Downloads/probe.exe | cut -d' ' -f1)" ~/Downloads/probe.exe > ~/.config/fennek/exe-names

mkdir -p ~/Documents ~/.config
echo 'XDG_DOCUMENTS_DIR="$HOME/Documents"' > ~/.config/user-dirs.dirs

kwriteconfig6 --file kwinrc --group Xwayland --key Scale 2   # as KWin leaves it on a screen at 200 %

# Sandboxed: its $HOME/Shared is the real ~/Sandbox/probe-<id>; the real ~/secret.txt must be invisible.
fennek-run-exe --sandbox ~/Downloads/probe.exe "$(win "$HOME/Shared/result.txt")" "$(win "$HOME/secret.txt")" >/tmp/sandboxed.log 2>&1 || true
fennek-run-exe --trusted ~/Downloads/probe.exe "$(win "$HOME/trusted-result.txt")" "$(win "$HOME/secret.txt")" >/tmp/trusted.log 2>&1 || true
box=~/Sandbox/probe-$id

ls -d ~/.local/share/umu/compatibilitytools/*roton* ~/.local/share/Steam/compatibilitytools.d/*roton* 2>/dev/null | sed "s|.*/|Proton: |" || true
echo "== sandboxed =="; cat "$box/result.txt" 2>/dev/null || { echo "FAIL: sandboxed run wrote no result"; grep -v "__main__:78" /tmp/sandboxed.log | tail -40; exit 1; }
echo "== trusted ==";   cat ~/trusted-result.txt 2>/dev/null || { echo "FAIL: trusted run wrote no result"; tail -20 /tmp/trusted.log; exit 1; }
grep -q "^BLOCKED " "$box/result.txt" || { echo "FAIL: sandboxed program could read the secret"; exit 1; }
grep -q "^OK " ~/trusted-result.txt   || { echo "FAIL: trusted program couldn't read the secret"; exit 1; }
[ -e "$box/mine.txt" ] && [ -L "$old" ] || { echo "FAIL: the old short-named folder didn't move to the long name"; exit 1; }
for p in ~/.local/share/fennek/sandboxes/probe-$id/home/prefix ~/Games/umu/umu-default; do
    grep -q '^"LogPixels"=dword:000000c0' "$p/user.reg" || { echo "FAIL: programs are tiny on a 200 % screen ($p)"; exit 1; }
done
echo "programs get the screen's size"

# What it saves to Documents: in its folder under Sandbox, or your own Documents if you trust it. No empty folders of Proton's.
letter='C:\users\steamuser\Documents\letter.txt'
fennek-run-exe --sandbox ~/Downloads/probe.exe "$letter" >/tmp/letter.log 2>&1 || true
[ -e "$box/Documents/letter.txt" ] || { echo "FAIL: sandboxed Documents isn't under Sandbox"; tail -20 /tmp/letter.log; exit 1; }
[ ! -e "$box/Documents/Music" ]    || { echo "FAIL: Proton's empty folders stayed in Documents"; exit 1; }
fennek-run-exe --trusted ~/Downloads/probe.exe "$letter" >/tmp/letter2.log 2>&1 || true
[ -e ~/Documents/letter.txt ]      || { echo "FAIL: trusted Documents isn't the real one"; tail -20 /tmp/letter2.log; exit 1; }
[ ! -e ~/Documents/Music ]         || { echo "FAIL: Proton's empty folders landed in the real Documents"; exit 1; }
echo "saved files land in the right place"

# A program placed inside its own folder runs from there (portable apps that need their files).
cp ~/Downloads/probe.exe "$box/probe.exe"; rm -f "$box/from-shared.txt"
fennek-run-exe --sandbox "$box/probe.exe" "$(win "$HOME/Shared/from-shared.txt")" >/tmp/inbox.log 2>&1 || true
[ -e "$box/from-shared.txt" ] || { echo "FAIL: program in its own folder didn't run"; tail -20 /tmp/inbox.log; exit 1; }
# The same through the old name, as a shortcut made before the move does.
rm -f "$box/from-shared.txt"
fennek-run-exe --sandbox "$old/probe.exe" "$(win "$HOME/Shared/from-shared.txt")" >/tmp/oldname.log 2>&1 || true
[ -e "$box/from-shared.txt" ] || { echo "FAIL: program didn't run through the old folder name"; tail -20 /tmp/oldname.log; exit 1; }

# Another .exe in that folder runs in the same sandbox, and from there a file beside it opens by its plain name.
echo beside > "$box/sibling.txt"; cp ~/Downloads/probe.exe "$box/other.exe"; printf x >> "$box/other.exe"; rm -f "$box/beside.txt"
fennek-run-exe --sandbox "$box/other.exe" "$(win "$HOME/Shared/beside.txt")" sibling.txt >/tmp/beside.log 2>&1 || true
grep -q "^OK " "$box/beside.txt" || { echo "FAIL: a file beside the program wasn't found"; tail -20 /tmp/beside.log; exit 1; }

# Firewall-blocked sandboxed program: runs with no network at all (no pasta) and still works.
mkdir -p ~/.config/fennek && sha256sum ~/Downloads/probe.exe | cut -d' ' -f1 > ~/.config/fennek/offline-exes
rm -f "$box/offline.txt"
fennek-run-exe --sandbox ~/Downloads/probe.exe "$(win "$HOME/Shared/offline.txt")" >/tmp/offline.log 2>&1 || true
[ -e "$box/offline.txt" ] || { echo "FAIL: offline (firewall-blocked) sandbox didn't run"; tail -20 /tmp/offline.log; exit 1; }
rm ~/.config/fennek/offline-exes

# Regression: a download named '...exe' once made "Shared" = ~/Sandbox/.. = the real home (sandbox escape).
cp ~/Downloads/probe.exe ~/Downloads/...exe; rm -f ~/escaped.txt
fennek-run-exe --sandbox ~/Downloads/...exe "$(win "$HOME/Shared/escaped.txt")" >/tmp/dots.log 2>&1 || true
[ ! -e ~/escaped.txt ]                       || { echo "FAIL: '...exe' wrote into the real home"; exit 1; }
[ -e ~/Sandbox/program-$id/escaped.txt ]     || { echo "FAIL: '...exe' didn't run in ~/Sandbox/program-$id"; tail -20 /tmp/dots.log; exit 1; }
# Network, with the launcher's exact pasta flags: internet + DNS work, host-loopback services don't.
python3 -m http.server 8765 --bind 127.0.0.1 >/dev/null 2>&1 & srv=$!
sleep 1
mapfile -d '' -t cfg < <(python3 - <<'PY'
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("fre", "/usr/bin/fennek-run-exe")
m = importlib.util.module_from_spec(importlib.util.spec_from_loader("fre", loader)); loader.exec_module(m)
sys.stdout.write("\0".join([m.SANDBOX_DNS, *m.PASTA]) + "\0")
PY
)
DNS=${cfg[0]}; PASTA=("${cfg[@]:1}")
echo "nameserver $DNS" > /tmp/resolv.test
outer=$(readlink /proc/self/ns/net)
net=$("${PASTA[@]}" -- bwrap --dev-bind / / --ro-bind /tmp/resolv.test "$(realpath /etc/resolv.conf)" env OUTER="$outer" bash -c '
    [ "$(readlink /proc/self/ns/net)" != "$OUTER" ] && echo OWN-NETNS
    gw=$(ip route | awk "/default/ {print \$3; exit}")
    curl -s -m 3 -o /dev/null "http://$gw:8765" && echo "LEAK-gateway"
    curl -s -m 3 -o /dev/null http://127.0.0.1:8765 && echo "LEAK-loopback"
    getent hosts example.com >/dev/null && echo DNS-OK
    [ "$(curl -s -m 15 -o /dev/null -w "%{http_code}" https://example.com)" = 200 ] && echo NET-OK' 2>&1) || true   # its last check failing is reported below, not an exit without a word
kill $srv
echo "== network =="; echo "$net"
grep -q OWN-NETNS <<<"$net" || { echo "FAIL: network check didn't run inside pasta"; exit 1; }
! grep -q LEAK <<<"$net"   || { echo "FAIL: sandbox reached a host-loopback service"; exit 1; }
grep -q DNS-OK <<<"$net"   || { echo "FAIL: no DNS in the sandbox"; exit 1; }
grep -q NET-OK <<<"$net"   || { echo "FAIL: no internet in the sandbox"; exit 1; }
echo "sandbox test passed"
EOF
# All of it takes a few minutes. Stuck after 15: say where (the programs still running, the end of each log) and stop.
{
    sleep 900
    echo "FAIL: stuck for 15 minutes"
    ps -eo pid,ppid,user,etimes,stat,wchan:24,args --forest | cut -c1-220
    for log in /tmp/*.log; do echo "== $log"; tail -25 "$log" | cut -c1-300; done
    pkill -KILL -u tester
} &
su tester -c 'bash /tmp/inner.sh </dev/null'
