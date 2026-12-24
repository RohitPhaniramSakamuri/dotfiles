#!/bin/bash
# Waybar's own brightness module also reads the RTX's dummy backlight, which keeps the RTX awake
cd /sys/class/backlight/amdgpu_bl* && echo $(( ($(<brightness) * 100 + $(<max_brightness) / 2) / $(<max_brightness) ))
