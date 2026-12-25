# Display Your Instruments (Project Zomboid, Build 42)

Display Your Instruments adds furniture that **shows what it holds**. Craft your own instrument stand in wood or metal, guitar rack in wood or metal, wall rack, expanding wall hook, and a large instrument display cabinet for your collection. Put a guitar, bass, banjo, keytar, violin, saxophone, trumpet, flute, or harmonica in a display and its sprite changes to match. All displays double as instrument storage containers.

Made for Project Zomboid Build 42 (42.23 tested).

## Features
- Instrument Stand: **wooden** (carpentry) and **metal** (welding), each facing south or east. They each display any single instrument (last placed is displayed) and have a capacity of 30. They change to fit the instrument being displayed and default as a guitar-like stand when empty.
- Guitar Rack: **wooden** (carpentry) and **metal** (welding), each facing south or east. They display 5 guitar-like instruments each with a capacity of 60 and fill from left to right in the order you add them. A slot with nothing in it stays empty.
- Guitar Wall Rack: A wooden board with four hooks (carpentry). Displays guitar-like instruments except for keytar. Fills from left to right and hangs on a north or west wall with a capacity of 30. The guitars overlap one another.
- Instrument Wall Hook: A **wall hook** that shows up to five instruments and has a capacity of 20. Instruments are shown in the order you add them:
  - 1: Centered on the wall tile.
  - 2: Side by side, evenly spaced.
  - 3: Upright and side by side. If all 3 are guitars, they are staggered high, low, high.
  - 4: A flute (or else a trumpet) lies horizontally above the other three, which stay upright and are not staggered.
  - 5: A second flute or trumpet lies horizontally above the first. One flute and one trumpet are preferred over two of a kind.
  - Anything beyond that is stored but not shown.
- Instrument Cabinet: two tiles wide, in four finishes: light wood, medium wood, white, and black. It stands on the floor facing south or east and has a capacity of 60.
  - On the left, up to five guitars, basses, banjos, or keytars stand side by side in the order you add them. The first guitar, bass, or banjo you add hangs by its neck on the right as the favorite (a keytar never does).
  - The violin, saxophone, trumpet, flute, and harmonica each have a place of their own, and the first of each kind you add is the one shown.
  - Extra guitars and unrecognized items are stored but not shown.
  - Right-click it to add or remove a glass front.
- Every display shows the acoustic guitar, banjo, electric guitar, and bass, with the electric guitar and bass in black, blue, and red. The stands, racks, and wall hook also show the keytar. The stands and wall hook show the violin, saxophone, trumpet, and flute. The cabinet shows all of these plus the harmonica.
- Pick up and move with the furniture mover and rotate between the two facings. Picking one up puts what it holds into your bag.
- Characters can walk through the stands, racks, and wall pieces, but the cabinet is solid.
- Tested and has so far been safe to add or remove midsave but backup your save before doing so. The mod currently leaves behind invisible items when uninstalled. Reinstall to see items again. Empty and remove all instruments and displays before uninstalling to be safe, otherwise you will lose access to these containers and any items that were stored inside unless you reinstall the mod.

## Recipes
| Item | Ingredients | Skill | XP |
|------|-------------|-------|----|
| Instrument Stand (Wood) | 2 wooden rods, 2 uses of glue, a saw (kept) | none | 10 Carpentry |
| Instrument Stand (Metal) | 2 metal bars or rods (iron or steel), 2 uses of torch fuel, 2 uses of welding rods, a welding mask (kept) | none | 10 Welding |
| Guitar Rack (Wood) | 4 wooden rods, 4 uses of glue, a saw and a hand drill (kept) | Carpentry 1 | 20 Carpentry |
| Guitar Rack (Metal) | 4 metal bars or rods (iron or steel), 4 uses of torch fuel, 4 uses of welding rods, a welding mask (kept) | Welding 1 | 20 Welding |
| Instrument Wall Hook | 1 large hook, 1 nail, a hammer (kept) | none | 10 Carpentry |
| Guitar Wall Rack | 1 plank, 4 large hooks, 4 nails, a hammer (kept) | Carpentry 1 | 20 Carpentry |
| Instrument Cabinet (Light Wood, Medium Wood, White, or Black) | 8 planks, 8 nails, a hammer (kept) | Carpentry 5 | 50 Carpentry |

## Install
1. Download the latest `DisplayYourInstruments-x.y.z.zip` from [Releases](../../releases).
2. Unzip it so the folder `DisplayYourInstruments` sits in `C:\Users\<you>\Zomboid\mods\`.
3. Enable **Display Your Instruments** in the game's Mods menu.

Stands, racks, wall displays, and the cabinet are all made from the crafting menu in the **Instrument Displays** category. Place the finished piece from your inventory like any other furniture.

## Support for other mods' instruments
The stand will store anything, but shows only instruments it knows. Another mod can register its own for the stands. Guitar mods can show their guitars on every display, the cabinet included, with the tool described in the modder notes:

```lua
DisplayYourInstruments.registerInstrument("MyMod.GuitarCustom", { S = "mysheet_01_3", E = "mysheet_01_12" })
```

`S` and `E` are the sprites of the stand holding it, facing south and east. For colored variants give a table of these pairs keyed by the item's model index, and add `metal = { S = ..., E = ... }` for the metal stand. Details in [`DisplayYourInstruments/common/README.txt`](DisplayYourInstruments/common/README.txt).

## License and credits
The code and tools are released under the [MIT license](LICENSE).

Sprites and icons are rendered from Project Zomboid's own models and textures, which belong to The Indie Stone. This mod is a fan-made addition and is not affiliated with them.