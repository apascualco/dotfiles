#!/bin/bash

function each_link() {
	local action="$1" root="$2"

	"$action" "${root}/apps/zsh/zshrc"               "${HOME}/.zshrc"
	"$action" "${root}/apps/zsh/p10k.zsh"            "${HOME}/.p10k.zsh"
	# Enlazamos TODO ~/.config/nvim al repo para mantener lockfile + estructura
	# completa y evitar estados mixtos (parte symlink, parte archivos sueltos).
	"$action" "${root}/ides/nvim"                     "${HOME}/.config/nvim"
	"$action" "${root}/apps/git/gitignore_global"    "${HOME}/.gitignore_global"
	"$action" "${root}/apps/git/gitconfig"           "${HOME}/.gitconfig"
	"$action" "${root}/ides/intellij/ideavimrc"      "${HOME}/.ideavimrc"
	"$action" "${root}/apps/tmux/tmux.conf"          "${HOME}/.tmux.conf"
	"$action" "${root}/apps/ghostty/config"          "${HOME}/Library/Application Support/com.mitchellh.ghostty/config"
	# El match/ del repo se engancha como match/custom (no como match/ entero,
	# porque espanso escribe dentro: match/packages, y sus paquetes no deben
	# acabar en el repo). Espanso recorre match/ recursivamente y SÍ sigue
	# symlinks de directorio — verificado con `espanso match list`. Ventaja:
	# añadir un .yml nuevo al repo no obliga a tocar este script.
	"$action" "${root}/apps/espanso/config/default.yml" "${HOME}/Library/Application Support/espanso/config/default.yml"
	"$action" "${root}/apps/espanso/match"              "${HOME}/Library/Application Support/espanso/match/custom"
	"$action" "${root}/scripts/dots" "${HOME}/.local/bin/dots"
}
