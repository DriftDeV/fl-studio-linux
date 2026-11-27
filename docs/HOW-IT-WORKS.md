# Come funziona e perché

Questo documento registra ogni problema incontrato installando FL Studio 2026 (26.1.7.5654) con Wine,
la causa reale e la soluzione adottata da `install.sh` e dai lanciatori.

Sistema di test (27/11/2026): Arch Linux / Omarchy, kernel 7.2, Hyprland 0.56.2 (Wayland + XWayland),
schermo 2880x1800 con scala 2, GPU Intel HD 630 + AMD Radeon Pro 555/560.

---

## 1. Verifica della firma

**Sintomo:** l'installazione va a buon fine, ma all'avvio FL mostra la finestra *"Verification error"*:

> The validity of the program could not be verified. Please reinstall it and try again.

**Causa:** dalla versione 26.1.4 FL verifica la propria firma digitale Authenticode all'avvio.
Fino a Wine 11.20, `crypt32` scarta firme valide (non riordina gli attributi PKCS#7), quindi
la verifica fallisce anche con l'installer ufficiale integro. L'installer di test era firmato
da Image-Line con un certificato DigiCert valido.

**Soluzione:** **Wine ≥ 11.21**, dove il bug è corretto. Ad Arch, al momento del test, mancava
ancora (c'era la 11.20). Lo script usa quindi una build portatile di
[Kron4ek/Wine-Builds](https://github.com/Kron4ek/Wine-Builds), verificata con `sha256sums.txt`
e installata nella home, senza toccare il Wine di sistema.

Come l'abbiamo trovato: con `WINEDEBUG=trace+msgbox` il testo della finestra compare nel log
(`MSGBOX_OnInit L"The validity of the program could not be verified..."`).

Fonti: forum Image-Line, thread "Linux: The validity of the program could not be verified";
note di rilascio di Wine 11.21 (Phoronix, GamingOnLinux, 30/10/2026).

## 2. Interfaccia minuscola su schermi HiDPI

**Sintomo:** su uno schermo con scala 2 FL è leggibile a fatica.

**Causa:** le app X11 su Wayland (XWayland) spesso non vengono scalate. Omarchy, per esempio,
usa `xwayland:force_zero_scaling = true` per non averle sfocate, e Wine usa per default 96 DPI.

**Soluzione:** DPI di Wine = 96 × scala, in `HKCU\Control Panel\Desktop\LogPixels`
(192 per scala 2). FL è DPI-aware e scala l'interfaccia in modo nitido.
Per cambiarlo: `./install.sh --scale 1.5`.

## 3. MangoHud fa crashare le app

**Sintomo:** su sistemi con `MANGOHUD=1` impostato a livello globale (es. `/etc/environment.d`),
le app Vulkan sotto Wine possono andare in segfault.

**Soluzione:** i lanciatori esportano `MANGOHUD=0`.

## 4. Pannello Browser/SOUNDS nero o lampeggiante (WebView2)

**Sintomo:** il pannello a sinistra (Browser → SOUNDS) diventa nero per qualche istante e poi
torna normale. A volte resta nero a lungo.

**Causa:** quel pannello **non è un controllo nativo di FL**: è una pagina web disegnata da
**Microsoft Edge WebView2** (Chromium 149). La disegna un processo separato,
`msedgewebview2.exe`, dentro una finestra figlia di FL. Il profilo si trova in
`AppData/Roaming/Image-Line/Edge/EBWebView`.

Indagine (screenshot a raffica ogni ~0,1 s, misurando la frazione di pixel neri nell'area
del pannello, con il cursore fermo e in movimento):

| Configurazione | Frame neri |
|---|---|
| Wine X11, WebView2 predefinito (GPU) | 3/40 e 1/60 |
| **Driver Wayland di Wine** | il pannello è **sempre** nero |
| X11 + `--disable-gpu --disable-gpu-compositing` | 5/180, e in un avvio nero per oltre un minuto |
| X11 + `--use-angle=vulkan` + occlusione disattivata | 6/60 |
| **X11 + occlusione disattivata (scelta)** | **0/180** in 3 avvii; 1/40 nella verifica finale |

Cosa abbiamo trovato:
- **Driver Wayland di Wine:** non mostra le finestre figlie che appartengono a un altro processo,
  quindi WebView2 non si vede mai. Per questo lo script imposta `Graphics=x11`.
- **Processo GPU:** è andato in crash due volte, con un dump in `EBWebView/Crashpad/reports`,
  codice `0x80000003`, modulo `msedge.dll`, ANGLE D3D11 su `wined3d`. La prima volta era attivo
  il driver Wayland, la seconda c'era una chiusura forzata di FL. Chromium riavvia il processo GPU
  da solo. Il rendering software (`--disable-gpu`) evita il crash ma peggiora il problema del nero.
- **Occlusione:** la causa principale del nero è il calcolo dell'occlusione delle finestre native
  di Chromium (`CalculateNativeWinOcclusion`). Sotto Wine Chromium crede che la finestra sia coperta
  e smette di disegnarla.

**Soluzione** (in `lib/env.sh`; WebView2 legge la variabile da qualsiasi app che lo ospita):
```
WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS="--disable-features=CalculateNativeWinOcclusion --disable-backgrounding-occluded-windows"
```
Si può cambiare con `FLS_WEBVIEW2_ARGS` in `~/.config/fl-studio-linux/config`.
Per verificare che i flag siano attivi:
`pgrep -fa msedgewebview2 | grep -c CalculateNativeWinOcclusion` deve dare un numero > 0.

## 5. Voci di menu che usano il Wine sbagliato

**Sintomo:** dopo l'installazione compaiono "FL Studio 2026" e "More..." nel menu, ma aprendole
torna l'errore di verifica della firma.

**Causa:** `winemenubuilder` crea le voci con `wine` dal `PATH`, cioè il Wine di sistema, che è
troppo vecchio.

**Soluzione:** lo script rimuove quelle voci, crea `flstudio.desktop` e
`flstudio-url-handler.desktop` che puntano a `~/.local/bin/flstudio`, e i lanciatori
disattivano `winemenubuilder` perché un aggiornamento di FL non le ricrei.

Le build di Kron4ek **non includono `winemenubuilder.exe`**: un prefix creato da zero dallo script
non genera né voci né icone. Per questo l'icona viene estratta direttamente da `FL64.exe` con
`lib/extract-icon.py` (solo libreria standard di Python), che legge le risorse `RT_GROUP_ICON`/`RT_ICON`
del PE e salva l'immagine PNG 256x256. Senza Python si usa l'icona generica `audio-x-generic`.

## 5b. L'installer non "finisce" mai

Il setup di WebView2 incluso in FL lascia attivo `MicrosoftEdgeUpdate.exe /c`, quindi
`wineserver -w` (aspetta la fine di tutti i processi del prefix) resta bloccato per sempre.
Lo script, dopo l'installer, chiude il prefix con `wineserver -k`. L'installer inoltre esce con
codici diversi da 0 (es. 199) anche quando va a buon fine: lo script considera riuscita
l'installazione se esiste `FL64.exe`.

## 6. Finestre su window manager a tiling

Su Hyprland la finestra principale veniva affiancata a metà schermo, e una finestra ausiliaria
di FL senza titolo (400x400, bianca) finiva in tiling. Regole facoltative in
[`extras/hyprland.lua`](../extras/hyprland.lua): finestra principale massimizzata, finestra
senza titolo flottante.

## 7. Messaggi nei log che si possono ignorare

Con `flstudio --debug` compaiono errori come:
```
err:combase:RoGetActivationFactory Failed to find library for L"Windows.System...."
err:ole:com_get_class_object class {daa52b27-8897-50af-ada5-c6c71bb64e17} not registered
err:ntdll:NtQueryInformationToken Unhandled token information class TokenSecurityAttributes
```
Sono componenti WinRT/COM di Windows che Wine non implementa. FL li prova all'avvio e prosegue
senza: non influenzano grafica né audio.
