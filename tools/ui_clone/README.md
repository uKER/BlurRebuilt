# ui_clone

Offline copy of the routine that gives the Single Race screens their own layout records (T276).

The game does this itself at start-up (`code/amax/library/Ui/UiXtClones.cpp`): it reads the player's
`gamedata\Xt\UI.bin`, copies five retail screen records under new names and opens the copies as a second
pack in the UI's Xt database. Nothing derived from retail data is shipped. This script builds the same
pack on disk so it can be inspected and checked.

```
python tools/ui_clone/ui_clone.py <retail ui.bin> _work/t276/UI_SingleRace_layouts.bin
python tools/ui_clone/ui_clone.py <retail ui.bin> _work/t276/ui_clone.bin --compare <pack dumped by the game>
```

To get the game's pack, set the debug value `UI.SingleRace.DumpLayoutPack` to true; the game writes
`UI_SingleRace_layouts.bin` to its working directory when the UI starts. `--compare` reports whether the
two are byte-identical (they should be: the C++ and this script share the clone table, ids and layout).

| Retail screen record | Copy |
|---|---|
| `Multiplayer\MpSplitscreenLobby.lua` | `SinglePlayer\SingleRace\SrLobby.lua` |
| `Multiplayer\Shared\MpCustomRace.lua` | `SinglePlayer\SingleRace\SrRaceSettings.lua` |
| `Multiplayer\Shared\MpCustomRaceAdvanced.lua` | `SinglePlayer\SingleRace\SrRaceSettingsAdvanced.lua` |
| `Multiplayer\Shared\MpCustomRacePowerups.lua` | `SinglePlayer\SingleRace\SrRaceSettingsPowerups.lua` |
| `Shared\Garage.lua` | `SinglePlayer\SingleRace\SrGarage.lua` |

`xtflask.py` reads and writes Xt flask packs (FLSK v1/v2) following `XtFlask.h` and
`XtFlaskImport.cpp`; reading retail `ui.bin` and writing it back reproduces the file byte for byte.
