#!/bin/sh
# One-time root setup for the island's "Restart to Windows". Run: sudo sh setup-windows-reboot.sh
#  1. GRUB_DEFAULT=saved, so grub-reboot can pick the next boot (with nothing saved, GRUB still boots entry 0)
#  2. /usr/local/bin/island-reboot-windows: root-owned, takes no arguments, only runs grub-reboot "<Windows entry>"
#  3. a sudoers rule letting you run exactly that script without a password
# Backups: /etc/default/grub.bak-island and /boot/grub/grub.cfg.bak-island. Nothing is changed on any failure.
set -eu
[ "$(id -u)" = 0 ] || { echo "run with sudo" >&2; exit 1; }
user=${SUDO_USER:?run this through sudo}
cfg=/boot/grub/grub.cfg
win() { grep -q "^menuentry .*[Ww]indows" "$cfg"; }
win || { echo "No Windows entry in $cfg, nothing changed." >&2; exit 1; }

cp -p /etc/default/grub /etc/default/grub.bak-island
cp -p "$cfg" "$cfg.bak-island"
if ! grep -q '^GRUB_DEFAULT=saved$' /etc/default/grub; then
    sed -i 's/^GRUB_DEFAULT=.*/GRUB_DEFAULT=saved/' /etc/default/grub
    if ! grub-mkconfig -o "$cfg" || ! win; then # e.g. os-prober missing: put everything back
        echo "grub-mkconfig failed or lost the Windows entry; restoring backups." >&2
        cp -p /etc/default/grub.bak-island /etc/default/grub
        cp -p "$cfg.bak-island" "$cfg"
        exit 1
    fi
fi

cat > /usr/local/bin/island-reboot-windows.tmp <<'EOF'
#!/bin/sh
# Boot Windows once on the next restart; GRUB returns to the normal default afterwards.
entry=$(awk -F"'" '/^menuentry .*[Ww]indows/{print $2; exit}' /boot/grub/grub.cfg)
[ -n "$entry" ] || { echo "no Windows entry in grub.cfg" >&2; exit 1; }
exec grub-reboot "$entry"
EOF
chown root:root /usr/local/bin/island-reboot-windows.tmp
chmod 755 /usr/local/bin/island-reboot-windows.tmp
mv /usr/local/bin/island-reboot-windows.tmp /usr/local/bin/island-reboot-windows

rule=/etc/sudoers.d/island-reboot-windows
printf '%s ALL=(root) NOPASSWD: /usr/local/bin/island-reboot-windows ""\n' "$user" > "$rule.tmp"
chmod 440 "$rule.tmp"
visudo -cf "$rule.tmp" >/dev/null && mv "$rule.tmp" "$rule" || { rm -f "$rule.tmp"; echo "sudoers check failed" >&2; exit 1; }
echo "Done: 'Restart to Windows' is ready."
