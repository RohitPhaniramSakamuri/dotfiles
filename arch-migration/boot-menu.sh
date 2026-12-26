#!/usr/bin/env bash
# Boot menu: "Arch Linux" first (starts by itself), "Arch Linux [LTS]" second.   sudo bash boot-menu.sh
# Undo:   sudo bash boot-menu.sh undo
set -euo pipefail
[ "$EUID" -eq 0 ] || { echo 'Run with sudo.'; exit 1; }
F=/etc/grub.d/15_uki; CFG=/boot/grub/grub.cfg; OLD=/var/lib/boot-menu-backup; D=/etc/default/grub
if [ "${1:-}" = undo ]; then
    cp "$OLD/grub.cfg" "$CFG"; cat "$OLD/15_uki" > "$F"; cat "$OLD/grub" > "$D"; sync; echo 'OK  old menu is back'; exit 0
fi
for k in linux linux-lts; do [ -s /boot/EFI/Linux/arch-$k.efi ] || { echo "STOP  /boot/EFI/Linux/arch-$k.efi not found, nothing changed"; ls /boot/EFI/Linux; exit 1; }; done
[ -s "$CFG" ] || { echo "STOP  $CFG not found, nothing changed"; exit 1; }
mkdir -p "$OLD"; [ -e "$OLD/15_uki" ] || cp -p "$F" "$OLD/15_uki"; [ -e "$OLD/grub" ] || cp -p "$D" "$OLD/grub"; [ -e "$OLD/grub.cfg" ] || cp "$CFG" "$OLD/grub.cfg"
cat > "$F" <<'UKI'
#! /bin/sh
# Fixed names and order. The first entry starts by itself (GRUB_DEFAULT=0).
set -e
uuid=$(grub-probe --target=fs_uuid /boot)
entry() {
    [ -s "/boot/EFI/Linux/$2" ] || return 0
    cat << EOT
menuentry '$1' --class arch --id '$2' {
    search --no-floppy --fs-uuid --set=root $uuid
    chainloader /EFI/Linux/$2
}
EOT
}
entry 'Arch Linux' arch-linux.efi
entry 'Arch Linux [LTS]' arch-linux-lts.efi
UKI
chmod 755 "$F"
# Leave out firmware entries such as network boot and DVD
grep -q '^GRUB_DISABLE_BOOTNEXT=' "$D" || printf '\n# No firmware startup entries in the menu\nGRUB_DISABLE_BOOTNEXT=true\n' >> "$D"
N=$(mktemp)
if grub-mkconfig -o "$N" && grub-script-check "$N" && [ "$(grep -c "^menuentry 'Arch Linux" "$N")" = 2 ]; then
    cat "$N" > "$CFG"; rm -f "$N"; sync; cmp -s "$OLD/grub.cfg" "$CFG" && echo 'note: menu unchanged'
else
    cat "$OLD/15_uki" > "$F"; cat "$OLD/grub" > "$D"; rm -f "$N"; echo 'STOP  the new menu did not pass its check, old menu kept'; exit 1
fi
echo; echo 'OK  Boot menu order:'; grep -oP "^\s*menuentry '\K[^']+" "$CFG" | nl
