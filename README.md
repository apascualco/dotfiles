# dotfiles

[![check](https://github.com/apascualco/dotfiles/actions/workflows/check.yml/badge.svg)](https://github.com/apascualco/dotfiles/actions/workflows/check.yml)
![macOS](https://img.shields.io/badge/macOS-Apple%20Silicon-black?logo=apple)
![Neovim](https://img.shields.io/badge/Neovim-Lua-57A143?logo=neovim&logoColor=white)

Entorno de desarrollo para macOS, reproducible con una sola orden y comprobado
automáticamente en cada cambio.

- **Reproducible**: programas, configuración y ajustes del sistema, declarados en el repositorio.
- **Verificable**: `dots doctor` detecta lo que falta o no está enlazado.
- **Seguro**: cada commit se analiza con `gitleaks`, y los datos privados quedan fuera de git.

## Contenido

- [Qué incluye](#qué-incluye)
- [Instalación](#instalación)
- [Uso diario](#uso-diario)
- [Configuración privada](#configuración-privada)
- [Estructura](#estructura)
- [Desarrollo](#desarrollo)
- [Solución de problemas](#solución-de-problemas)

## Qué incluye

| Área | Herramientas |
|---|---|
| Terminal | Ghostty, zsh (oh-my-zsh, powerlevel10k), tmux |
| Editor | Neovim: LSP, tests, cobertura y debug para Go, Rust, Python y Java |
| Lenguajes | Go y Python (Homebrew), Java 17, 21 y 25, Gradle y Kotlin (sdkman), Rust (rustup) |
| Programas | Homebrew, declarados en el [`Brewfile`](./Brewfile) |
| Productividad | Espanso ([snippets](./docs/espanso.md)) y Rectangle (ventanas) |
| Tema | Catppuccin |

## Instalación

Requiere un Mac con Apple Silicon y la sesión iniciada en la App Store, desde
donde se instala Slack.

**Mac nuevo, sin Homebrew:**

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/apascualco/dotfiles/main/installer)
```

**Con Homebrew ya instalado:**

```bash
git clone https://github.com/apascualco/dotfiles.git ~/.dotfiles
~/.dotfiles/install.sh
```

El instalador se puede repetir: solo añade lo que falta. Si un paso falla,
continúa con los demás y al final indica cuáles hay que revisar. Si ya existe un archivo
de configuración, lo guarda en `~/.dotfiles-backup` antes de enlazar el del
repositorio.

### Pasos manuales

1. Configura el email de git:

   ```bash
   git config --file ~/.local_gitconfig user.email tu@email
   ```

2. En **Ajustes del Sistema → Privacidad y seguridad → Accesibilidad**, activa
   Rectangle y Espanso. Después ejecuta:

   ```bash
   open -a Rectangle && espanso start
   ```

3. Opcional: aplica los ajustes de macOS con `dots macos apply`.

## Uso diario

| Orden | Qué hace |
|---|---|
| `dots doctor` | Muestra qué falta o está roto, sin cambiar nada |
| `dots update` | Descarga los cambios y actualiza programas y plugins |
| `dots check` | Ejecuta las comprobaciones del repositorio |
| `dots macos` | Compara los ajustes de macOS con los del repositorio |
| `dots macos apply` | Aplica los ajustes de Dock, Finder, teclado y ratón |

```console
$ dots doctor
ok    links
ok    git email
ok    secret check before each commit
ok    tmux plugins
ok    nvim plugins
ok    Brewfile

Everything is fine.
```

La configuración está enlazada: editar un archivo del repositorio cambia la
configuración activa. La lista completa de enlaces está en
[`scripts/links.sh`](./scripts/links.sh).

Para añadir un programa, inclúyelo en el `Brewfile` y ejecuta `dots update`
después de hacer commit.

### Rectangle

macOS no permite enlazar la configuración de Rectangle, así que el instalador la
importa solo si no existe otra. Para guardar los atajos actuales:

```bash
defaults export com.knollsoft.Rectangle \
  ~/.dotfiles/apps/rectangle/com.knollsoft.Rectangle.plist
```

## Configuración privada

Estos archivos se cargan si existen y nunca se suben al repositorio:

| Archivo | Uso |
|---|---|
| `~/.local_zshrc`, `~/.local_zshrc_alternative` | Tokens, claves y rutas privadas |
| `~/.local_gitconfig` | Email de git |
| `~/.local_sessionizer_dirs` | Carpetas de proyectos para tmux |
| `~/.local_nvim_go.lua`, `~/.local_nvim_rust.lua`, `~/.local_nvim_dap.lua` | Ajustes de Neovim por proyecto |

## Estructura

```text
.
├── apps/       zsh, tmux, git, Ghostty, Espanso y Rectangle
├── ides/       Neovim e IntelliJ
├── scripts/    dots, comprobaciones, enlaces y ajustes de macOS
├── tests/      pruebas de la configuración de Neovim
├── docs/       documentación adicional
├── Brewfile    programas y herramientas
└── install.sh  instalador
```

## Desarrollo

```bash
dots check
```

Comprueba la sintaxis de los scripts, el formato de Lua, la ausencia de claves y
de rutas personales, y ejecuta las pruebas de Neovim. GitHub Actions lanza las
mismas comprobaciones en cada push a `main` y en cada pull request.

El hook de `.githooks/pre-commit` cancela cualquier commit que contenga una
clave. El instalador lo activa; para hacerlo a mano:

```bash
git config core.hooksPath .githooks
```

## Solución de problemas

| Síntoma | Solución |
|---|---|
| Rectangle ignora los atajos o Espanso no expande texto | Activa su permiso de Accesibilidad |
| `espanso start` termina con `non-zero code 3` | Activa su permiso de Accesibilidad |
| `no email was given and auto-detection is disabled` | Configura el email de git, paso 1 de los [pasos manuales](#pasos-manuales) |
| Un archivo no está enlazado al repositorio | Ejecuta `~/.dotfiles/install.sh` |
