# Legion 5 15AGP11 (83Q6): Windows to Arch + Hyprland

Written 23 Dec 2026 from this machine's own inventory plus current upstream docs.

Strategy: **dual-boot first**. Windows stays until Arch passes every row of the scorecard in Phase 5.

## What this machine has

| Part | Exact hardware |
|---|---|
| CPU / iGPU | Ryzen AI 9 465 (10c/20t), Radeon 880M `1002:150e` |
| dGPU | RTX 5070 Laptop, 12 GB, `10de:2d58`, up to 115 W |
| NPU | XDNA2 `1022:17f0` rev 10 |
| Screen | 2560x1600 OLED (EDO3215), up to 165 Hz, HDR |
| RAM / SSD | 32 GB DDR5-5600, one 1 TB Samsung NVMe |
| Network | Realtek RTL8922AE Wi-Fi 7 + BT `0bda:d922`, Realtek gigabit Ethernet |
| Audio | Realtek ALC257 `17aa:80bc` + AMD audio coprocessor (`1022:15e2` rev 70) |
| Other | 2x USB4, RGB camera + IR camera, ELAN touchpad, ITE keyboard RGB `048d:c615`, Pluton TPM |
| Firmware | BIOS T3CN37WW, Secure Boot on, sleep is S0/s2idle only (no S3) |

## Phase 1: make Windows recoverable

The Windows 11 Home licence is an OEM key stored in the motherboard firmware, and it is the key
currently activated. Wiping the SSD does not touch it. Reinstalling **Home** on this motherboard should
pick it up automatically. Pro will not activate with it. A motherboard swap can lose it.

- [ ] Run `01-backup.ps1` onto an external drive. All lines must be green.
- [ ] Copy both `SECRETS-*` key files into a password manager. Never upload them anywhere public.
- [ ] Check Settings > System > Activation says active. Optionally link a Microsoft account.
- [ ] Check eligibility for a **Lenovo recovery USB** by serial number at
      https://support.lenovo.com/lenovorecovery (32 GB+ stick, gets erased; the creator only runs on Windows).
      This is the factory image: Windows, drivers and Lenovo apps.
- [ ] Make a second USB with Microsoft's Windows 11 Media Creation Tool, as a fallback.
- [ ] Copy personal files separately. Check OneDrive is really synced.
- [ ] Phase 2, then take a **full disk image** with Rescuezilla or Clonezilla to an external drive
      (about 190 GB is in use). This is the only thing that brings back *this* Windows exactly.
- [ ] Boot each USB once to prove it starts. Do not go through with an install.
- [ ] Install any pending BIOS update now, while Windows is here. Then photograph every BIOS page.

Never do these: update the BIOS mid-migration, delete the Recovery partition, format the
existing 0.44 GB EFI partition, or wipe Secure Boot keys without re-enrolling Microsoft's.

## Phase 2: BitLocker off

- [ ] Run `02-bitlocker-off.ps1`. It refuses to run without the Phase 1 backup.
- [ ] Wait for `manage-bde -status C:` to report **Fully Decrypted, 0.0%**.
- [ ] Only then turn Secure Boot off in the BIOS (the Arch USB will not boot with it on).
      Doing this while still encrypted can trigger the recovery-key screen.
- [ ] In Lenovo's Windows app, set GPU mode to **Hybrid**, not iGPU-only. In iGPU-only mode Linux may not
      see the RTX at all, and one Legion user had to return to Windows to undo it.

## Phase 3: test, then partition

- [ ] Boot the Arch USB **before** partitioning and run `hwcheck.sh`. This costs nothing.
      NVIDIA, fans and RGB will show MISSING there because their drivers are not on the USB.
- [ ] In Windows Disk Management, shrink C:. Use Windows for this, not Linux. If it offers too little,
      something unmovable is in the way; stop and sort that out rather than forcing it.
- [ ] Leave the free space unallocated. It lands between C: and Recovery, which is fine.

| Partition | Size | Notes |
|---|---|---|
| Existing EFI, MSR, C:, Recovery | C: 300-350 GB | Not formatted, not deleted |
| New EFI for Arch | 2 GB, FAT32 | Keeps Windows boot files untouched |
| New root | the rest | Btrfs gives snapshots, useful for a first Arch install |

Add swap of about 34 GB (a swapfile is fine) only if you want hibernation. Otherwise use zram.
Do not use archinstall's "wipe disk" / best-effort layout: choose manual partitioning.

## Phase 4: feature map

Status: **Works** = documented support. **Test** = no confirmation found for this model. **Differs** = not identical to Windows.

| Windows feature | On Arch | Status |
|---|---|---|
| Radeon iGPU | `mesa vulkan-radeon linux-firmware` | Works |
| RTX 5070 | `nvidia-open` (`-dkms` for non-stock kernels), `nvidia-utils`, `lib32-nvidia-utils`. RTX 50 needs the open modules | Works |
| iGPU by default, dGPU on demand | Hybrid mode + Hyprland on AMD + `prime-run` per game | Works, but you choose per app |
| dGPU powers off when idle | On by default for recent GPUs in current drivers. Verify `suspended` | Test |
| Dynamic Boost (up to 115 W) | `systemctl enable --now nvidia-powerd` | Test |
| MUX: hybrid / dGPU-only | Hardware MUX is firmware-controlled, reboot needed. Use the BIOS graphics setting if your BIOS shows it | Test |
| Automatic MUX switching (Advanced Optimus) | No confirmed Linux equivalent found | Differs |
| Power modes (Fn+Q) | Kernel `platform_profile` / LenovoLegionLinux | Works |
| Fan speeds and temps | LenovoLegionLinux, confirmed on 83Q6 with BIOS T3CN37WW | Works |
| Custom fan curve | Speed levels 1-10 only; the firmware keeps its own temperature steps. Writes not verified on 83Q6 | Test |
| NPU | `xrt xrt-plugin-amdxdna fastflowlm` | Works, see note |
| Windows Studio Effects, Copilot+ | None. No Linux feature uses the NPU automatically | Differs |
| Wi-Fi 7 | `rtw89` in the kernel; reported MLO drops and kernel regressions | Test |
| Bluetooth | `bluez` | Test |
| Speakers, headset, mic | PipeWire. No reports found for this codec ID | Test |
| Nahimic / surround | Replace with EasyEffects | Differs |
| 165 Hz, VRR, HDR, 10-bit | Hyprland supports all; HDR is still marked experimental | Test |
| OLED brightness | amdgpu in hybrid mode; may break in dGPU-only mode | Test |
| Keyboard RGB | `Rafalete-UCO/utils-legion-keyboard-rgb`, verified on sister model 83Q7 with the same controller | Test |
| Face login (IR camera) | `howdy` (AUR). Convenience only, weaker than Windows Hello | Test |
| Battery conservation | LenovoLegionLinux / `ideapad_laptop` | Test |
| Sleep | s2idle, same type Windows uses. Measure overnight drain | Test |
| BIOS updates | Check `fwupdmgr get-devices`; otherwise boot Windows | Differs |
| Games with kernel anti-cheat | Many refuse Linux. Check yours at areweanticheatyet.com and protondb.com | Differs |

### iGPU-default Hyprland

Card numbers can change between boots, so give each GPU a stable name.
`/etc/udev/rules.d/60-gpu-names.rules`:

```
SUBSYSTEM=="drm", KERNEL=="card*", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x150e", SYMLINK+="dri/amd-igpu"
SUBSYSTEM=="drm", KERNEL=="card*", ATTRS{vendor}=="0x10de", ATTRS{device}=="0x2d58", SYMLINK+="dri/nvidia-dgpu"
```

Then set `AQ_DRM_DEVICES=/dev/dri/amd-igpu:/dev/dri/nvidia-dgpu` (first = primary). With uwsm it goes in
`~/.config/uwsm/env-hyprland`. Newer Hyprland uses Lua config (`hl.env(...)`), older uses `env = ...`,
so check your version before copying dotfiles.

**The classic mistake:** many guides set `GBM_BACKEND=nvidia-drm` and `__GLX_VENDOR_LIBRARY_NAME=nvidia`
globally. Do not. That pushes everything onto the RTX. Use `prime-run` for games only
(Steam launch options: `prime-run %command%`).

External screens may be wired to the RTX, which would keep it awake while plugged in. `hwcheck.sh` shows the wiring.

### Fans: safety rules

- Install a LenovoLegionLinux build from after 7 Sep 2026 (AUR `-git`); your model was added then.
- Never use `force=1`. Without a model match it reads the wrong registers.
- On AC, in custom mode: save the original curve, change one point slightly, read it back, watch `sensors`.
- Values are **levels 1-10, never percentages**. A percent value hard-powered-off a different Legion model.
- G-Sync/MUX writes are blocked by default in this driver. Leave them blocked and use the BIOS.

### NPU note

Needs kernel 7.0+ or `amdxdna-dkms`. Check with `xrt-smi examine`. FastFlowLM's docs report a
mismatch between Arch's `xrt` and `xrt-plugin-amdxdna` versions that causes an undefined-symbol error;
compare both versions before installing. Everyday apps will not use it unless told to.

### Kernel choice

Install both `linux` and `linux-lts` so a bad update (Wi-Fi especially) is one reboot away from fixed.

## Phase 5: scorecard before Windows goes

- [ ] `hwcheck.sh` shows no MISSING lines that you care about
- [ ] RTX `suspended` at idle on battery; battery life close to Windows
- [ ] The same game at the same settings: FPS, GPU watts, temps, fan RPM within a few percent of Windows
- [ ] dGPU-only mode boots, brightness still works, and switching back works
- [ ] Ten sleep/wake cycles with Wi-Fi, sound and touchpad still alive; overnight drain acceptable
- [ ] Speakers, headset, mic, both cameras, Bluetooth, HDMI, both USB-C ports, Ethernet
- [ ] 165 Hz, VRR, HDR, brightness, keyboard RGB
- [ ] Two to four weeks of real use without needing Windows

Record the Windows numbers **now**, while it is untouched. Without them there is nothing to compare to.

Afterwards, consider keeping a small Windows partition: it covers BIOS updates and anti-cheat games.
Secure Boot can come back on with `sbctl enroll-keys -m` (`-m` keeps Microsoft's keys, which Windows and
GPU firmware may need).

## Going back to Windows

1. Exact old Windows: restore the full disk image.
2. Factory state: boot the Lenovo recovery USB (erases the disk).
3. Clean: Microsoft USB, install **Home**, choose "I don't have a product key", let it activate online.
   Drivers: `pnputil /add-driver D:\legion-backup\drivers\*.inf /subdirs /install`
4. If activation fails: enter the firmware key from `SECRETS-keys.txt`, then contact Microsoft support.
