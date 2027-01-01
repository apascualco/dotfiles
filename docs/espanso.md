# Espanso

## Snippets

51 snippets en `apps/espanso/match/`, un fichero por dominio. Se recargan al
guardar; para listarlos todos: `espanso match list`.

| Fichero | Contenido |
|---|---|
| `base.yml` | fechas (`:fecha` `:fechal` `:hora` `:ts` `:semana`), `:mail`, `:uuid`, `:rama`, símbolos (`:->` `:ok` `:ko` `:--`) |
| `http.yml` | headers de curl (`:ct` `:acc` `:auth` `:pref` `:hdrs`) y requests (`:curlp` `:curlg` `:curlt`) |
| `shell.yml` | docker (`:dstop` `:drm` `:dvol` `:dprune`), npm (`:nlint` `:ntc`), `:cx`, `:cwd`, `:port` |
| `go.yml` | `:iferr` `:iferrw` `:ctxt` `:tt` `:bench` |
| `md.yml` | bloques (`:cbg` `:cbb` `:cbj` `:merm`), `:tbl`, `:todo`, `:det`, `:fm` |

### Cuándo añadir un snippet

- **Snippet**: texto que se repite y suele necesitar un retoque antes de usarse.
- **Alias en `zshrc`**: comando que se ejecuta siempre igual.

## Atajos y teclado español (ISO)

`apps/espanso/config/default.yml` cambia dos valores por defecto:

| Ajuste | Valor | Motivo |
|---|---|---|
| Barra de búsqueda | `CMD+SHIFT+SPACE` | `ALT+SPACE` escribe un espacio duro en el teclado español |
| `toggle_key` | `OFF` | El doble `ALT` se activa sin querer y desactiva Espanso |

Evita los atajos con `Option` a secas: `Option+1`, `Option+2` y `Option+3`
escriben `|`, `@` y `#`.
