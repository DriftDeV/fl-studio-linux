#!/usr/bin/env bash
# fl-studio-linux: rimuove FL Studio e tutto ciò che install.sh ha creato.
#
# Uso: ./uninstall.sh [--keep-prefix] [--yes]
#   --keep-prefix   lascia il prefix Wine (FL installato, plugin, impostazioni)
#   --yes           non chiedere conferma
#
# I progetti NON vengono toccati: la cartella Documenti del prefix è un collegamento
# a ~/Documents, quindi "Image-Line/FL Studio/Projects" resta nella tua home.
set -euo pipefail

KEEP_PREFIX=0; YES=0
for a in "$@"; do
  case "$a" in
    --keep-prefix) KEEP_PREFIX=1 ;;
    --yes) YES=1 ;;
    -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Opzione sconosciuta: $a" >&2; exit 1 ;;
  esac
done

DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fl-studio-linux"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/fl-studio-linux"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/fl-studio-linux"
APPS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
ICONS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor"

PREFIX="$HOME/.wine-flstudio"
# shellcheck source=/dev/null
[ -f "$CONFIG_DIR/config" ] && . "$CONFIG_DIR/config" && PREFIX="${FLS_PREFIX:-$PREFIX}"

echo "Verranno rimossi:"
echo "  - comandi flstudio, flstudio-wine (~/.local/bin)"
echo "  - voce di menu, icona e gestore dei link flstudio://"
echo "  - Wine portatile e configurazione ($DATA_DIR, $CONFIG_DIR, $CACHE_DIR)"
[ "$KEEP_PREFIX" -eq 0 ] && echo "  - il prefix Wine $PREFIX (FL Studio, plugin installati, impostazioni)"
echo "I progetti in ~/Documents/Image-Line restano dove sono."
if [ "$YES" -eq 0 ]; then
  read -r -p "Procedere? [s/N] " r
  case "$r" in s|S|y|Y) ;; *) echo "Annullato."; exit 0 ;; esac
fi

if [ -x "${FLS_WINE_DIR:-}/bin/wineserver" ]; then
  WINEPREFIX="$PREFIX" "$FLS_WINE_DIR/bin/wineserver" -k 2>/dev/null || true
fi

rm -f "$HOME/.local/bin/flstudio" "$HOME/.local/bin/flstudio-wine"
rm -f "$APPS_DIR/flstudio.desktop" "$APPS_DIR/flstudio-url-handler.desktop"
rm -f "$ICONS_DIR"/*/apps/flstudio.png
rm -rf "$DATA_DIR" "$CONFIG_DIR" "$CACHE_DIR"
if [ "$KEEP_PREFIX" -eq 0 ] && [ -d "$PREFIX/drive_c" ]; then
  # rm -rf non segue i collegamenti simbolici: ~/Documents ecc. non vengono toccati.
  rm -rf "$PREFIX"
fi
MIMEAPPS="${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list"
[ -f "$MIMEAPPS" ] && sed -i '/^x-scheme-handler\/flstudio=/d' "$MIMEAPPS"
command -v update-desktop-database >/dev/null && update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
echo "Fatto."
