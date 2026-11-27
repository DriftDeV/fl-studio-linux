# Plugin VST

FL Studio gira dentro Wine, quindi carica solo **plugin per Windows a 64 bit**
(`.dll` VST2, `.vst3`, CLAP per Windows). I plugin nativi per Linux (VST/LV2/CLAP Linux) non sono visibili.

Il "disco C:" di FL è `~/.wine-flstudio/drive_c`.

## Installare un plugin con installer

```bash
flstudio-wine ~/Downloads/NomePlugin_Setup.exe
flstudio-wine msiexec /i ~/Downloads/plugin.msi
```
L'installer si apre come su Windows. Lascia i percorsi predefiniti:

| Formato | Cartella (Windows) | Cartella (Linux) |
|---|---|---|
| VST3 | `C:\Program Files\Common Files\VST3` | `~/.wine-flstudio/drive_c/Program Files/Common Files/VST3` |
| VST2 | `C:\Program Files\Common Files\VST2` o `C:\Program Files\VSTPlugins` | `~/.wine-flstudio/drive_c/Program Files/...` |

## Plugin senza installer

Copia il file nella cartella giusta:
```bash
cp ~/Downloads/Plugin.vst3 ~/.wine-flstudio/drive_c/Program\ Files/Common\ Files/VST3/
```

## Farli vedere a FL

**Options → Manage plugins → Find installed plugins.** Poi metti la stellina ai plugin che vuoi
nel menu *Add*.

## Usare plugin che stanno altrove

Wine vede tutto il filesystem Linux come disco **Z:**, quindi `~/VST` è `Z:\home\<utente>\VST`.
Aggiungi il percorso in **Manage plugins → Plugin search paths** e ripeti la scansione.

Funziona anche con la partizione di un Windows in dual boot, se è montata, ma solo per i plugin
"portatili". Quelli che su Windows hanno scritto chiavi di registro o licenze vanno reinstallati
con il loro installer dentro il prefix.

## Compatibilità (indicativa)

| Di solito funzionano | Funzionano con qualche problema | Di solito non funzionano |
|---|---|---|
| Plugin nativi Image-Line, Vital, Surge XT, TAL, Valhalla, Serum | Native Instruments (Kontakt, Native Access), plugin con interfaccia web o OpenGL | Plugin protetti da iLok/PACE (molti Waves, UAD, Slate), plugin che richiedono driver hardware |

Se l'interfaccia di un plugin è nera o lampeggia, il problema è dello stesso tipo del pannello
SOUNDS (vedi [HOW-IT-WORKS §4](HOW-IT-WORKS.md)).
