# Arch + Hyprland on a Legion 5 15AGP11 (83Q6)

My daily setup: Hyprland with colours taken from the wallpaper, plus everything needed to rebuild it on this laptop.

- **Look:** waybar, rofi, swaync, swayosd, hyprlock, wlogout and Kitty, all recoloured by `wallust` when the wallpaper changes. YouTube Music follows it too.
- **Login screen:** a random pick from four animated [qylock](https://github.com/Darkkal44/qylock) themes: Pixel Sakura, Forest, The Last of Us and Man Bicycle.
- **Shortcut map:** the Copilot key opens a searchable list of every shortcut, read live from Hyprland.
- **Drawers:** hidden workspaces for music, the shortcut map and spare windows.
- **Hardware:** the desktop runs on the Radeon while the RTX sleeps, with 10-bit colour, 165 Hz, VRR, fan sensors, keyboard lights and a battery charge limit.

The look is inspired by [Alan-J-Bibins/dotfiles](https://github.com/Alan-J-Bibins/dotfiles). The login themes are by [Darkkal44](https://github.com/Darkkal44/qylock) (GPL-3.0).

# Rebuild guide

**This repo is public.** Check new files for passwords, keys and personal details before uploading them.

Updated 2026-12-26. Everything needed to reinstall this setup.

**Don't wipe the whole disk.** `/data` (partition 3, labelled `data`) holds personal files and must survive a reinstall. Section 2 shows which partitions to format.

## Quick version
1. **Before reinstalling:** do the checklist in section 1.
2. **Install Arch** with `archinstall`, using the answers in section 2.
3. **Get this repo and run it.** No GitHub sign-in needed:
```bash
sudo pacman -Syu --needed git
git clone https://github.com/RohitPhaniramSakamuri/dotfiles ~/arch-setup && cd ~/arch-setup
bash install.sh system      # packages, settings, services; then restart
# after the restart, log in, open a terminal with Super+Q, then: cd ~/arch-setup
bash install.sh hardware    # from the Hyprland desktop: fans, lights, battery, mic
bash install.sh check       # should end with "Everything matches the kit."
```
4. Do the few manual steps in section 4.

Plug in the charger first. `system` takes about 10 to 20 minutes depending on your internet; press Enter at each question to accept the default. If it stops partway, run the same command again.

**Changed something?** Run `bash ~/arch-setup/save.sh --push` to save and upload it (sign in first with `gh auth login`). If it uses a config folder that isn't in the `HOME_FILES` list inside `save.sh`, add it there first.

On 2026-12-24 the whole `system` step was run on a bare Arch system in an isolated folder, from a copy of this repo, and finished without failures. The driver, keyboard light and login screen parts of `hardware` were built there too. Only a real boot can test the rest (fan sensors, battery limit, microphone), so read any `FAILED` line before restarting.

---

## 1. Before you reinstall
- [ ] Run `bash ~/arch-setup/save.sh --push`, then check on GitHub that the latest files are there.
- [ ] Also copy `~/arch-setup.tar.gz` to a USB stick, as an offline copy. Copy the archive, not the folder: USB sticks can't store some of the file names inside.
- [ ] Copy any personal files that are not on `/data`: everything in your home folder gets erased, including hidden folders such as `~/.ssh`. The kit holds settings only, **not** documents, projects, keys, logins, Chrome data or games.
- [ ] `/data` is on the same SSD, so it is **not a backup**. Keep a copy of anything important on another device.
- [ ] Check that Chrome sync is on, and that you know your Wi-Fi password.
- [ ] Keep the Ventoy USB stick. It may hold the only copy of the Windows installer, Windows drivers, Lenovo boot files and colour profiles.

Windows was removed on 2026-12-26. Its licence key is stored in the laptop's firmware, so it isn't lost.

## 2. Installing Arch
**BIOS:** Secure Boot **off**, graphics in **hybrid** mode (Radeon runs the desktop, RTX on demand). Boot the Arch ISO from the Ventoy stick with the charger plugged in. For Wi-Fi, use `iwctl`.

`archinstall` answers that match this setup:

| Question | Answer |
|---|---|
| Disk | **Manual partitioning.** Never the automatic "best-effort" layout, which erases the whole disk |
| Partition 5 (1 GB) | Format as FAT32, mount at `/boot`, mark as the boot/EFI partition |
| Partition 6 (585 GB) | Format as ext4, mount at `/`, no separate home |
| Partition 3 (365 GB, ext4, labelled `data`) | **Leave alone: don't format or delete it** |
| Partitions 1, 2 and 4 | Small Windows leftovers. Leave alone |
| Bootloader | GRUB, with unified kernel images **on** |
| Swap | zram |
| Kernels | `linux` **and** `linux-lts` |
| Hostname / user | `archlinux` / `phani`, with sudo |
| Locale, keyboard, timezone | `en_US.UTF-8`, `us`, `Asia/Calcutta` (hardware clock in UTC) |
| Network | NetworkManager |
| Audio / Bluetooth / printing | PipeWire / yes / CUPS |
| Profile | Minimal; the kit installs Hyprland and SDDM |
| Extra repository | multilib |

**Before you confirm,** check that only partitions 5 and 6 are set to be formatted. `lsblk -o NAME,SIZE,FSTYPE,LABEL` shows which is which.

**Use the same username, `phani`,** or some saved paths won't match.

**After the first start, connect `/data` again** (run once):
```bash
echo 'LABEL=data /data ext4 rw,noatime,nofail 0 2' | sudo tee -a /etc/fstab
sudo mkdir -p /data && sudo systemctl daemon-reload && sudo mount /data && df -h /data
```
`nofail` lets Arch start even if that partition has a problem.

Worth considering this time:
- **btrfs + snapshots:** undo a bad update from the boot menu. This setup has no snapshots.
- **Disk encryption (LUKS):** protects your files if the laptop is stolen. It wasn't used here, and adding it later is a lot harder.
- **Don't copy `fstab` or the kernel command line from `system/reference/`.** They contain IDs of the old disk.

## 3. What was changed, and why

### System files (`system/restore/`, put back automatically)
| File | What it does |
|---|---|
| `/etc/udev/rules.d/60-gpu-names.rules` | Fixed names for each GPU: `/dev/dri/amd-igpu` and `/dev/dri/nvidia-dgpu` |
| `/etc/modprobe.d/legion-mic.conf` | Blocks a dead AMD microphone input (`snd_acp_pci`, `snd_acp70`) so the real mic is used |
| `/etc/modules-load.d/legion-laptop.conf` | Loads the fan driver at startup |
| `/etc/legion_linux/settings.yaml` | Settings of the Legion fan app (defaults) |

Copies of the disk layout, bootloader, boot image, pacman, locale and zram files are in `system/reference/`, to read only. Changes from stock pacman: `Color` and `multilib` on.

**Boot menu:** `arch-migration/boot-menu.sh` puts `Arch Linux` first, so it starts by itself after 5 seconds, and `Arch Linux [LTS]` second. Without it GRUB picks the order and gives both the same name. `install.sh system` runs it. Undo: `sudo bash ~/arch-migration/boot-menu.sh undo`.

### Home files (`home/`)
| File | What was added |
|---|---|
| `~/.config/hypr/hyprland.lua` | See below. Otherwise it's Hyprland's default config |
| `~/.config/systemd/user/easyeffects.service` | Starts EasyEffects at login, hidden |
| `~/.local/share/easyeffects/` | `Laptop Speakers` and `No Effects` presets, and per-output switching |
| `~/.local/state/legion-kbd-rgb/` | Keyboard light mode (Aurora, 100%) |
| `~/.bashrc` | Adds `~/.local/bin` to the path |
| `~/.config/mimeapps.list` | Chrome as default browser |

**Hyprland changes:**
- `AQ_DRM_DEVICES`: Radeon draws the desktop, so the RTX can sleep.
- Monitor: `bitdepth = 10`, `cm = "auto"`, `vrr = 2` (variable refresh in fullscreen only).
- `force_zero_scaling` and `STEAM_FORCE_DESKTOPUI_SCALING = 1.6`: games get the full 2560x1600, and Steam's window stays readable. If you change the desktop scale from 1.6, change this too.
- Brightness keys use `-d 'amdgpu_bl*'`. Without it they dim a screen that doesn't exist.
- `Ctrl+Alt+B` changes the keyboard lights; `Ctrl+Alt+Up/Down` changes their brightness.

### Desktop look (the rice)
Inspired by [Alan-J-Bibins/dotfiles](https://github.com/Alan-J-Bibins/dotfiles), used with Alan's permission and adapted to this laptop.
- **Hyprland:** `~/.config/hypr/rice/` has `looks`, `rules`, `binds` and `autostart`, loaded at the end of `hyprland.lua`. Remove those four `require` lines to go back to the plain desktop.
- **Colours:** `waypaper` sets the wallpaper, then `~/.config/waypaper/apply-colors.sh` runs `wallust`, which fills in `~/.config/wallust/templates/`. Edit the templates, not the generated `colors.*` files.
- **Wallpapers:** put images in `~/Pictures/Wallpapers`. A random one is chosen at each login. They are saved in this repo too.
- **Shortcut map:** `rice/keys.py` reads Hyprland's live shortcuts, so new ones appear by themselves. Give each one a description: `"Section: What it does | extra, search, words"`. Shortcuts that belong to apps are in `rice/keys-extra.json`.
- **Login screen:** `~/.config/sddm-rice/install.sh` downloads and installs the themes (they are not stored here); add `undo` for the plain one. `Main.qml` lists which themes can come up. To always show one, set `only=` in `theme.conf` and install again.
- **Bar:** off by default to spare the OLED. `~/.config/waybar/bar.sh` shows it when the battery reaches 20%, 15%, 10% and 5%; `Super+B` overrides it until the next of those levels.
- **Battery warning:** the same script shows a popup at 15%, 10% and 5%. Its percentage is live, and it stays until you close it or plug in. Change the levels in `BAR_AT` and `WARN_AT` at the top of the script.
- **RTX sleep:** Waybar's own brightness module kept the RTX awake, so the bar uses `~/.config/waybar/brightness.sh`. The bar and popup services, and small apps started with `~/.local/bin/on-radeon`, are kept on the Radeon for the same reason.
- **Automatic lock:** `hypridle` dims the screen after 4 minutes, locks after 7 and turns it off after 8. Times are in `~/.config/hypr/hypridle.conf`. Stuck lock screen: `Ctrl+Alt+F3`, log in, `pkill -USR1 hyprlock`.

| Keys | Action |
|---|---|
| `Super+R` / `Super+E` / `Super+Q` | Launcher / files / terminal |
| `Super+C` / `Super+F` / `Super+V` | Close / fullscreen / float |
| `Super+W` / `Super+Ctrl+W` | Pick a wallpaper / random one |
| `Super+M` | Music drawer. `Super+U`, `I`, `O`, `S` are spare drawers |
| `Super+Shift+M/U/I/O`, `Super+Alt+S` | Send the window to that drawer |
| `Super+Shift+S` / `Print` | Screenshot an area / everything |
| `Super+Shift+V` / `Super+.` / `Super+Shift+C` | Clipboard history / emoji / pick a colour |
| `Super+N` / `Super+B` | Notifications / show or hide the bar |
| `Super+L` / `Super+X` / `Super+Shift+Alt+M` | Lock / power menu / log out |
| `Super+Shift+P` or `Fn+Q` | Switch power mode |
| Copilot key or `Super+/` | Searchable map of every shortcut |

### Services
- **System:** bluetooth, NetworkManager, sddm, power-profiles-daemon, nvidia-powerd, cups, fstrim.timer, systemd-timesyncd, battery-limit, legion-kbd-rgb-firmware (socket and shutdown).
- **User:** easyeffects, legion-kbd-rgb, PipeWire, bar-auto, swaync, swayosd, cliphist, hyprpolkitagent, hypridle.

### Packages (`lists/`)
- `packages.txt`: everything you installed on purpose. `aur.txt`: Google Chrome and the AUR parts of the rice. `all-versions.txt`: exact versions of everything, for reference.
- **LenovoLegionLinux v0.2.0** (fan driver, through DKMS) and **legion-kbd-rgb 1.1.2-14** aren't in the Arch repos. `install.sh` downloads the exact versions listed in `lists/sources.txt`. The offline archive includes their source.

### Hardware settings
- **Battery limit:** `Long_Life`, set at every start by `battery-limit.service`, because it was once found switched back to fast charging. For one full charge: `echo Standard | sudo tee /sys/class/power_supply/BAT1/charge_types`.
- **Mic volume:** 40%. It clips at 100%.

## 4. Manual steps after the scripts
- [ ] **Wi-Fi:** `nmtui`
- [ ] **Headphones (Sony WH-CH720N):** `bluetoothctl`, then `pairable on`, `scan on`, `pair`, `trust` and `connect` with the address shown. Run `pairable on` first; without it the pairing wasn't saved. For calls, choose the laptop's mic to keep good sound quality.
- [ ] **Chrome, Steam and YouTube Music:** sign in.
- [ ] **Games:** set the launch option `mangohud prime-run %command%`. `mangohud` is the overlay; `prime-run` uses the RTX.

## 5. Still to do
- **RTX under heavy load:** only 18 W of 75 W seen so far, so full gaming performance is unproven. Try a demanding game (Galactic Racer was the plan).
- **CPU heat:** reached 100°C in a 24-second full load while the fans were still speeding up. Check where it settles in a long session. A custom fan curve is the fix if needed.
- **Full-speed fan switch:** `bash ~/arch-migration/fans-max.sh` is written, but turning it on and off is untested. If the fans get stuck, restart.
- **Not tested:** HDMI and USB-C video, wired headphones, and how your mic sounds to other people.
- **No firewall** is active. To add one: `sudo pacman -Syu --needed ufw`, then `sudo ufw default deny incoming && sudo ufw enable && sudo systemctl enable ufw`.

## 6. Problems and differences from Windows
| Item | State |
|---|---|
| **NPU** | Hardware and driver work. Arch's `xrt` packages were broken on 2026-12-23. No NPU software installed |
| **nvidia-powerd** | Logs "JPAC is not created" errors. May affect power boost; judge under heavy load |
| **Nahimic / Dolby sound** | Not on Linux. EasyEffects replaces it with a preset tuned by measurement, not by ear |
| **Lenovo Vantage** | Replaced by `Fn+Q`, the battery limit, the fan app and the lights tool |
| **Sleep** | Works, about 1 W (roughly 10% overnight). Only this one sleep mode exists |
| **Battery life** | About 13-14 W in light use. Not compared with Windows |
| **Kernel-level anti-cheat games** | Many won't run |
| **RTX-only (MUX) mode** | Not tested. Change it in the BIOS, not in the Legion app |

## 7. BIOS updates without Windows
- Lenovo only provides this laptop's BIOS as a **Windows program**. On 2026-12-24 it wasn't on Linux's firmware service (LVFS).
- **`T3CN41WW` was installed on 2026-12-26,** the latest at the time. Sleep, fans, graphics, screen, Wi-Fi, Bluetooth and webcam were checked afterwards. New versions: <https://pcsupport.lenovo.com/products/laptops-and-netbooks/legion-series/legion-5-15agp11/83q6/downloads>
- **After any BIOS update:** settings can reset. Check that Secure Boot is off and graphics are hybrid, then run `bash install.sh check`.
- **The update to `T3CN41WW` deleted the Arch startup entry.** Arch still started through the drive's fallback entry (`F12`, then the SSD). To put it back in first place:
```bash
sudo efibootmgr -c -d /dev/nvme0n1 -p 5 -L Arch -l '\EFI\Arch\grubx64.efi'
```
- **Check from Linux** now and then:
```bash
sudo pacman -Syu --needed fwupd
fwupdmgr refresh && fwupdmgr get-updates
```
- If nothing is offered, put Windows on a **separate** USB SSD or spare drive and run Lenovo's updater there. **Don't** use BIOS files or guides for other models, including the Legion Go.
- See your version: `cat /sys/class/dmi/id/bios_version`

## 8. Good to know
- **Update everything together:** `sudo pacman -Syu`, never `pacman -Sy something`. Restart after a kernel or NVIDIA update. Check <https://archlinux.org/news/> first.
- **An update broke something?** Choose `Arch Linux [LTS]` in the boot menu.
- **Never choose "performance" in software on the LTS kernel.** There it means Lenovo's Extreme mode; on the normal kernel that is called `max-power`. Avoid both: Extreme made a different Legion shut off. `Fn+Q` is fine.
- **Fan driver after a big kernel update:** if fan speeds disappear, the driver may need a newer version from <https://github.com/johnfanv2/LenovoLegionLinux>.
- **Legion app:** leave overclocking, power limits, "Lock fan controller", hybrid mode and boot logo alone.
- **Is the RTX asleep?** `cat /sys/bus/pci/devices/0000:c2:00.0/power/runtime_status` should say `suspended`. Don't use `nvidia-smi` for this; it wakes it up.
- **HDMI is wired to the RTX,** so an HDMI monitor keeps it awake. USB-C video appears to use the Radeon.
- **Useful commands:** `bash ~/arch-migration/hwcheck.sh` (hardware check), `easyeffects -b 1` / `-b 2` (sound effects off / on), `legion-kbd-rgb --help` (lights).

## 9. Going back to Windows
Windows needs space of its own, and the only partition set aside is `/data`, so **move your files off it first**. Then boot the Ventoy stick, choose `Windows.iso`, and install Home. It should activate by itself from the key in the firmware. Drivers are in `legion-backup` on the stick; graphics drivers come from NVIDIA and AMD.
