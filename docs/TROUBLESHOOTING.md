# Risoluzione dei problemi

Prima di tutto avvia FL con i log attivi e guarda il file:
```bash
flstudio --debug
less ~/.cache/fl-studio-linux/debug.log
```

## "The validity of the program could not be verified"
Stai usando un Wine più vecchio della 11.21. Succede quasi sempre se lanci FL con `wine` di
sistema o da una vecchia voce di menu. Usa `flstudio` o la voce "FL Studio" creata dallo script.
Dettagli: [HOW-IT-WORKS §1](HOW-IT-WORKS.md#1-verifica-della-firma).

## Wine non parte
`install.sh` si ferma con *"Wine non parte: mancano librerie di sistema"*.
La build portatile usa le librerie della tua distribuzione. Il modo più semplice per averle tutte
è installare il pacchetto Wine della distribuzione (non verrà usato per FL):

| Distribuzione | Comando |
|---|---|
| Arch / Manjaro / EndeavourOS / Omarchy | `sudo pacman -S wine` |
| Debian / Ubuntu / Mint / Pop!_OS | `sudo apt install wine` |
| Fedora | `sudo dnf install wine` |
| openSUSE | `sudo zypper install wine` |

Poi rilancia `./install.sh`, oppure fai fare tutto allo script con `./install.sh --install-deps`.
Lo script elenca le librerie mancanti nel messaggio `Mancano librerie di sistema: ...`.

## Pannello Browser/SOUNDS nero o lampeggiante
1. Controlla che FL sia stato avviato con `flstudio`: `pgrep -fa msedgewebview2 | grep -c CalculateNativeWinOcclusion` deve dare più di 0.
2. Controlla che il prefix non usi il driver Wayland:
   `flstudio-wine reg query 'HKCU\Software\Wine\Drivers' /v Graphics` deve dare `x11`.
3. Se lampeggia ancora, prova altri flag in `~/.config/fl-studio-linux/config`, ad esempio:
   `FLS_WEBVIEW2_ARGS="--disable-features=CalculateNativeWinOcclusion --disable-backgrounding-occluded-windows --disable-gpu-compositing"`.

Spiegazione completa: [HOW-IT-WORKS §4](HOW-IT-WORKS.md#4-pannello-browsersounds-nero-o-lampeggiante-webview2).

## Interfaccia troppo piccola o troppo grande
```bash
./install.sh --scale 2      # oppure 1, 1.25, 1.5 ...
```
(Non reinstalla FL: aggiorna solo il DPI.)

## FL si blocca o non si chiude
```bash
flstudio --kill
```

## Crash all'avvio con MangoHud
Se hai `MANGOHUD=1` a livello globale, avvia sempre FL con `flstudio`, che lo disattiva.

## Il login o "Unlock FL Studio" non torna in FL
Il browser deve aprire i link `flstudio://` con FL. Controlla:
```bash
xdg-mime query default x-scheme-handler/flstudio    # deve dare flstudio-url-handler.desktop
```
Se dà altro: `xdg-mime default flstudio-url-handler.desktop x-scheme-handler/flstudio`.

## Audio
FL usa per default l'uscita di Wine, che passa da PulseAudio/PipeWire.
In **Options → Audio settings** scegli **FL Studio ASIO** per una latenza più bassa.
Se senti scatti, aumenta il buffer (es. 512 campioni). Per latenze molto basse si può installare
[WineASIO](https://github.com/wineasio/wineasio) nel prefix (non ancora testato con questo setup).

## Errori `RoGetActivationFactory`, `not registered`, `TokenSecurityAttributes` nei log
Si possono ignorare: vedi [HOW-IT-WORKS §7](HOW-IT-WORKS.md#7-messaggi-nei-log-che-si-possono-ignorare).
