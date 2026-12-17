# The on-screen keyboard starts with the desktop only when the computer has a touchscreen (read by /etc/xdg/kwinrc).
# One plugged in later counts from the next sign-in.
if grep -qs '^E:ID_INPUT_TOUCHSCREEN=1' /run/udev/data/c13:*; then
    export FENNEK_TOUCH_KEYBOARD=/usr/share/applications/org.kde.plasma.keyboard.desktop
else
    unset FENNEK_TOUCH_KEYBOARD
fi
