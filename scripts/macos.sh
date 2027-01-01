#!/bin/bash
set -uo pipefail

SETTINGS="
com.apple.dock|autohide|bool|1
com.apple.dock|tilesize|float|42
com.apple.dock|show-recents|bool|0
com.apple.dock|wvous-tr-corner|int|12
com.apple.dock|wvous-br-corner|int|4
com.apple.finder|ShowPathbar|bool|1
com.apple.finder|NewWindowTarget|string|PfAF
com.apple.finder|ShowHardDrivesOnDesktop|bool|0
NSGlobalDomain|AppleShowAllExtensions|bool|1
NSGlobalDomain|AppleInterfaceStyle|string|Dark
NSGlobalDomain|AppleKeyboardUIMode|int|1
NSGlobalDomain|com.apple.keyboard.fnState|bool|1
NSGlobalDomain|com.apple.mouse.scaling|float|2
com.apple.HIToolbox|AppleFnUsageType|int|1
com.apple.WindowManager|EnableStandardClickToShowDesktop|bool|0
com.apple.WindowManager|EnableTilingByEdgeDrag|bool|0
com.apple.WindowManager|EnableTopTilingByEdgeDrag|bool|0
"

mode="${1:-}"
if [[ "$mode" != "apply" && "$mode" != "check" ]]; then
	echo "Usage: macos.sh check | apply"
	exit 2
fi

different=0
failed=0
while IFS='|' read -r domain key type value; do
	[[ -n "$domain" ]] || continue
	current="$(defaults read "$domain" "$key" 2>/dev/null)"
	[[ "$current" == "$value" ]] && continue
	different=$((different + 1))
	echo "${domain} ${key}: ${current:-not set} -> ${value}"
	[[ "$mode" == "apply" ]] || continue
	if [[ "$type" == "bool" ]]; then
		[[ "$value" == "1" ]] && value=true || value=false
	fi
	defaults write "$domain" "$key" "-${type}" "$value" || failed=$((failed + 1))
done <<<"$SETTINGS"

if [[ $different -eq 0 ]]; then
	echo "macOS settings already match."
	exit 0
fi
[[ "$mode" == "apply" ]] || exit 1

killall Dock Finder 2>/dev/null
echo "Done. Log out and back in to apply the keyboard and mouse settings."
[[ $failed -eq 0 ]]
