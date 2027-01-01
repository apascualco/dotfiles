#!/usr/bin/env bash
set -eo pipefail

JDKS=(17 21 25)
DEFAULT_JDK=17
GRADLE=8.1.1
KOTLIN=2.1.0

export SDKMAN_DIR="${SDKMAN_DIR:-$HOME/.sdkman}"
source "${SDKMAN_DIR}/bin/sdkman-init.sh"

installed() {
	find "${SDKMAN_DIR}/candidates/$1" -mindepth 1 -maxdepth 1 -type d -name "$2" 2>/dev/null | sed 's#.*/##' | sort -V | tail -1
}

latest_jdk() {
	curl -fsS "https://api.sdkman.io/2/candidates/java/darwinarm64/versions/list?installed=" |
		grep -oE "(^|[^0-9.])$1\.[0-9.]+-amzn" | grep -oE "$1\.[0-9.]+-amzn" | sort -V | tail -1
}

had_default=0
[[ -e "${SDKMAN_DIR}/candidates/java/current" ]] && had_default=1

for major in "${JDKS[@]}"; do
	[[ -n "$(installed java "${major}.*")" ]] && continue
	version="$(latest_jdk "$major")"
	[[ -n "$version" ]] || { echo "No Java ${major} found in sdkman" >&2; exit 1; }
	sdk install java "$version" <<<"n"
done

[[ $had_default -eq 1 ]] || sdk default java "$(installed java "${DEFAULT_JDK}.*")"
[[ -n "$(installed gradle '[0-9]*')" ]] || sdk install gradle "$GRADLE" <<<"y"
[[ -n "$(installed kotlin '[0-9]*')" ]] || sdk install kotlin "$KOTLIN" <<<"y"
