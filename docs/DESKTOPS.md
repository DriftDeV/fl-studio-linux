# Distribuzioni e desktop

`install.sh` funziona su qualsiasi distribuzione x86_64 perché usa una build **portatile** di Wine:
cambiano solo le librerie di sistema e il modo in cui il desktop gestisce la scala HiDPI.

| Distribuzione | Dipendenze (se lo script le segnala come mancanti) | Stato |
|---|---|---|
| Arch, Manjaro, EndeavourOS, Omarchy | `sudo pacman -S --needed wine` | ✅ testato (Omarchy/Hyprland) |
| Fedora (Workstation/GNOME, KDE Spin) | `sudo dnf install wine` | ⚠️ supportato, non ancora testato |
| Ubuntu, Kubuntu, Debian, Mint, Pop!_OS | `sudo apt install wine` | ⚠️ supportato, non ancora testato |
| openSUSE Tumbleweed/Leap | `sudo zypper install wine` | ⚠️ supportato, non ancora testato |

Lo script controlla le librerie da solo (FreeType, Fontconfig, GnuTLS, X11, Vulkan, Mesa,
PulseAudio/PipeWire, ALSA). Se ne manca qualcuna ti dice il comando esatto per la tua distribuzione,
oppure le installa lui se lo lanci con `./install.sh --install-deps`. In quel caso ti chiede la
password di sudo. Il pacchetto `wine` della distribuzione serve solo a portarsi dietro le librerie:
FL usa comunque il Wine portatile ≥ 11.21.

Se hai provato il repository su una distribuzione o un desktop segnati "non ancora testato",
apri una issue con l'esito: aggiorniamo la tabella.

---

## Scala HiDPI

FL gira come app X11 (tramite XWayland su Wayland). Ogni desktop scala le app X11 in modo diverso,
e lo script imposta il DPI di Wine di conseguenza (lo trovi alla riga `prefix pronto (scala ... DPI)`).
Puoi sempre forzarlo, senza reinstallare FL:

```bash
./install.sh --scale 2     # 1, 1.25, 1.5, 2 ...
```

### GNOME (Ubuntu, Fedora Workstation)
- **Wayland (predefinito):** GNOME ingrandisce da solo le app X11, quindi lo script lascia 96 DPI.
  Su schermi HiDPI FL ha la dimensione giusta ma è un po' **sfocato**.
  Per averlo nitido (GNOME 47+), attiva la scala nativa di XWayland e rilancia lo script:
  ```bash
  gsettings set org.gnome.mutter experimental-features "['scale-monitor-framebuffer', 'xwayland-native-scaling']"
  # esci e rientra nella sessione, poi:
  ./install.sh --scale 2
  ```
- **X11:** lo script legge la scala dalle impostazioni di GNOME (`Xft.dpi`).

### KDE Plasma (Fedora KDE, Kubuntu, openSUSE)
In **Impostazioni di sistema → Schermo e monitor → Applicazioni legacy (X11)**:
- **"Applicano da sole la scala"** (predefinito): FL è nitido. Lo script legge la scala da `Xft.dpi`.
- **"Scalate dal sistema":** KWin ingrandisce FL (un po' sfocato) e lo script lascia 96 DPI.

Se hai cambiato questa impostazione dopo l'installazione, rilancia `./install.sh` (oppure usa `--scale`).

### Hyprland (Omarchy)
Omarchy non scala le app X11 (`xwayland:force_zero_scaling`), quindi lo script usa la scala del
monitor (`hyprctl monitors`). Regole facoltative per le finestre: [extras/hyprland.lua](../extras/hyprland.lua).

### Altri (Sway, Xfce, Cinnamon, ...)
Lo script prova `Xft.dpi`. Se non lo trova usa 1, e in quel caso conviene indicare `--scale` a mano.

---

## Altre differenze

- **Menu delle applicazioni:** la voce "FL Studio" va in `~/.local/share/applications`, che GNOME,
  KDE e gli altri leggono da soli. Su KDE lo script aggiorna anche la cache del menu (`kbuildsycoca6`).
- **Audio:** Fedora e Ubuntu recenti usano PipeWire, che Wine vede come PulseAudio. In FL scegli
  **FL Studio ASIO** in *Options → Audio settings*.
- **Wayland senza XWayland:** non supportato. Il driver Wayland di Wine non mostra il pannello
  Browser/SOUNDS (vedi [HOW-IT-WORKS §4](HOW-IT-WORKS.md)).
