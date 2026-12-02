# GTA V Mod Switch

Turn **all your GTA V mods off** before playing GTA Online, and **back on** for Story Mode, with one double-click.

[Česky / Czech](README.cs.md)

- Works with **GTA V Legacy** and **GTA V Enhanced**
- Finds the game on its own: **Steam**, **Epic Games** and **Rockstar Games Launcher**
- Knows the common mod files: `.asi` plugins, ASI loaders, Script Hook V (+ .NET), ReShade, ENB, OpenIV / OpenRPF, the `mods` and `scripts` folders, RAGE Plugin Hook / LSPDFR, Onigiri, Menyoo, ...
- Never deletes or overwrites anything: mods are only **moved** to a backup folder and back
- No install, no admin rights needed for Steam games (asks for them only when the game folder needs it)

> [!WARNING]
> Never play GTA Online with mods installed. Your account can be banned.
> This tool helps you remove mods quickly, but it **cannot undo mods that edited the original game files**
> (for example `update.rpf` itself instead of the `mods` folder). If you ever did that, verify the game files
> in Steam / Epic / Rockstar Launcher before going online. You use this tool at your own risk.

## Download

1. Click **Code → Download ZIP** and unpack it anywhere (for example your Desktop).
2. If Windows marks the files as downloaded: right-click each file → **Properties** → tick **Unblock**.

## Use

| File | What it does |
|---|---|
| `Mods OFF (for Online).bat` | Moves all mods out of the game folder |
| `Mods ON (Story Mode).bat` | Moves them back |
| `GTA Mod Switch.bat` | Menu: OFF, ON, preview, details |

Close the game and its launcher first.

**Going online:** run *Mods OFF*, remove `-nobattleye` from the launch options if you added it, start GTA Online.
**Back to Story Mode:** run *Mods ON*, start Story Mode with BattlEye off.

The mods are kept in a folder next to the game folder, for example:

```
steamapps\common\Grand Theft Auto V Enhanced            <- the game
steamapps\common\_Grand Theft Auto V Enhanced MODS OFF  <- your mods while they are OFF
```

It is on the same drive as the game, so even huge mods move in a second.

## A mod is not moved?

After *Mods OFF*, the script lists files it left in the game folder because it does not know them.
If one of them belongs to a mod, add its name to **`mods.txt`** (wildcards like `MyMod*` are allowed).
A line starting with `!` is never moved.

## More than one copy of GTA V

If you have more than one copy (for example Legacy and Enhanced), the script asks which one to use and remembers the answer
in `game-path.txt`. Delete that file to choose again.

## Command line

```powershell
.\GTA-Mod-Switch.ps1 -Mode Off -DryRun          # preview, moves nothing
.\GTA-Mod-Switch.ps1 -Mode Status               # what is where
.\GTA-Mod-Switch.ps1 -Mode On -GamePath "D:\Games\GTA V"
```

`-NoPause` skips the "Press Enter" at the end.

## License

MIT. Not affiliated with or endorsed by Rockstar Games or Take-Two Interactive.
