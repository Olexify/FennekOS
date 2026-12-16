# First-run wizard: the dark colours before its session starts. fennek-first-login chooses the scheme properly a moment
# later, but the wizard's window is open by then and keeps the colours it started with.
if [ "${USER:-}" = plasma-setup ] && [ ! -e "${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals" ]; then
    mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}"
    sed '/^\[General\]/,/^$/d' /usr/share/color-schemes/FennekDark.colors >"${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals"
fi
