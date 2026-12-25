# Shared by build.ps1 and make-guitar-displays.ps1: the tile properties of stands and wall furniture, and writers for
# the strings in the game's .pack and .tiles files. Dot-source it.

# --- stands: tiles 0-8 face south (empty stand, 7 guitars, banjo); 9-17 the same facing east; 18-35 all of those on the metal stand ---
$eastOffset  = 9
$metalOffset = 18

# No solid, solidtrans or BlocksPlacement here: that is what lets characters walk through.
# Every look shares these, so the container behaves the same whatever it holds.
$properties = [ordered]@{
    CanScrap          = ''
    ContainerCapacity = '30'
    ContainerPosition = 'Low'
    IsLow             = ''
    Material          = 'Wood'
    Material2         = 'Nails'
    MaterialType      = 'Wood'
    container         = 'displayyourinstruments'
    # What lets it be picked up and turned with the furniture mover, like any other moveable.
    IsMoveAble        = ''
    PickUpWeight      = '100'
}

# The two facings point at each other, so the mover offers rotation (like the drum set).
# The wooden and the metal stand differ in material, name and the item you carry.
function Get-StandProperties([int]$i) {
    $p = [ordered]@{}
    foreach ($k in $properties.Keys) { $p[$k] = $properties[$k] }
    # From tile 36 up each instrument has four tiles: wood south, wood east, metal south, metal east.
    # (36 keytar, 40 violin, 44 saxophone, 48 trumpet, 52 flute)
    $grouped = $i -ge 36
    $metal = if ($grouped) { ($i - 36) % 4 -ge 2 } else { $i -ge $metalOffset }
    if ($metal) {
        $p['Material'] = 'Metal'; $p['Material2'] = 'Undefined'; $p['MaterialType'] = 'Metal'
        $p['CustomName'] = 'Instrument Stand (Metal)'
        $p['CustomItem'] = 'Base.GuitarStandMetal'
        $p['container'] = 'displayyourinstrumentsmetal'   # its own type so the loot window can show a metal icon
    } else {
        $p['CustomName'] = 'Instrument Stand (Wood)'
        $p['CustomItem'] = 'Base.GuitarStandWood'
    }
    if ($grouped) {
        if ($i % 2 -eq 0) { $p['Facing'] = 'S'; $p['Eoffset'] = '1' } else { $p['Facing'] = 'E'; $p['Soffset'] = '-1' }
        return $p
    }
    $within = $i % $metalOffset
    if ($within -lt $eastOffset) { $p['Facing'] = 'S'; $p['Eoffset'] = [string]$eastOffset }
    else                         { $p['Facing'] = 'E'; $p['Soffset'] = [string](-$eastOffset) }
    return $p
}

# --- wall displays: tiles 0-3 are the empty frames (hook south, hook east, wall rack south, wall rack east); 4-83 are the
# instruments drawn over a frame as layers; 84-93 are the hook holding a saxophone, violin, trumpet, flute or keytar, pictures of their own that are
# furniture like the empty hook (see render-wall.ps1). A south facing one hangs on a north wall, an east facing one on a west wall. ---
# Wall items carry neither BlocksPlacement nor IsHigh, so any furniture can be put on their tile.
function Get-WallProperties([int]$i) {
    if ($i -ge 4 -and $i -lt 84) { return [ordered]@{ Material = 'Undefined' } }
    $rack = $i -eq 2 -or $i -eq 3
    $p = [ordered]@{
        CanScrap          = ''
        ContainerCapacity = $(if ($rack) { '30' } else { '20' })
        Material          = 'Wood'
        Material2         = 'Nails'
        MaterialType      = 'Wood'
        MoveType          = 'WallObject'
        container         = $(if ($rack) { 'displayyourinstrumentswallrack' } else { 'displayyourinstrumentswall' })
        IsMoveAble        = ''
        PickUpWeight      = $(if ($rack) { '100' } else { '50' })
        CustomName        = $(if ($rack) { 'Guitar Wall Rack' } else { 'Instrument Wall Hook' })
        CustomItem        = $(if ($rack) { 'Base.GuitarWallRack' } else { 'Base.GuitarWallHook' })
    }
    if ($i % 2 -eq 0) { $p['Facing'] = 'S'; $p['Eoffset'] = '1' } else { $p['Facing'] = 'E'; $p['Soffset'] = '-1' }
    return $p
}

# --- the cabinet: two tiles wide, in four finishes. Tile = finish * 4 + facing * 2 + half (see render-cabinet.ps1); the tiles from 16
# up are the instruments drawn over it as layers. The game joins the two halves by their GroupName and SpriteGridPos. Facing south the
# anchor (grid position 0,0) is the left half; facing east it is the right half. Only the anchor holds the container, so the cabinet
# shows as one container in the loot window. Unlike the stands, it is solid and blocks the tile, like the game's own wardrobes. ---
$cabinetFinishes = @(
    @{ Name = 'Light Wood';  Item = 'Base.InstrumentCabinetLight' },
    @{ Name = 'Medium Wood'; Item = 'Base.InstrumentCabinetMedium' },
    @{ Name = 'White';       Item = 'Base.InstrumentCabinetWhite' },
    @{ Name = 'Black';       Item = 'Base.InstrumentCabinetBlack' }
)
$cabinetFrameTiles = 16
function Get-CabinetProperties([int]$i) {
    if ($i -ge $cabinetFrameTiles) { return [ordered]@{ Material = 'Undefined' } }
    $finish = $cabinetFinishes[[int][Math]::Floor($i / 4)]
    $east = [Math]::Floor(($i % 4) / 2) -eq 1
    $half = $i % 2
    $anchor = if ($east) { $half -eq 1 } else { $half -eq 0 }
    $p = [ordered]@{
        BlocksPlacement = ''
        CanScrap        = ''
        CustomItem      = $finish.Item
        CustomName      = "Instrument Cabinet ($($finish.Name))"
        GroupName       = "Instrument Cabinet $($finish.Name)"
        # Picking it up gives one flatpack (the anchor tile's), not one per tile, and placing uses that one.
        ForceSingleItem = ''
        IsMoveAble      = ''
        Material        = 'Wood'
        Material2       = 'Nails'
        MaterialType    = 'Wood'
        PickUpWeight    = '250'
        ScrapSize       = 'Large'
        solid           = ''
    }
    if ($anchor) {
        $p['container'] = 'displayyourinstrumentscabinet'
        $p['ContainerCapacity'] = '60'
    }
    $first = [int][Math]::Floor($i / 4) * 4
    if ($east) {
        $p['Facing'] = 'E'
        $p['SpriteGridPos'] = "0,$(1 - $half)"
        $p['Soffset'] = [string]($first - $i)           # the south facing anchor, the first tile of the finish
    } else {
        $p['Facing'] = 'S'
        $p['SpriteGridPos'] = "$half,0"
        $p['Eoffset'] = [string]($first + 3 - $i)       # the east facing anchor, the last tile of the finish
    }
    return $p
}

function Write-PackString($writer, [string]$text) {
    $bytes = [Text.Encoding]::ASCII.GetBytes($text)
    $writer.Write([int]$bytes.Length); $writer.Write($bytes)
}

function Write-TileString($writer, [string]$text) {
    $writer.Write([Text.Encoding]::ASCII.GetBytes($text + "`n"))
}
