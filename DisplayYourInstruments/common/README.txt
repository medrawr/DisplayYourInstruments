Display Your Instruments: notes for other modders

The instrument stand has a capacity of 30 and displays the instrument that was added last.

To make the stand hold and show an instrument from your mod, call this from a shared Lua file (add "require DisplayYourInstruments" to your mod.info, or just call it after the game has started):

    DisplayYourInstruments.registerInstrument("MyMod.GuitarCustom", { S = "mysheet_01_3", E = "mysheet_01_12" })

S and E are the sprites that show the stand holding it, facing south and facing east. For an item that comes in colors, give a table of those pairs keyed by the item's model index:

    DisplayYourInstruments.registerInstrument("MyMod.GuitarPaint", {
        [0] = { S = "mysheet_01_3", E = "mysheet_01_12" },
        [1] = { S = "mysheet_01_4", E = "mysheet_01_13" },
    })

Your sprites must be drawn like ours (one 128x256 tile, same stand position) and their tiles need the same properties as ours:

container=displayyourinstruments, IsMoveAble, CustomName (the name shown), Facing=S or E, Eoffset (on south tiles) / Soffset (on east tiles) giving the distance to the other facing's tile.

The stand stores any item. An instrument that is not registered is stored but not shown: the stand looks empty unless it also holds something it recognizes.

Guitar racks, wall hooks, wall racks, and the instrument cabinet draw the built-in instruments and any guitars registered with registerGuitar below.
An instrument added with registerInstrument and not registerGuitar is stored on them but not drawn.

Guitars registered with registerGuitar work on every display.
