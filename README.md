# HdR Map Mod

Minimapul și harta din World of Warcraft: Forever, live pe al doilea monitor.

- **Minimap:** minimapul din joc, mărit pe monitorul 2.
- **Map:** harta cu poziția ta live, chiar și cu harta închisă în joc. În open world trebuie pornită cu `/hdrmap world`; altfel addonul doarme în afara dungeonurilor. În dungeons arată planul cu bossii și camera în care ești, cu minimapul live lângă el.

## Ce conține

| Fișier | Rol |
| --- | --- |
| `HdR Map Mod.cmd` | Programul pentru Windows (PowerShell + C#, tot codul e în fișier) |
| `HdRMapMod/` | Addonul pentru WoW Forever (Interface 16001), cu planurile a 37 de instanțe |

## Instalare

1. Copiază folderul `HdRMapMod` în `World of Warcraft\_forever_\Interface\AddOns`.
2. Repornește jocul și bifează addonul la AddOns.
3. Pune jocul pe Windowed sau Windowed (Fullscreen).
4. Pornește `HdR Map Mod.cmd`.
5. Minimap: click pe centrul minimapului și trage până la margine, o singură dată.
6. Map: deschide harta (M) o dată în fiecare zonă, fără zoom.
7. Dungeons: cu programul pe Map, scrie o singură dată `/hdrmap scan` într-un oraș. Durează cam un minut și jumătate și salvează toate planurile.

## Taste

| Tastă | Acțiune |
| --- | --- |
| `1` / `2` | Minimap / Map |
| `S` | Alege din nou minimapul |
| Rotița, `+`, `-` | Zoom |
| Săgeți | Mută zona minimapului |
| `R` sau dublu click | Harta: fereastră / tot monitorul |
| `PageUp` / `PageDown` | Alt etaj, în dungeon |
| `M` | Alt monitor |
| `H` | Ascunde textul |
| `A` | În meniu: pornește sau oprește modul automat |
| `Esc` | Meniu, apoi închidere |

Harta se redimensionează trăgând de margini sau colțuri. Când e fereastră, o muți trăgând de interior. Mărimea și locul se salvează.

În joc: `M` în dungeon arată planul cu bossii (rotița schimbă etajul). Comenzi: `/hdrmap`, `/hdrmap scan`, `/hdrmap world`, `/hdrmap small`, `/hdrmap on`, `/hdrmap off`.

## Modul automat

Cu **AUTO IN DUNGEONS** pornit, programul stă ascuns lângă ceas, apare singur pe harta live când intri într-un dungeon, raid sau battleground și se ascunde la ieșire. Dublu click pe iconiță (sau pornirea lui încă o dată) îl deschide. Programul trebuie pornit o dată; addonul nu poate porni programe.

## Cum funcționează

Minimapul e oglindit cu funcția de ferestre din Windows (DWM). Pentru hartă, addonul desenează în colțul din stânga-sus o linie mică de pixeli cu poziția dată oficial de joc, iar programul o citește de pe ecran. Hărțile salvate stau în `%APPDATA%\MinimapMonitor2\maps`.

Programul nu folosește internetul, nu citește memoria jocului și nu trimite taste sau clickuri.

## De știut

- În instanțe jocul nu dă poziția addonurilor. Cercul YOU arată mijlocul camerei în care ești, după numele ei, nu poziția exactă. Unele camere sau dungeons nu au nume cunoscut.
- Grupul apare ca puncte în culoarea clasei. În open world pozițiile vin de la joc, doar pentru cei de pe aceeași hartă. În dungeon apar doar cei care au și ei addonul, după camera în care sunt.
- Pozițiile bossilor sunt aproximative. Scholomance are planul, dar fără bossi. The Underbelly (Dalaran) are bossii, dar fără imagine.
- Proiectul nu e afiliat cu Blizzard și nu e aprobat de Blizzard. Îl folosești pe riscul tău.

## Cu DungeonJournal

Dacă ai și addonul [DungeonJournal](https://www.curseforge.com/wow/addons/dungeonjournal), harta lui rămâne pe M. Deschide M o dată pe fiecare etaj: programul păstrează poza clară a hărții și desenează peste ea punctul live al lui DungeonJournal, și cu M închis. Rotița face zoom.

DungeonJournal calculează poziția doar cât timp are o hartă deschisă, așa că addonul îi ține harta mică pornită, dar invizibilă. `/hdrmap small` o arată sau o ascunde. Niciun cod sau date din DungeonJournal nu sunt incluse aici.

## Surse

Pozițiile bossilor, etajele și camerele vin din [DungeonPlanner](https://github.com/xdk78/DungeonPlanner) și sursele lui (licență MIT, vezi `HdRMapMod/LICENSES.txt`). Imaginile dungeonurilor sunt ale Blizzard și le desenează jocul din fișierele lui; niciuna nu e inclusă aici.

`tools/build_dungeons.py` regenerează `Dungeons.lua`, iar `python3 tests/run.py` testează addonul într-un joc simulat (are nevoie de `texlua`).
