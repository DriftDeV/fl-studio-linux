# shellcheck shell=bash
# Ambiente comune per eseguire FL Studio sotto Wine.
# Viene incluso (source) da bin/flstudio e bin/flstudio-wine.
# Le impostazioni scelte durante l'installazione sono in:
#   ${XDG_CONFIG_HOME:-$HOME/.config}/fl-studio-linux/config

FLS_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/fl-studio-linux/config"
# shellcheck source=/dev/null
[ -f "$FLS_CONFIG" ] && . "$FLS_CONFIG"

: "${FLS_PREFIX:=$HOME/.wine-flstudio}"
: "${FLS_WINE_DIR:=}"

if [ -z "$FLS_WINE_DIR" ] || [ ! -x "$FLS_WINE_DIR/bin/wine" ]; then
  echo "fl-studio-linux: Wine non trovato (FLS_WINE_DIR='$FLS_WINE_DIR')." >&2
  echo "Esegui di nuovo install.sh." >&2
  exit 1
fi

export WINEPREFIX="$FLS_PREFIX"
export PATH="$FLS_WINE_DIR/bin:$PATH"

# MangoHud attivato a livello globale (MANGOHUD=1) fa crashare Wine/Vulkan.
export MANGOHUD=0

# Log di Wine disattivati, a meno che l'utente non li chieda (es. WINEDEBUG=err+all).
export WINEDEBUG="${WINEDEBUG:--all}"

# Impedisce a Wine di ricreare voci di menu che puntano al Wine di sistema.
export WINEDLLOVERRIDES="winemenubuilder.exe=d${WINEDLLOVERRIDES:+;$WINEDLLOVERRIDES}"

# Il pannello Browser/SOUNDS di FL è Microsoft WebView2 (Chromium). Sotto Wine il calcolo
# dell'occlusione di Chromium sbaglia e il pannello diventa nero / sfarfalla.
# Vedi docs/HOW-IT-WORKS.md (sezione WebView2) per i test.
export WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS="${FLS_WEBVIEW2_ARGS:---disable-features=CalculateNativeWinOcclusion --disable-backgrounding-occluded-windows}"

# Cartella di installazione di FL ("FL Studio 2026", "FL Studio 2027", ...): prende la più recente.
fls_find_fl_dir() {
  local d last=""
  for d in "$WINEPREFIX/drive_c/Program Files/Image-Line/FL Studio "*; do
    [ -f "$d/FL64.exe" ] && last="$d"
  done
  [ -n "$last" ] && printf '%s\n' "$last"
}
