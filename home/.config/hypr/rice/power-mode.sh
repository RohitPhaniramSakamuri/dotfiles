#!/bin/bash
# Next power mode: power-saver -> balanced -> performance. Fn+Q changes the same setting
case $(powerprofilesctl get) in power-saver) n=balanced ;; balanced) n=performance ;; *) n=power-saver ;; esac
powerprofilesctl set $n && notify-send -t 2000 -h string:x-canonical-private-synchronous:power -i "power-profile-$n-symbolic" 'Power mode' "${n^}"
