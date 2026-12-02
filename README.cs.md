# GTA V Mod Switch

**Vypni všechny mody v GTA V** před hraním GTA Online a **zase je zapni** pro Story Mode – jedním dvojklikem.

[English](README.md)

- Funguje s **GTA V Legacy** i **GTA V Enhanced**
- Hru najde sám: **Steam**, **Epic Games** i **Rockstar Games Launcher**
- Zná běžné mody: `.asi` pluginy, ASI loadery, Script Hook V (+ .NET), ReShade, ENB, OpenIV / OpenRPF, složky `mods` a `scripts`, RAGE Plugin Hook / LSPDFR, Onigiri, Menyoo, ...
- Nic nemaže ani nepřepisuje: mody jen **přesune** do záložní složky a zpátky
- Nic se neinstaluje, u Steamu nejsou potřeba práva správce (požádá o ně, jen když to složka hry vyžaduje)

> [!WARNING]
> Nikdy nehraj GTA Online s nainstalovanými mody – hrozí ban účtu.
> Tenhle nástroj ti mody rychle odklidí, ale **neumí vrátit mody, které upravily původní soubory hry**
> (třeba přímo `update.rpf` místo složky `mods`). Pokud jsi to někdy udělal, ověř před hraním online
> soubory hry ve Steamu / Epicu / Rockstar Launcheru. Používáš na vlastní riziko.

## Stažení

1. Klikni na **Code → Download ZIP** a rozbal ho kamkoliv (třeba na Plochu).
2. Když Windows soubory označí jako stažené: pravé tlačítko na soubor → **Vlastnosti** → zaškrtni **Odblokovat**.

## Použití

| Soubor | Co dělá |
|---|---|
| `Mods OFF (for Online).bat` | Přesune všechny mody ze složky hry pryč |
| `Mods ON (Story Mode).bat` | Vrátí je zpátky |
| `GTA Mod Switch.bat` | Menu: OFF, ON, náhled, podrobnosti |

Nejdřív zavři hru i launcher.

**Hraní online:** spusť *Mods OFF*, z možností spuštění smaž `-nobattleye` (pokud ho tam máš) a spusť GTA Online.
**Zpátky do Story Mode:** spusť *Mods ON* a spusť Story Mode s vypnutým BattlEye.

Mody se uloží do složky vedle složky hry, například:

```
steamapps\common\Grand Theft Auto V Enhanced            <- hra
steamapps\common\_Grand Theft Auto V Enhanced MODS OFF  <- tvoje mody, když jsou vypnuté
```

Je na stejném disku jako hra, takže i obří mody se přesunou za vteřinu.

## Nějaký mod se nepřesunul?

Po *Mods OFF* skript vypíše soubory, které nechal ve složce hry, protože je nezná.
Pokud některý patří k modu, připiš jeho název do **`mods.txt`** (fungují i hvězdičky, např. `MujMod*`).
Řádek začínající `!` se nikdy nepřesune.

## Víc kopií GTA V

Pokud máš víc kopií (třeba Legacy i Enhanced), skript se zeptá, kterou použít, a zapamatuje si to
v `game-path.txt`. Smaž ten soubor, pokud chceš vybrat znovu.

## Příkazová řádka

```powershell
.\GTA-Mod-Switch.ps1 -Mode Off -DryRun          # náhled, nic nepřesune
.\GTA-Mod-Switch.ps1 -Mode Status               # co je kde
.\GTA-Mod-Switch.ps1 -Mode On -GamePath "D:\Games\GTA V"
```

`-NoPause` vynechá „Press Enter“ na konci.

## Licence

MIT. Nijak nesouvisí s Rockstar Games ani Take-Two Interactive a není jimi schválen.
