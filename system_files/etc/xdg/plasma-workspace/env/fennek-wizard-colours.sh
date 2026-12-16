# First-run wizard: the dark colours from its first moment. The session start reads the scheme's name right after this and
# fills in its colours; fennek-first-login would come too late, the wizard's window is open by then.
if [ "${USER:-}" = plasma-setup ] && [ ! -e "${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals" ]; then
    mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}"
    printf '[General]\nColorScheme=FennekDark\n' >"${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals"
fi
