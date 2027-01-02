# HdR Map

![v0.3.0.0 beta - Updated on: 2nd January 2027](docs/version.svg)

Harta de dungeon din World of Warcraft: Forever, cu bossii și poziția ta live, pe al doilea monitor. Apare singură când intri într-un dungeon și se ascunde când ieși.

## ⬇️ [Descarcă HdR-Map.zip](https://github.com/tpggaming97-cloud/HdR-Map/raw/main/HdR-Map.zip)

Are două părți, și îți trebuie amândouă. Arhiva le conține pe ambele:

| Fișier | Ce face |
| --- | --- |
| `HdRMap/` | Addonul din joc (Interface 16001 și 16002). Doarme până intri într-un dungeon. |
| `HdR Map.exe` | Programul pentru Windows, care arată harta pe monitorul 2. |
| [`HdR Map.cmd`](HdR%20Map.cmd) | Nu e în arhivă. Același program, cu tot codul la vedere. Îți trebuie doar dacă Windows blochează `.exe`-ul; la pornire deschide o clipă o fereastră PowerShell. |

## Instalare

1. [Descarcă HdR-Map.zip](https://github.com/tpggaming97-cloud/HdR-Map/raw/main/HdR-Map.zip), apoi click dreapta pe arhivă → **Extract All**.
2. Copiază folderul `HdRMap` în `World of Warcraft\_forever_\Interface\AddOns`.
3. Atât. [DungeonJournal](https://www.curseforge.com/wow/addons/dungeonjournal) nu mai e necesar. Dacă îl ai deja, poate rămâne: atunci HdR Map folosește harta și poziția lui, ca înainte.
4. Pornește jocul și verifică la **AddOns** că `HdR Map` e bifat.
5. În opțiunile jocului, pune afișarea pe **Windowed** sau **Windowed (Fullscreen)**.
6. Deschide `HdR Map.exe` și pornește **Open by itself in dungeons**. Poți lăsa meniul deschis sau îl ascunzi lângă ceas: **X**, apoi **No, just hide it until a dungeon**.

**Ai deja versiunea cu folderul `HdRMapMod`?** Pune `HdRMap` lângă el, fără să-l ștergi pe cel vechi. Intră în joc cu un caracter și scrie `/reload` când îți cere addonul. Setările și tastele se mută singure, apoi poți șterge `HdRMapMod`.

Verificare: scrie `/hdrmap` în chat. Se deschide fereastra addonului, iar în **Home** trebuie să scrie `On, asleep until you enter a dungeon`.

## Noutăți pe versiuni

- **0.3.0.0 beta**:
  - **Poziția live fără DungeonJournal**, în dungeonurile vechi și noi. Programul te găsește după minimapul de pe ecran, iar punctul e acum o săgeată care arată încotro te uiți, cu mărime reglabilă
  - **Portretele bossilor** în loc de cifre, cu **X** pe cei omorâți, și pe monitorul 2. Poți ascunde numele și poți schimba separat mărimea portretelor și a numelor
  - **Tracker în dungeon**: timp, XP, valoarea loot-ului, bossi și monștri rari, în trei forme și două stiluri. Îl redimensionezi liber
  - **Bossi noi pe hărți** și locuri verificate din nou, în dungeonuri și raiduri. Dungeonurile noi, Scholomance și The Underbelly au plan propriu
  - Iconiță pentru intrare, fără linii negre între bucățile hărților, nume care nu se mai acoperă între ele, titlul hărții pe fundal închis
  - Lista de taste arată starea addonului cu verde sau roșu și are butoane pentru mărimi
  - Merge și pe versiunea 1.60.2 a jocului (PTR)
- **0.2.0.2 beta**: meniu nou în program, setări, mărimi presetate pentru hartă, harta se deschide singură la scanare și nu mai acoperă jocul
- **0.2.0.1 beta**: reparații la harta mică, poze, scanare, oprire și taste
- **0.2.0 beta**: design complet nou pentru fereastră, distanță și orientare la meniul rapid, logo nou
- **0.1.9 beta**: fereastră proprie, meniu rapid cât ții tasta, buton la minimap, mesaj de bun venit
- **0.1.8 beta**: face singur poza hărții la fiecare etaj, consum mult mai mic în dungeon
- **0.1.7 beta**: addonul doarme în afara dungeonurilor, mesaj în chat când intri și ieși
- **0.1.6 beta**: mod automat, punct semitransparent când poziția e veche
- **0.1.5 beta**: punctul live pe harta clară, copiată din `M`, cu întârziere mai mică
- **0.1.4 beta**: harta live din DungeonJournal pe monitorul 2, rămâne pornită după ce închizi `M`
- **0.1.3 beta**: reparat pâlpâitul hărții și al cursorului
- **0.1.2 beta**: membrii grupului pe hartă
- **0.1.1 beta**: planuri pentru 37 de instanțe, cu bossi și camera ta
- **0.1.0 beta**: minimapul și harta live pe monitorul 2, fereastră redimensionabilă

## Cum îl folosești

1. După ce pornești PC-ul, deschide o dată `HdR Map.exe`. Addonul nu poate porni programe.
2. Intră într-un dungeon. Harta apare singură pe monitorul 2.
3. Prima dată pe fiecare etaj, planul apare o dată în joc, circa două secunde, în afara luptei. Atunci i se face poza pentru monitorul 2. Nu trebuie să deschizi harta.
4. Când ieși, programul se ascunde singur.

Ca să te găsească repede, nu te uita drept în jos în prima secundă: addonul are nevoie să vadă spre orizont.

Punctul portocaliu ești tu. Dacă devine semitransparent, poziția e veche și se recalculează.

## Mesaje în chat

| Când | Mesajul |
| --- | --- |
| Intri într-un dungeon | `HdR Map: Ragefire Chasm - live map is up on monitor 2. Good luck!` |
| Ieși din dungeon | `HdR Map: Ragefire Chasm - you left, monitor 2 goes to sleep until the next dungeon.` |
| Ieși, cu `/hdrmap world` pornit | `HdR Map: Ragefire Chasm - you left, monitor 2 is back to the zone map.` |

Numele dungeonului se schimbă după locul în care ești. Mesajul vine din addon, care nu știe dacă programul e deschis: dacă îl vezi, dar monitorul 2 e gol, pornește `HdR Map.exe`.

## Fereastra addonului

Se deschide cu `/hdrmap`, cu click pe butonul de la minimap sau cu o tastă aleasă de tine.

| Tab | Ce găsești |
| --- | --- |
| **Home** | Unde ești, pornit/oprit, harta în open world, harta mică și comenzile |
| **Quick menu** | Cum arată meniul rapid și ce comenzi apar în el |
| **Tracker** | Forma, stilul, mărimea și ce arată trackerul. Cât e deschis tabul, vezi un exemplu pe ecran |
| **Keys** | Tastele pentru meniul rapid, fereastră și tracker, butonul de la minimap |
| **Guide** | Pașii de pornire |

### Meniul rapid

Comenzile ca iconițe, pe o singură tastă. Ții tasta apăsată, muți mouse-ul pe o comandă și dai drumul. Dacă dai drumul în altă parte, doar se închide. Se deschide și cu click dreapta pe butonul de la minimap.

Poți alege comenzile din el, mărimea, distanța, câte stau pe un rând, orientarea (orizontal sau vertical), transparența și dacă are fundal sau doar pătrate. Îl muți trăgând de el.

## Comenzi în joc

| Comandă | Ce face |
| --- | --- |
| `/hdrmap` | Deschide sau închide fereastra |
| `/hdrmap quick` | Deschide sau închide meniul rapid |
| `/hdrmap status` | Arată în chat ce vede addonul acum: harta, poziția, grupul |
| `/hdrmap help` | Lista comenzilor în chat |
| `/hdrmap world` | Pornește sau oprește harta live și în open world |
| `/hdrmap small` | Arată sau ascunde o hartă mică a dungeonului, în joc. O muți trăgând de ea |
| `/hdrmap names` | Arată sau ascunde numele bossilor pe harta din joc (`M`). Pe al doilea monitor apeși `N`. |
| `/hdrmap tracker` | Deschide sau închide trackerul din dungeon: timp, XP din monștri, valoarea loot-ului la vendor, bossii omorâți și monștrii rari. Îi poți da o tastă din meniu, la **Keys** |
| `/hdrmap scan` | Salvează dintr-o dată toate planurile. Cam patru minute, într-un oraș, cu programul deschis pe **Map**. Nu e obligatoriu, dar merită făcut o dată: după el, programul știe toate etajele |
| `/hdrmap photo` | Reface pozele hărților de dungeon |
| `/hdrmap off` / `/hdrmap on` | Oprește sau pornește addonul |

## Programul

Meniul e o fereastră mică, pe care o muți trăgând de partea de sus. Are **Minimap** (minimapul din joc, mărit), **Map** (harta live), **Open by itself in dungeons** (modul automat), **Show on** (monitorul) și setările, pe butonul de lângă X. Când e ascuns, îl deschizi cu dublu click pe iconița de lângă ceas; cu click dreapta poți opri modul automat sau închide programul.

La primul **Minimap** dai click pe centrul minimapului și tragi până la marginea lui.

| Tastă | Acțiune |
| --- | --- |
| `1` / `2` | Minimap / Map |
| `A` | În meniu: modul automat pornit / oprit |
| `S` | În meniu: setări |
| Rotița, `+`, `-` | Zoom |
| Săgeți stânga / dreapta | Pe hartă: săgeata ta mai mică / mai mare. La fel cu butoanele − și + din lista de taste |
| Săgeți sus / jos | Pe hartă: portretele bossilor și iconița intrării mai mari / mai mici. La fel cu butoanele − și + din lista de taste |
| `,` / `.` | Pe hartă: numele bossilor mai mici / mai mari, separat de portrete. La fel cu butoanele − și + |
| `N` | Pe hartă: arată sau ascunde numele bossilor |
| `Ctrl` + rotița | Harta: mai mare / mai mică (în setări poți inversa cu rotița simplă) |
| `P` | Harta: următoarea mărime presetată |
| `R` sau dublu click | Harta: fereastră / tot monitorul |
| `PageUp` / `PageDown` | Alt etaj, pe planurile de rezervă |
| `S` | În Minimap: alege din nou minimapul |
| Săgeți | Mută zona minimapului |
| `M` | Alt monitor |
| `H` | Ascunde textul |
| `Esc` | Meniu, apoi închidere |

În setări alegi mărimea hărții (Full, Large, Medium, Small), locul ei pe monitor, ce face rotița, dacă stă peste celelalte ferestre și cât de mare e săgeata ta (50-200%). Harta se redimensionează și trăgând de margini sau colțuri. Când e fereastră, o muți trăgând de interior. Mărimea și locul se salvează.

## Dacă nu merge

| Problema | Ce încerci |
| --- | --- |
| `/hdrmap` nu răspunde | Addonul nu e bifat la AddOns. Bifează-l și dă `/reload`. |
| Monitorul 2 rămâne gol în dungeon | Deschide `HdR Map.exe` și verifică să fie pornit **Open by itself in dungeons**. Jocul nu trebuie să fie minimizat. |
| Harta apare, dar nu se actualizează | După un update, închide programul, deschide-l din nou și dă `/reload` în joc. |
| Nu apare punctul | Ridică puțin camera spre orizont și rotește-te. Scrie `/hdrmap status`. Cu DungeonJournal instalat, vezi dacă îl arată el pe `M`. |
| Punctul e mereu deplasat pe un etaj | Vezi „Dungeonurile noi” mai jos. |
| Harta e neclară | Deschide `M` cât mai mare, fără zoom, ține-l o secundă și închide-l. |

## Cum funcționează

Addonul desenează în colțul din stânga-sus al jocului o linie foarte subțire, aproape neagră, cu poziția și starea hărții. Programul o citește de pe ecran, copiază poza hărții când deschizi `M` și desenează punctul peste ea. Minimapul e oglindit cu funcția de ferestre din Windows (DWM). Hărțile salvate stau în `%APPDATA%\MinimapMonitor2\maps`.

Programul nu folosește internetul, nu citește memoria jocului și nu trimite taste sau clickuri.

Poziția live din dungeon o calculează addonul. Jocul nu o dă, dar săgeata lui de urmărire arată spre orice stăpân de zbor, oricât de departe. Addonul urmărește pe rând mai mulți, cu săgeata ascunsă, și din direcțiile lor află unde ești. Când ieși, pune la loc ce urmăreai tu. Codul e scris de la zero; nimic din DungeonJournal nu e inclus.

Cât timp ești în dungeon, săgeata jocului spre un quest nu se vede.

### Dungeonurile noi

Dungeonurile apărute în Forever și Scholomance nu au o hartă proprie în joc. Planurile lor sunt făcute din bucăți de minimap, iar locul fiecărei bucăți în lume l-am luat din fișierele jocului. Punctul apare singur, ca în celelalte. Planul pentru The Underbelly (Dalaran) e făcut la fel, iar locul bossilor pe el e aproximativ.

Când jocul nu arată destule repere, punctul nu dispare: merge mai departe după viteza ta, direcția camerei și tastele de mers, și e desenat mai șters, ca să știi că e doar estimat. La intrare pornește de la ușa dungeonului sau de unde ai intrat data trecută. Un punct estimat poate fi greșit cu zeci de yarzi, mai ales dacă te uiți mult timp în jos.

În toate dungeonurile, și vechi, și noi, programul se uită și la minimapul de pe ecran: îl caută pe plan și pune punctul exact acolo, pentru că ești mereu în mijlocul minimapului. Minimapul trebuie să fie vizibil în joc și opțiunea `Rotate Minimap` să fie oprită. Programul doar privește ecranul, nu citește memoria jocului. Pe monitorul 2 se vede doar harta mare, nu și minimapul. Tot din minimap citește și încotro te uiți: punctul e o săgeată. Când săgeata ta nu se vede clar, rămâne punct.

În dungeonurile vechi, harta jocului e desenată de mână și nu seamănă cu minimapul. De aceea addonul compune o a doua planșă, din imaginile de minimap ale jocului, iar programul caută pe ea. Dacă minimapul nu se potrivește cu etajul știut, programul îl caută și pe celelalte etaje și schimbă singur harta. Punctul tot poate lipsi sau poate fi doar estimat când minimapul e acoperit, întunecat sau arată o cameră foarte mică.

De la versiunea 1.60.2 (acum pe PTR), jocul nu mai lasă addonurile să folosească săgeata de urmărire. Acolo punctul vine doar din minimap, deci minimapul trebuie să fie vizibil. Dacă nu se potrivește o clipă, punctul rămâne șters la ultimul loc.

Pe versiunile mai vechi, fără minimap, în The Drowned City, Alcaz Prison și Dreambound Pinnacle (Hyjal Summit) sunt puține repere în jur, așa că acolo punctul e estimat mai des. Îl ajuți dacă rotești camera spre restul lumii și nu te uiți abrupt în jos. În Hyjal Summit, prima dată când intri, punctul poate apărea abia după câteva secunde.

Dacă punctul e mereu deplasat pe un etaj, îl poți corecta: deschizi `M`, ții `Alt` și dai click pe plan exact unde stai. Mergi departe și mai faci o dată.

## De știut

- În dungeonuri jocul nu dă addonurilor poziția, iar addonul o află prin calcul. Când te uiți abrupt în jos poate întârzia câteva secunde, iar un update al jocului o poate opri.
- Raidurile și battlegroundurile contează ca dungeon.
- Când poziția nu se poate afla, vezi camera: cercul **YOU** arată mijlocul ei. Unele dungeonuri nu au camere cunoscute.
- Grupul apare ca puncte în culoarea clasei. În dungeon îi vezi doar pe cei care au și ei addonul. Pe harta lui DungeonJournal nu e desenat.
- Pe planurile de rezervă pozițiile bossilor sunt aproximative.
- Windows sau antivirusul te pot avertiza la prima pornire, pentru că programul nu e semnat. La **Windows protected your PC**: **More info**, apoi **Run anyway**.
- Proiectul nu e afiliat cu Blizzard și nu e aprobat de Blizzard. Îl folosești pe riscul tău.

## Surse

Bossii, etajele și camerele din planurile de rezervă vin din [DungeonPlanner](https://github.com/xdk78/DungeonPlanner) și sursele lui (licență MIT, vezi `HdRMap/LICENSES.txt`). Locurile și portretele bossilor sunt completate cu date din [CMaNGOS Classic-DB](https://github.com/cmangos/classic-db), [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) și [Forever Dungeon Routes](https://github.com/Checkov23/ForeverDungeonRoutes), iar numele monștrilor rari sunt verificate cu sursele trecute în același fișier. Fontul ferestrei este [Outfit](https://github.com/Outfitio/Outfit-Fonts) (SIL Open Font License, vezi `HdRMap/fonts/OFL.txt`). Imaginile dungeonurilor sunt ale Blizzard și le desenează jocul din fișierele lui; niciuna nu e inclusă aici.

`tools/build_exe.ps1` face `HdR Map.exe` din codul aflat în `HdR Map.cmd`, cu compilatorul inclus în Windows. `tools/pack_zip.py` face arhiva de descărcat; pe GitHub se reface singură când se schimbă addonul sau programul. Locurile stăpânilor de zbor și marginile hărților sunt din tabelele jocului, luate de pe [wago.tools](https://wago.tools); `tools/build_markers.py` face din ele `Markers.lua`. `tools/build_places.py` află la fel locul planurilor din dungeonurile noi și scrie `Places.lua`. `tools/build_dungeons.py` regenerează `Dungeons.lua`, `tools/arrange_names.py` așază numele bossilor ca să nu se acopere, iar `python3 tests/run.py` (și cu `own.lua`) plus `tests/live.lua`, `tests/menu.lua` și `tests/tracker.lua` (pornite cu `luajit`, urmate de `HdRMap`) testează addonul într-un joc simulat (are nevoie de `texlua`).
