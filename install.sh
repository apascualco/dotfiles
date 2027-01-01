#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

function install_apps_with_brew() {
	source "${SCRIPT_DIR}/brew.sh"
}

function install_java() {
	# sdkman; el zshrc ya lo sourcea, así que NO tocamos ~/.zshrc aquí
	# (es un symlink al repo: un append lo habría corrompido).
	[[ -d "$HOME/.sdkman" ]] || curl -s "https://get.sdkman.io" | bash
}

function install_gvm_go() {
	[[ -s "$HOME/.gvm/scripts/gvm" ]] || \
		bash < <(curl -s -S -L https://raw.githubusercontent.com/moovweb/gvm/master/binscripts/gvm-installer)
}

function install_and_configure_zsh() {
	if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
		sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
	fi

	local zsh_custom="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
	# Todos los plugins externos que referencia el zshrc (antes faltaban
	# autosuggestions y completions, que provocaban warnings en cada arranque).
	[[ -d "$zsh_custom/themes/powerlevel10k" ]]            || git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$zsh_custom/themes/powerlevel10k"
	[[ -d "$zsh_custom/plugins/zsh-syntax-highlighting" ]] || git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$zsh_custom/plugins/zsh-syntax-highlighting"
	[[ -d "$zsh_custom/plugins/zsh-autosuggestions" ]]     || git clone https://github.com/zsh-users/zsh-autosuggestions.git "$zsh_custom/plugins/zsh-autosuggestions"
	[[ -d "$zsh_custom/plugins/zsh-completions" ]]         || git clone https://github.com/zsh-users/zsh-completions.git "$zsh_custom/plugins/zsh-completions"

	# Config local / secrets (no versionada); el zshrc la sourcea si existe.
	touch ~/.local_zshrc ~/.local_zshrc_alternative
}

function install_nvim_and_configure() {
	mkdir -p "${HOME}/.config"
	# lazy.nvim se bootstrapea solo en el primer arranque de nvim (init.lua).
}

function install_go_tooling() {
	# Herramientas Go usadas por la configuración de Neovim (conform + LSP).
	if command -v go >/dev/null 2>&1; then
		command -v gofumpt >/dev/null 2>&1 || go install mvdan.cc/gofumpt@latest
		command -v goimports >/dev/null 2>&1 || go install golang.org/x/tools/cmd/goimports@latest
	fi
}

function install_rust_tooling() {
	export PATH="$HOME/.cargo/bin:$PATH"
	command -v cargo >/dev/null 2>&1 || return 0
	command -v cargo-llvm-cov >/dev/null 2>&1 || cargo install --locked cargo-llvm-cov
	command -v cargo-machete >/dev/null 2>&1 || cargo install --locked cargo-machete
	if command -v rustup >/dev/null 2>&1; then
		rustup component add llvm-tools-preview
	fi
}

function configure_git_identity() {
	local file="${HOME}/.local_gitconfig"
	git config --file "$file" user.email >/dev/null 2>&1 && return 0
	echo "  ⚠️  Falta tu email de git. Ejecuta:"
	echo "     git config --file ~/.local_gitconfig user.email tu@email"
}

function enable_git_hooks() {
	git -C "$SCRIPT_DIR" config core.hooksPath .githooks
}

function create_symlinks() {
	# Back up any pre-existing real file/dir (or stale symlink) before linking, so
	# re-running on a machine that already has dotfiles never destroys them silently.
	local backup_dir="${HOME}/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"

	link() {
		local src="$1" dest="$2"
		# Already the intended symlink → nothing to do (keeps install idempotent).
		[[ "$(readlink "$dest" 2>/dev/null)" == "$src" ]] && return
		# Anything else already there → move it to the backup dir first.
		if [[ -e "$dest" || -L "$dest" ]]; then
			mkdir -p "$backup_dir"
			mv "$dest" "$backup_dir/"
			echo "  ↩︎  backed up $dest → $backup_dir/"
		fi
		ln -sfn "$src" "$dest"
	}

	mkdir -p "${HOME}/.config"
	mkdir -p "${HOME}/Library/Application Support/com.mitchellh.ghostty"
	# Espanso NO crea estos directorios solo: sin ellos aborta al arrancar con
	# "missing config directory".
	mkdir -p "${HOME}/Library/Application Support/espanso/config"
	mkdir -p "${HOME}/Library/Application Support/espanso/match"

	link "${SCRIPT_DIR}/apps/zsh/zshrc"               "${HOME}/.zshrc"
	link "${SCRIPT_DIR}/apps/zsh/p10k.zsh"            "${HOME}/.p10k.zsh"
	# Enlazamos TODO ~/.config/nvim al repo para mantener lockfile + estructura
	# completa y evitar estados mixtos (parte symlink, parte archivos sueltos).
	link "${SCRIPT_DIR}/ides/nvim"                     "${HOME}/.config/nvim"
	link "${SCRIPT_DIR}/apps/git/gitignore_global"    "${HOME}/.gitignore_global"
	link "${SCRIPT_DIR}/apps/git/gitconfig"           "${HOME}/.gitconfig"
	link "${SCRIPT_DIR}/ides/intellij/ideavimrc"      "${HOME}/.ideavimrc"
	link "${SCRIPT_DIR}/apps/tmux/tmux.conf"          "${HOME}/.tmux.conf"
	link "${SCRIPT_DIR}/apps/ghostty/config"          "${HOME}/Library/Application Support/com.mitchellh.ghostty/config"
	# El match/ del repo se engancha como match/custom (no como match/ entero,
	# porque espanso escribe dentro: match/packages, y sus paquetes no deben
	# acabar en el repo). Espanso recorre match/ recursivamente y SÍ sigue
	# symlinks de directorio — verificado con `espanso match list`. Ventaja:
	# añadir un .yml nuevo al repo no obliga a tocar este script.
	link "${SCRIPT_DIR}/apps/espanso/config/default.yml" "${HOME}/Library/Application Support/espanso/config/default.yml"
	link "${SCRIPT_DIR}/apps/espanso/match"              "${HOME}/Library/Application Support/espanso/match/custom"
}

function install_tmux_plugins() {
	local tpm="${HOME}/.tmux/plugins/tpm"
	command -v tmux >/dev/null 2>&1 || return 0
	[[ -d "$tpm" ]] || git clone --depth=1 https://github.com/tmux-plugins/tpm "$tpm"
	"$tpm/bin/install_plugins"
}

function configure_rectangle() {
	# Rectangle guarda su configuración en un plist gestionado por cfprefsd, no
	# en un fichero de texto: un symlink no sirve (macOS lo cachea y lo reescribe).
	# Se importa con 'defaults import', y solo si la máquina no tiene ya config
	# propia, para no pisar atajos que hayas cambiado después.
	local plist="${SCRIPT_DIR}/apps/rectangle/com.knollsoft.Rectangle.plist"
	[[ -f "$plist" ]] || return 0
	if ! defaults read com.knollsoft.Rectangle allowAnyShortcut >/dev/null 2>&1; then
		defaults import com.knollsoft.Rectangle "$plist"
		echo "  ✓ preferencias de Rectangle importadas"
	else
		echo "  ↷ Rectangle ya tiene configuración propia: no se toca"
		echo "    (para re-exportar la tuya al repo:"
		echo "     defaults export com.knollsoft.Rectangle $plist)"
	fi
}

function configure_espanso() {
	# Registra el LaunchAgent para que espanso arranque al login.
	# Sin permisos de Accesibilidad concedidos todavía, launchctl devuelve
	# error: es esperable en una máquina nueva, así que no abortamos.
	command -v espanso >/dev/null 2>&1 || return 0
	espanso service register 2>/dev/null || true

	# Espanso recrea match/base.yml con 3 snippets de ejemplo (:espanso, :date,
	# :shell) cada vez que arranca y no lo encuentra. Dejamos un placeholder
	# vacío para que no los añada: los snippets reales viven en match/custom/.
	local base="${HOME}/Library/Application Support/espanso/match/base.yml"
	if [[ ! -f "$base" ]]; then
		printf '# Placeholder intencionado: evita que espanso genere sus snippets de\n# ejemplo. Los reales estan en match/custom/ (symlink al repo).\nmatches: []\n' > "$base"
	fi
}

function verify_installation() {
	# No abortamos aquí: dejamos feedback accionable al final.
	if ! brew bundle check --file="${SCRIPT_DIR}/Brewfile" --verbose; then
		echo
		echo "⚠️  Hay dependencias pendientes o desactualizadas del Brewfile."
		echo "   Ejecuta: brew bundle install --file=\"${SCRIPT_DIR}/Brewfile\""
	fi
}

function last_executions() {
	# Los providers ruby/node/perl de nvim están DESACTIVADOS en init.lua,
	# así que no instalamos los paquetes neovim de npm/gem (no se usan).

	# Rust (no interactivo). El gitignore global ya queda fijado vía gitconfig.
	[[ -d "$HOME/.cargo" ]] || curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
}

echo "⚡ Installing apps with brew (Brewfile)!"
echo "-------------------------------------------------"
install_apps_with_brew
echo

echo "⚡ Installing language runtimes (sdkman/java, gvm/go)!"
echo "-------------------------------------------------"
install_java
install_gvm_go
echo

echo "💻 Configuring ZSH (oh-my-zsh + powerlevel10k + plugins)"
echo "-------------------------------------------------"
install_and_configure_zsh
echo

echo "💻 Preparing Neovim"
echo "-------------------------------------------------"
install_nvim_and_configure
echo

echo "🧰 Installing Go tooling (gofumpt/goimports)"
echo "-------------------------------------------------"
install_go_tooling
echo

echo "🔗 Creating symlinks"
echo "-------------------------------------------------"
create_symlinks
echo

echo "🪟 Installing tmux plugins (TPM)"
echo "-------------------------------------------------"
install_tmux_plugins
echo

echo "🪟 Configuring Rectangle"
echo "-------------------------------------------------"
configure_rectangle
echo

echo "⌨️  Registering espanso service"
echo "-------------------------------------------------"
configure_espanso
echo

echo "🎁 Final steps (rust)"
echo "-------------------------------------------------"
last_executions
echo

echo "🦀 Installing Rust tooling (cargo-llvm-cov/cargo-machete)"
echo "-------------------------------------------------"
install_rust_tooling
echo

echo "🛡️  Enabling git hooks (gitleaks)"
echo "-------------------------------------------------"
enable_git_hooks
echo

echo "👤 Checking git identity"
echo "-------------------------------------------------"
configure_git_identity
echo

echo "🔎 Verifying Brewfile dependencies"
echo "-------------------------------------------------"
verify_installation
echo

echo "🔐 Pasos manuales pendientes (no automatizables)"
echo "-------------------------------------------------"
echo "   Ajustes del Sistema → Privacidad y seguridad → Accesibilidad:"
echo "   activa Rectangle y Espanso."
echo "   Sin ese permiso Rectangle no puede mover ventanas y espanso no"
echo "   expande texto (arrancan, pero no hacen nada)."
echo "   Después: open -a Rectangle && espanso start"
echo

echo "✅ Done. Abre una nueva terminal para cargar la configuración."
