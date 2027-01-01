#!/bin/bash
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

LOGS="$(mktemp -d)"
trap 'rm -r "$LOGS"' EXIT

check_shell() {
	bash -n install.sh && bash -n brew.sh && bash -n installer &&
		bash -n scripts/check.sh && bash -n scripts/links.sh && bash -n scripts/dots && bash -n scripts/macos.sh && bash -n scripts/java.sh && bash -n .githooks/pre-commit &&
		zsh -n apps/zsh/zshrc
}

check_format() {
	stylua --config-path ides/nvim/.stylua.toml --check ides/nvim tests
}

check_secrets() {
	gitleaks git --redact=100 --no-banner . &&
		gitleaks git --pre-commit --staged --redact=100 --no-banner .
}

check_paths() {
	! git grep -nE '/(Users|home)/[a-z]' -- apps ides scripts install.sh installer brew.sh ':!apps/zsh/p10k.zsh'
}

check_nvim() {
	nvim --clean --headless -l tests/nvim/run.lua
}

names=(shell format secrets paths nvim)
pids=()
for name in "${names[@]}"; do
	"check_$name" >"$LOGS/$name" 2>&1 &
	pids+=("$!")
done

failed=0
for i in "${!names[@]}"; do
	if wait "${pids[$i]}"; then
		echo "ok    ${names[$i]}"
	else
		echo "FAIL  ${names[$i]}"
		cat "$LOGS/${names[$i]}"
		failed=1
	fi
done
exit "$failed"
