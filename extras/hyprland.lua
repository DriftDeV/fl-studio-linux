-- Regole facoltative per Hyprland (configurazione Lua, Hyprland 0.56 / Omarchy).
-- Copia queste righe in fondo a ~/.config/hypr/hyprland.lua e poi esegui `hyprctl reload`.
-- `o.window` è un helper di Omarchy. Su Hyprland senza Omarchy usa hl.window_rule
-- con le stesse proprietà.

-- Finestra principale di FL massimizzata; i dialoghi (impostazioni, plugin) restano flottanti.
o.window({ class = "^fl64\\.exe$", title = "^FL Studio.*$" }, { maximize = true })

-- FL crea una finestra ausiliaria senza titolo (400x400): falla flottare invece di
-- occupare metà schermo in tiling.
o.window({ class = "^fl64\\.exe$", title = "^$" }, { float = true })

-- Con le versioni di Hyprland che usano hyprland.conf la sintassi delle window rule è diversa
-- e cambia spesso: controlla la wiki di Hyprland e usa le stesse corrispondenze
-- (class fl64.exe; title "FL Studio..." -> maximize; title vuoto -> float).
