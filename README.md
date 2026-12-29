# HdR Map Mod

Minimapul și harta din World of Warcraft: Forever, live pe al doilea monitor.

- **Minimap:** minimapul din joc, mărit pe monitorul 2.
- **Map:** harta zonei cu poziția ta live, chiar și cu harta închisă în joc. În dungeons arată ultimul plan deschis cu M, cu minimapul live lângă el.

## Ce conține

| Fișier | Rol |
| --- | --- |
| `HdR Map Mod.cmd` | Programul pentru Windows (PowerShell + C#, tot codul e în fișier) |
| `HdRMapMod/` | Addonul pentru WoW Forever (Interface 16001) |

## Instalare

1. Copiază folderul `HdRMapMod` în `World of Warcraft\_forever_\Interface\AddOns`.
2. Repornește jocul și bifează addonul la AddOns.
3. Pune jocul pe Windowed sau Windowed (Fullscreen).
4. Pornește `HdR Map Mod.cmd`.
5. Minimap: click pe centrul minimapului și trage până la margine, o singură dată.
6. Map: deschide harta (M) o dată în fiecare zonă sau dungeon, fără zoom.

## Taste

| Tastă | Acțiune |
| --- | --- |
| `1` / `2` | Minimap / Map |
| `S` | Alege din nou minimapul |
| Rotița, `+`, `-` | Zoom |
| Săgeți | Mută zona minimapului |
| `R` sau dublu click | Harta: fereastră / tot monitorul |
| `M` | Alt monitor |
| `H` | Ascunde textul |
| `Esc` | Meniu, apoi închidere |

Harta se redimensionează trăgând de margini sau colțuri. Când e fereastră, o muți trăgând de interior. Mărimea și locul se salvează.

În joc: `/hdrmap`, `/hdrmap on`, `/hdrmap off`.

## Cum funcționează

Minimapul e oglindit cu funcția de ferestre din Windows (DWM). Pentru hartă, addonul desenează în colțul din stânga-sus o linie mică de pixeli cu poziția dată oficial de joc, iar programul o citește de pe ecran. Hărțile salvate stau în `%APPDATA%\MinimapMonitor2\maps`.

Programul nu folosește internetul, nu citește memoria jocului și nu trimite taste sau clickuri.

## De știut

- În instanțe jocul nu dă poziția addonurilor, deci săgeata live merge doar în open world.
- Proiectul nu e afiliat cu Blizzard și nu e aprobat de Blizzard. Îl folosești pe riscul tău.
