#!/usr/bin/env bash
# fl-studio-linux: installa FL Studio (ultima versione per Windows) su qualsiasi distribuzione
# Linux x86_64 (Arch, Fedora, Ubuntu/Debian, openSUSE...; GNOME, KDE, Hyprland...), usando una
# build portatile di Wine recente. Non serve sudo (tranne, se le chiedi, per le dipendenze).
#
# FL Studio NON è incluso in questo repository: l'installer viene scaricato dal sito ufficiale
# Image-Line, oppure lo scarichi tu da https://www.image-line.com/fl-studio/download
# e lo passi con --installer.
#
# Uso: ./install.sh [opzioni]
#   --installer FILE     usa questo installer di FL invece di scaricare l'ultimo da Image-Line
#   --prefix DIR         prefix Wine (predefinito: ~/.wine-flstudio)
#   --wine-version VER   versione di Wine da Kron4ek/Wine-Builds (predefinita: 11.22, minimo 11.21)
#   --wine-flavor F      staging | vanilla (predefinito: staging)
#   --scale N            scala dell'interfaccia: 1, 1.25, 1.5, 2 ... (predefinito: rilevata in automatico)
#   --reinstall          esegue di nuovo l'installer di FL anche se è già installato
#   --no-desktop         non crea voce di menu, icona e gestore dei link flstudio://
#   --install-deps       installa con sudo le librerie di sistema che servono a Wine
#   -h, --help           mostra questo aiuto
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fl-studio-linux"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/fl-studio-linux"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/fl-studio-linux"
BIN_DIR="$HOME/.local/bin"
APPS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
ICONS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor"

FL_URL="https://support.image-line.com/redirect/flstudio_win_installer"
WINE_REPO="Kron4ek/Wine-Builds"

INSTALLER=""
PREFIX="$HOME/.wine-flstudio"
WINE_VERSION="11.22"
WINE_FLAVOR="staging"
SCALE="auto"
REINSTALL=0
DESKTOP=1
INSTALL_DEPS=0

c_info=$'\e[1;34m'; c_ok=$'\e[1;32m'; c_warn=$'\e[1;33m'; c_err=$'\e[1;31m'; c_off=$'\e[0m'
[ -t 1 ] || { c_info=; c_ok=; c_warn=; c_err=; c_off=; }
step() { printf '%s==>%s %s\n' "$c_info" "$c_off" "$*"; }
ok()   { printf '%s ok%s %s\n' "$c_ok" "$c_off" "$*"; }
warn() { printf '%s!!%s %s\n' "$c_warn" "$c_off" "$*" >&2; }
die()  { printf '%sERRORE:%s %s\n' "$c_err" "$c_off" "$*" >&2; exit 1; }
usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit "${1:-0}"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --installer)    INSTALLER="$(realpath "${2:?}")"; shift 2 ;;
    --prefix)       PREFIX="$(realpath -m "${2:?}")"; shift 2 ;;
    --wine-version) WINE_VERSION="${2:?}"; shift 2 ;;
    --wine-flavor)  WINE_FLAVOR="${2:?}"; shift 2 ;;
    --scale)        SCALE="${2:?}"; shift 2 ;;
    --reinstall)    REINSTALL=1; shift ;;
    --no-desktop)   DESKTOP=0; shift ;;
    --install-deps) INSTALL_DEPS=1; shift ;;
    -h|--help)      usage 0 ;;
    *)              warn "Opzione sconosciuta: $1"; usage 1 ;;
  esac
done

# ---------------------------------------------------------------------------
# 1. Controlli preliminari
# ---------------------------------------------------------------------------
step "Controllo del sistema"
[ "$(id -u)" -ne 0 ] || die "Non eseguire come root: tutto viene installato nella tua home."
[ "$(uname -m)" = "x86_64" ] || die "Serve un sistema x86_64 (trovato: $(uname -m))."
for cmd in curl tar xz sha256sum awk grep sed; do
  command -v "$cmd" >/dev/null || die "Manca il comando '$cmd'. Installalo con il gestore pacchetti della tua distribuzione."
done
case "$WINE_FLAVOR" in staging) WINE_SUFFIX="-staging" ;; vanilla) WINE_SUFFIX="" ;; *) die "--wine-flavor deve essere staging o vanilla" ;; esac
# Le versioni di Wine precedenti alla 11.21 non verificano la firma di FL 26.1.4+ (vedi docs).
if [ "$(printf '%s\n' "11.21" "$WINE_VERSION" | sort -V | head -1)" != "11.21" ]; then
  die "Wine $WINE_VERSION è troppo vecchio: FL Studio 26.1.4+ richiede Wine >= 11.21."
fi
if [ -z "${DISPLAY:-}" ]; then
  warn "DISPLAY non è impostato: FL Studio usa il driver X11 di Wine e su Wayland serve XWayland."
fi

# Distribuzione e desktop (solo per messaggi e dipendenze).
DISTRO_ID=""; DISTRO_LIKE=""; DISTRO_NAME="Linux"
if [ -r /etc/os-release ]; then
  DISTRO_ID="$(. /etc/os-release; printf '%s' "${ID:-}")"
  DISTRO_LIKE="$(. /etc/os-release; printf '%s' "${ID_LIKE:-}")"
  DISTRO_NAME="$(. /etc/os-release; printf '%s' "${PRETTY_NAME:-Linux}")"
fi
DESKTOP_ENV="${XDG_CURRENT_DESKTOP:-sconosciuto}"
SESSION_TYPE="${XDG_SESSION_TYPE:-sconosciuta}"
case " $DISTRO_ID $DISTRO_LIKE " in
  *" arch "*)                   DEPS_CMD="sudo pacman -S --needed wine" ;;
  *" fedora "*|*" rhel "*)      DEPS_CMD="sudo dnf install wine" ;;
  *" ubuntu "*|*" debian "*)    DEPS_CMD="sudo apt install wine" ;;
  *" suse "*|*" opensuse"*)     DEPS_CMD="sudo zypper install wine" ;;
  *)                            DEPS_CMD="" ;;
esac
ok "$DISTRO_NAME, desktop $DESKTOP_ENV ($SESSION_TYPE)"

# Librerie di sistema usate da Wine (caricate a runtime, quindi wine --version non basta).
# Il modo più semplice per averle tutte è installare il pacchetto Wine della distribuzione,
# anche se per FL useremo la build portatile.
LDCONFIG="$(command -v ldconfig || echo /sbin/ldconfig)"
LIBS_CACHE="$("$LDCONFIG" -p 2>/dev/null || true)"   # letto una volta: "grep -q" in pipe + pipefail darebbe falsi negativi
missing_libs=""
for lib in libfreetype.so.6 libfontconfig.so.1 libgnutls.so.30 libX11.so.6 libXext.so.6 \
           libXrender.so.1 libXrandr.so.2 libXi.so.6 libXcursor.so.1 libXcomposite.so.1 \
           libvulkan.so.1 libGL.so.1 libEGL.so.1 libpulse.so.0 libasound.so.2; do
  grep -q "[[:space:]]$lib[[:space:]]" <<<"$LIBS_CACHE" || missing_libs="$missing_libs $lib"
done
if [ -n "$missing_libs" ]; then
  warn "Mancano librerie di sistema:$missing_libs"
  if [ "$INSTALL_DEPS" -eq 1 ] && [ -n "$DEPS_CMD" ]; then
    step "Installazione delle dipendenze: $DEPS_CMD"
    $DEPS_CMD || die "Installazione delle dipendenze non riuscita."
  elif [ -n "$DEPS_CMD" ]; then
    die "Installale con:  $DEPS_CMD   (oppure rilancia con --install-deps)"
  else
    die "Installa il pacchetto 'wine' della tua distribuzione, poi rilancia lo script."
  fi
fi
ok "sistema compatibile"

# ---------------------------------------------------------------------------
# 2. Wine portatile (Kron4ek/Wine-Builds), verificato con sha256
# ---------------------------------------------------------------------------
WINE_NAME="wine-${WINE_VERSION}${WINE_SUFFIX}-amd64-wow64"
WINE_DIR="$DATA_DIR/wine/$WINE_NAME"
if [ -x "$WINE_DIR/bin/wine" ]; then
  ok "Wine già presente: $WINE_DIR"
else
  step "Download di $WINE_NAME"
  mkdir -p "$CACHE_DIR" "$DATA_DIR/wine"
  base="https://github.com/$WINE_REPO/releases/download/$WINE_VERSION"
  curl -fL --progress-bar -o "$CACHE_DIR/$WINE_NAME.tar.xz" "$base/$WINE_NAME.tar.xz" \
    || die "Download non riuscito. Controlla che la versione $WINE_VERSION esista su https://github.com/$WINE_REPO/releases"
  curl -fsSL -o "$CACHE_DIR/sha256sums-$WINE_VERSION.txt" "$base/sha256sums.txt" || die "Impossibile scaricare sha256sums.txt"
  expected="$(grep -E "[ *]\.?/?$WINE_NAME\.tar\.xz$" "$CACHE_DIR/sha256sums-$WINE_VERSION.txt" | awk '{print $1}' | head -1)"
  [ -n "$expected" ] || die "Checksum di $WINE_NAME non trovato in sha256sums.txt"
  actual="$(sha256sum "$CACHE_DIR/$WINE_NAME.tar.xz" | awk '{print $1}')"
  [ "$expected" = "$actual" ] || die "Checksum errato per $WINE_NAME.tar.xz (atteso $expected, trovato $actual)"
  ok "checksum sha256 verificato"
  tar -xJf "$CACHE_DIR/$WINE_NAME.tar.xz" -C "$DATA_DIR/wine"
  rm -f "$CACHE_DIR/$WINE_NAME.tar.xz"
fi
"$WINE_DIR/bin/wine" --version >/dev/null 2>&1 || die "Wine non parte: mancano librerie di sistema. Vedi docs/TROUBLESHOOTING.md (\"Wine non parte\")."
ok "$("$WINE_DIR/bin/wine" --version)"

export WINEPREFIX="$PREFIX" WINEARCH=win64 MANGOHUD=0 WINEDEBUG=-all
export PATH="$WINE_DIR/bin:$PATH"

# ---------------------------------------------------------------------------
# 3. Prefix Wine dedicato
# ---------------------------------------------------------------------------
step "Preparazione del prefix $PREFIX"
WINEDLLOVERRIDES="mscoree,mshtml=" wineboot -u >/dev/null 2>&1 || true
wineserver -w
[ -d "$PREFIX/drive_c/windows" ] || die "Creazione del prefix non riuscita."

# Driver grafico X11: con il driver Wayland di Wine il pannello WebView2 di FL resta nero.
wine reg add 'HKCU\Software\Wine\Drivers' /v Graphics /d x11 /f >/dev/null 2>&1

# Scala HiDPI -> DPI di Wine (96 = 100%).
# Il DPI va impostato solo se il compositor NON ingrandisce già le app X11:
#  - Hyprland/Omarchy (force_zero_scaling): le app X11 non vengono scalate -> scala del monitor.
#  - KDE Plasma: "Applicazioni legacy (X11): applicano da sole la scala" (predefinito) imposta Xft.dpi;
#    con "scalate dal sistema" Xft.dpi resta 96 e KWin ingrandisce -> 1.
#  - GNOME Wayland: Mutter ingrandisce le app X11 (Xft.dpi 96) -> 1; con la funzione sperimentale
#    xwayland-native-scaling imposta Xft.dpi -> scala reale.
#  - GNOME/KDE su X11: Xft.dpi.
detect_scale() {
  local s="" dpi=""
  if command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    s="$(hyprctl monitors 2>/dev/null | awk '/scale:/ {print $2}' | sort -g | tail -1)"
  fi
  if [ -z "$s" ] && command -v xrdb >/dev/null 2>&1; then
    dpi="$(xrdb -query 2>/dev/null | awk -F':[[:space:]]*' '/^Xft\.dpi/ {print $2; exit}')"
    [ -n "$dpi" ] && s="$(awk -v d="$dpi" 'BEGIN { printf "%g", d / 96 }')"
  fi
  if [ -z "$s" ] && command -v kscreen-doctor >/dev/null 2>&1 && [ "$SESSION_TYPE" != "wayland" ]; then
    s="$(kscreen-doctor -o 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | awk '/Scale:/ {print $2}' | sort -g | tail -1)"
  fi
  if [ -z "$s" ] && command -v gsettings >/dev/null 2>&1 && [ "$SESSION_TYPE" = "x11" ]; then
    s="$(gsettings get org.gnome.desktop.interface scaling-factor 2>/dev/null | awk '{print $NF}')"
    [ "$s" = "0" ] && s=""
  fi
  printf '%s\n' "${s:-1}"
}
SCALE_AUTO=0; [ "$SCALE" = "auto" ] && SCALE_AUTO=1
[ "$SCALE" = "auto" ] && SCALE="$(detect_scale)"
DPI="$(awk -v s="$SCALE" 'BEGIN { d = int(96 * s + 0.5); if (d < 96) d = 96; print d }')"
wine reg add 'HKCU\Control Panel\Desktop' /v LogPixels /t REG_DWORD /d "$DPI" /f >/dev/null 2>&1
wineserver -w
ok "prefix pronto (scala $SCALE -> $DPI DPI)"
if [ "$SCALE_AUTO" -eq 1 ]; then
  case "$DESKTOP_ENV" in
    *GNOME*)
      [ "$SESSION_TYPE" = "wayland" ] && [ "$DPI" -eq 96 ] && \
        warn "GNOME Wayland: se lo schermo è HiDPI, GNOME ingrandisce FL (un po' sfocato). Per un'interfaccia nitida vedi docs/DESKTOPS.md." ;;
    *KDE*)
      [ "$DPI" -eq 96 ] && \
        warn "KDE: se FL appare troppo piccolo o sfocato su uno schermo HiDPI, vedi docs/DESKTOPS.md (oppure usa --scale)." ;;
  esac
fi

# ---------------------------------------------------------------------------
# 4. Installazione di FL Studio
# ---------------------------------------------------------------------------
find_fl() { local d l=""; for d in "$PREFIX/drive_c/Program Files/Image-Line/FL Studio "*; do [ -f "$d/FL64.exe" ] && l="$d"; done; printf '%s' "$l"; }
if [ -n "$(find_fl)" ] && [ "$REINSTALL" -eq 0 ]; then
  ok "FL Studio è già installato in $(find_fl) (usa --reinstall per reinstallarlo)"
else
  if [ -z "$INSTALLER" ]; then
    step "Download dell'ultimo installer di FL Studio da Image-Line"
    mkdir -p "$CACHE_DIR"
    INSTALLER="$CACHE_DIR/flstudio_win64_latest.exe"
    curl -fL --progress-bar -o "$INSTALLER" "$FL_URL" || die "Download dell'installer non riuscito."
  fi
  [ -f "$INSTALLER" ] || die "Installer non trovato: $INSTALLER (scaricalo da https://www.image-line.com/fl-studio/download)"
  head -c 2 "$INSTALLER" | grep -q MZ || die "$INSTALLER non è un eseguibile Windows."
  step "Installazione silenziosa di FL Studio (qualche minuto, ~2 GB)"
  # winemenubuilder resta attivo qui: genera le icone che usiamo per la voce di menu.
  wine "$INSTALLER" /S >/dev/null 2>&1 || true   # l'installer può uscire con codici != 0 anche se va a buon fine
  # Il setup di WebView2 lascia attivo MicrosoftEdgeUpdate.exe: "wineserver -w" aspetterebbe
  # all'infinito, quindi chiudiamo il prefix.
  sleep 5; wineserver -k 2>/dev/null || true; sleep 2
  [ -n "$(find_fl)" ] || die "Installazione non riuscita: FL64.exe non trovato nel prefix."
  ok "FL Studio installato in $(find_fl)"
fi

# ---------------------------------------------------------------------------
# 5. Lanciatori
# ---------------------------------------------------------------------------
step "Installazione dei lanciatori"
mkdir -p "$BIN_DIR" "$DATA_DIR" "$CONFIG_DIR"
install -m 644 "$REPO_DIR/lib/env.sh" "$DATA_DIR/env.sh"
install -m 755 "$REPO_DIR/bin/flstudio" "$BIN_DIR/flstudio"
install -m 755 "$REPO_DIR/bin/flstudio-wine" "$BIN_DIR/flstudio-wine"
cat > "$CONFIG_DIR/config" <<EOF
# Generato da fl-studio-linux/install.sh il $(date '+%Y-%m-%d %H:%M')
FLS_PREFIX="$PREFIX"
FLS_WINE_DIR="$WINE_DIR"
# Argomenti extra per WebView2 (pannello Browser/SOUNDS). Lascia commentato per il valore predefinito.
#FLS_WEBVIEW2_ARGS="--disable-features=CalculateNativeWinOcclusion --disable-backgrounding-occluded-windows"
EOF
mkdir -p "$PREFIX/drive_c/Program Files/Common Files/VST3" "$PREFIX/drive_c/Program Files/Common Files/VST2"
ok "flstudio e flstudio-wine in $BIN_DIR"

# ---------------------------------------------------------------------------
# 6. Voce di menu, icona e link flstudio://
# ---------------------------------------------------------------------------
if [ "$DESKTOP" -eq 1 ]; then
  step "Creazione della voce di menu"
  # Icona estratta da FL64.exe (le build di Kron4ek non includono winemenubuilder).
  ICON="audio-x-generic"
  if command -v python3 >/dev/null; then
    mkdir -p "$ICONS_DIR/256x256/apps"
    if python3 -I "$REPO_DIR/lib/extract-icon.py" "$(find_fl)/FL64.exe" "$ICONS_DIR/256x256/apps/flstudio.png"; then
      ICON="flstudio"
    else
      warn "Icona non estratta: uso un'icona generica."
    fi
  else
    warn "python3 non trovato: uso un'icona generica."
  fi
  # Le voci create da Wine puntano al Wine di sistema: le sostituiamo con le nostre.
  rm -rf "$APPS_DIR/wine/Programs/Image-Line"
  rm -f "$APPS_DIR/wine-protocol-flstudio.desktop"
  mkdir -p "$APPS_DIR"
  cat > "$APPS_DIR/flstudio.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=FL Studio
GenericName=Digital Audio Workstation
Comment=FL Studio (Windows) via Wine
Exec=$BIN_DIR/flstudio %f
Icon=$ICON
Categories=AudioVideo;Audio;Music;Midi;
MimeType=application/x-flp;
StartupNotify=true
StartupWMClass=fl64.exe
Keywords=DAW;music;beat;producer;
EOF
  cat > "$APPS_DIR/flstudio-url-handler.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=FL Studio (link)
Exec=$BIN_DIR/flstudio %u
Icon=$ICON
NoDisplay=true
MimeType=x-scheme-handler/flstudio;
EOF
  command -v xdg-mime >/dev/null && xdg-mime default flstudio-url-handler.desktop x-scheme-handler/flstudio || true
  command -v update-desktop-database >/dev/null && update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
  command -v gtk-update-icon-cache >/dev/null && gtk-update-icon-cache -q -t "$ICONS_DIR" >/dev/null 2>&1 || true
  # KDE Plasma: aggiorna la cache del menu.
  for k in kbuildsycoca6 kbuildsycoca5; do command -v "$k" >/dev/null && { "$k" >/dev/null 2>&1 || true; break; }; done
  ok "voce di menu \"FL Studio\" creata"
fi

# ---------------------------------------------------------------------------
echo
printf '%sFL Studio è pronto.%s\n' "$c_ok" "$c_off"
echo "  Avvio:            menu delle app -> \"FL Studio\", oppure: flstudio"
echo "  Installare VST:   flstudio-wine ~/Downloads/Plugin_Setup.exe"
echo "  Se si blocca:     flstudio --kill"
echo "  Problemi:         $REPO_DIR/docs/TROUBLESHOOTING.md"
case ":$PATH:" in *":$BIN_DIR:"*) ;; *) warn "$BIN_DIR non è nel PATH: aggiungilo per usare i comandi da terminale." ;; esac
