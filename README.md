# FL Studio su Linux

Installa **l'ultima versione di FL Studio per Windows** su qualsiasi distribuzione Linux
x86_64 con un solo comando, usando Wine. Non serve `sudo` e il Wine di sistema non viene toccato.

Testato con **FL Studio 2026 (26.1.7.5654)** su Arch Linux / Omarchy (Hyprland 0.56, Wayland + XWayland),
con Wine 11.22-staging. Data del test: 27 novembre 2026.

```bash
git clone https://github.com/DriftDeV/fl-studio-linux.git
cd fl-studio-linux
./install.sh
```

Poi apri **FL Studio** dal menu delle applicazioni, oppure lancia `flstudio` da terminale.

---

## Cosa fa `install.sh`

1. **Wine recente portatile.** Scarica [Kron4ek/Wine-Builds](https://github.com/Kron4ek/Wine-Builds)
   (predefinito 11.22-staging), verifica il checksum sha256 ed estrae tutto in
   `~/.local/share/fl-studio-linux/wine/`.
   Serve **Wine ≥ 11.21**: con le versioni precedenti FL 26.1.4+ si ferma con
   *"The validity of the program could not be verified"* ([dettagli](docs/HOW-IT-WORKS.md#1-verifica-della-firma)).
2. **Prefix dedicato.** Crea un prefix Wine a 64 bit in `~/.wine-flstudio`, separato da `~/.wine`.
3. **Driver grafico X11.** Lo imposta esplicitamente: con il driver Wayland di Wine il pannello
   Browser/SOUNDS resta nero.
4. **Scala HiDPI.** Rileva la scala dello schermo (Hyprland, GNOME, `GDK_SCALE`, `QT_SCALE_FACTOR`)
   e imposta il DPI di Wine di conseguenza (2x → 192 DPI).
5. **FL Studio.** Scarica l'ultimo installer ufficiale da Image-Line
   (`support.image-line.com/redirect/flstudio_win_installer`), oppure usa quello che gli passi
   con `--installer`, e lo installa in modo silenzioso.
6. **Comandi.** Installa `flstudio` e `flstudio-wine` in `~/.local/bin`. Impostano l'ambiente corretto:
   MangoHud spento e flag di WebView2 contro il pannello nero o lampeggiante.
7. **Menu e link.** Crea la voce di menu, l'icona e il gestore dei link `flstudio://`, che serve per
   il login e lo sblocco della licenza dal browser.

Lo script si può rieseguire senza problemi: se FL è già installato salta l'installer e aggiorna
solo lanciatori e configurazione.

### Opzioni

| Opzione | Effetto |
|---|---|
| `--installer FILE` | usa un installer già scaricato (es. `~/Downloads/flstudio_win64_26.1.7.5654.exe`) |
| `--prefix DIR` | prefix Wine diverso da `~/.wine-flstudio` |
| `--wine-version VER` | altra versione di Kron4ek/Wine-Builds (minimo 11.21) |
| `--wine-flavor staging\|vanilla` | variante di Wine (predefinita: staging) |
| `--scale N` | forza la scala dell'interfaccia (1, 1.25, 1.5, 2 ...) |
| `--reinstall` | riesegue l'installer di FL, ad esempio per aggiornare FL |
| `--no-desktop` | niente voce di menu, icona e gestore dei link |

## Comandi installati

| Comando | Uso |
|---|---|
| `flstudio` | avvia FL Studio |
| `flstudio progetto.flp` | apre un progetto |
| `flstudio --kill` | chiude forzatamente FL e i processi Wine del prefix (se si blocca) |
| `flstudio --debug` | avvia con i log di Wine in `~/.cache/fl-studio-linux/debug.log` |
| `flstudio-wine Setup.exe` | esegue un programma Windows nel prefix di FL (installer dei plugin, `winecfg`, ...) |

## Requisiti

- Linux **x86_64** con `curl`, `tar`, `xz`, `sha256sum` (presenti quasi ovunque).
- Una sessione **X11**, oppure **Wayland con XWayland** (GNOME, KDE, Hyprland, Sway... lo hanno tutti).
- Le **librerie di sistema** che servono a Wine (X11, Vulkan/Mesa, audio, GnuTLS, FreeType).
  Il modo più semplice per averle è installare il pacchetto Wine della tua distribuzione, anche se
  non lo userai direttamente: vedi [TROUBLESHOOTING](docs/TROUBLESHOOTING.md#wine-non-parte).
- Circa **3 GB** liberi.

## Plugin VST

Vedi [docs/PLUGINS.md](docs/PLUGINS.md). In breve:

```bash
flstudio-wine ~/Downloads/NomePlugin_Setup.exe
```
Poi in FL: **Options → Manage plugins → Find installed plugins**.

## Aggiornare FL Studio

```bash
./install.sh --reinstall          # scarica e installa l'ultima versione
```

## Disinstallare

```bash
./uninstall.sh                    # chiede conferma
./uninstall.sh --keep-prefix      # rimuove solo lanciatori e Wine, lascia FL e plugin
```
I progetti in `~/Documents/Image-Line` non vengono toccati.

## Documentazione

- [docs/HOW-IT-WORKS.md](docs/HOW-IT-WORKS.md): ogni problema trovato, la causa e come è stato risolto (con le prove).
- [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md): problemi comuni e soluzioni.
- [docs/PLUGINS.md](docs/PLUGINS.md): installare e condividere plugin VST.
- [extras/hyprland.lua](extras/hyprland.lua): regole facoltative per Hyprland.

## Stato

| Funzione | Stato |
|---|---|
| Installazione, avvio, interfaccia | ✅ funziona |
| HiDPI (scala 2x) | ✅ con il DPI di Wine a 192 |
| Pannello Browser/SOUNDS (WebView2) | ✅ visibile; raro lampeggio residuo (1 frame su 40 nel test) |
| Modalità trial | ✅ |
| Login/sblocco licenza (`flstudio://`) | ⚠️ gestore configurato, non ancora verificato fino in fondo |
| Audio (FL Studio ASIO / WineASIO) | ⚠️ si apre, ma latenza e qualità non sono ancora state testate a fondo |

FL Studio è un prodotto di Image-Line. Questo repository contiene solo script e documentazione:
non distribuisce FL Studio, che viene scaricato dal sito ufficiale.

## Licenza

[MIT](LICENSE): vale per gli script e la documentazione di questo repository.
FL Studio, WebView2 e Wine hanno le loro licenze.
