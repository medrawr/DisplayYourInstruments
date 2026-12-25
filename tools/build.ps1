# Turns the two art sheets into the files Project Zomboid loads:
#   art\display_your_instruments_01.png  the guitar stands  -> texturepacks\display_your_instruments.pack + display_your_instruments.tiles
#   art\display_your_instruments_02.png  the guitar racks   -> texturepacks\display_your_instruments_racks.pack + display_your_instruments_racks.tiles
#   art\display_your_instruments_03.png  the wall displays  -> texturepacks\display_your_instruments_walls.pack + display_your_instruments_walls.tiles
#   art\display_your_instruments_04.png  the wall hook with several instruments -> texturepacks\display_your_instruments_hook.pack + display_your_instruments_hook.tiles
# Runs render-guitars.ps1 / render-rack.ps1 / render-wall.ps1 first if a PNG does not exist.
#
#   -Install   also copy the finished mod into <user>\Zomboid\mods
param([switch]$Install)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root    = Split-Path -Parent $PSScriptRoot
$mod     = Join-Path $root 'DisplayYourInstruments'
$media   = Join-Path $mod '42\media'
$tileW   = 128
$tileH   = 256
$columns = 8

. (Join-Path $PSScriptRoot 'pz-files.ps1')   # the stand and wall tile properties, and the file writers

# --- racks: tiles 0-3 are the empty frames (wood south, wood east, metal south, metal east); 4-93 are the instruments
# drawn over a frame as layers (see render-rack.ps1). Only the frames are furniture; the layers just have to exist. ---
function Get-RackProperties([int]$i) {
    if ($i -ge 4) { return [ordered]@{ Material = 'Undefined' } }
    $metal = $i -ge 2
    $p = [ordered]@{
        CanScrap          = ''
        ContainerCapacity = '60'
        ContainerPosition = 'Low'
        IsLow             = ''
        Material          = $(if ($metal) { 'Metal' } else { 'Wood' })
        Material2         = $(if ($metal) { 'Undefined' } else { 'Nails' })
        MaterialType      = $(if ($metal) { 'Metal' } else { 'Wood' })
        container         = $(if ($metal) { 'displayyourinstrumentsrackmetal' } else { 'displayyourinstrumentsrack' })
        IsMoveAble        = ''
        PickUpWeight      = '150'
        CustomName        = $(if ($metal) { 'Guitar Rack (Metal)' } else { 'Guitar Rack (Wood)' })
        CustomItem        = $(if ($metal) { 'Base.GuitarRackMetal' } else { 'Base.GuitarRackWood' })
    }
    if ($i % 2 -eq 0) { $p['Facing'] = 'S'; $p['Eoffset'] = '1' } else { $p['Facing'] = 'E'; $p['Soffset'] = '-1' }
    return $p
}

# --- the hook with several instruments: one tile is the hook's own sprite and the rest are drawn over it as layers, so all
# of them are furniture like the empty hook. Tiles 0-129 go in runs of five spots, south then east; 130-139 are pairs; 140-171 are south pairs then east pairs; 172-173 are blank. ---
function Get-HookProperties([int]$i) {
    $p = Get-WallProperties 0
    $p.Remove('Eoffset')
    if     ($i -ge 172) { $step = 1; $east = $i % 2 -eq 1 }   # blank, under other mods' guitars
    elseif ($i -ge 140) { $step = 2; $east = ($i - 140) % 4 -ge 2 }
    elseif ($i -ge 130) { $step = 1; $east = $i % 2 -eq 1 }
    else                { $step = 5; $east = $i % 10 -ge 5 }
    if ($east) { $p['Facing'] = 'E'; $p['Soffset'] = [string](-$step) } else { $p['Facing'] = 'S'; $p['Eoffset'] = [string]$step }
    return $p
}

$sheets = @(
    @{ Png = 'display_your_instruments_01.png'; Tileset = 'display_your_instruments_01'; Pack = 'display_your_instruments';       Tiles = 'display_your_instruments.tiles';       Rows = 7; Used = 56; Props = ${function:Get-StandProperties}; Render = 'render-guitars.ps1' },
    @{ Png = 'display_your_instruments_02.png'; Tileset = 'display_your_instruments_02'; Pack = 'display_your_instruments_racks'; Tiles = 'display_your_instruments_racks.tiles'; Rows = 12; Used = 94; Props = ${function:Get-RackProperties};  Render = 'render-rack.ps1' },
    @{ Png = 'display_your_instruments_03.png'; Tileset = 'display_your_instruments_03'; Pack = 'display_your_instruments_walls'; Tiles = 'display_your_instruments_walls.tiles'; Rows = 12; Used = 94; Props = ${function:Get-WallProperties};  Render = 'render-wall.ps1' },
    @{ Png = 'display_your_instruments_04.png'; Tileset = 'display_your_instruments_04'; Pack = 'display_your_instruments_hook';  Tiles = 'display_your_instruments_hook.tiles';  Rows = 11; Used = 174; Columns = 16; Props = ${function:Get-HookProperties};  Render = 'render-wall.ps1'; Options = @{ Grouped = $true } },
    @{ Png = 'display_your_instruments_05.png'; Tileset = 'display_your_instruments_05'; Pack = 'display_your_instruments_cabinet'; Tiles = 'display_your_instruments_cabinet.tiles'; Rows = 18; Used = 138; Props = ${function:Get-CabinetProperties}; Render = 'render-cabinet.ps1' }
)

New-Item -ItemType Directory -Force (Join-Path $media 'texturepacks') | Out-Null

foreach ($s in $sheets) {
    $sheet = Join-Path $root "art\$($s.Png)"
    $columns = if ($s.Columns) { $s.Columns } else { 8 }
    if (-not (Test-Path $sheet)) {
        $options = if ($s.Options) { $s.Options } else { @{} }
        & (Join-Path $PSScriptRoot $s.Render) -Out $sheet @options
    }

    $image = [Drawing.Image]::FromFile($sheet)
    $size = $image.Size
    $image.Dispose()
    if ($size.Width -ne $tileW * $columns -or $size.Height -ne $tileH * $s.Rows) {
        throw "$sheet must be $($tileW * $columns)x$($tileH * $s.Rows) pixels, but it is $($size.Width)x$($size.Height)."
    }

    # --- texture pack: one page holding the whole sheet ---
    $png = [IO.File]::ReadAllBytes($sheet)
    $w = New-Object IO.BinaryWriter ([IO.File]::Create((Join-Path $media "texturepacks\$($s.Pack).pack")))
    try {
        $w.Write([Text.Encoding]::ASCII.GetBytes('PZPK'))
        $w.Write([int]1)            # version
        $w.Write([int]1)            # pages
        Write-PackString $w $s.Pack
        $w.Write([int]$s.Used)
        $w.Write([int]1)            # has alpha
        for ($i = 0; $i -lt $s.Used; $i++) {
            Write-PackString $w "$($s.Tileset)_$i"
            foreach ($n in @((($i % $columns) * $tileW), ([int][Math]::Floor($i / $columns) * $tileH), $tileW, $tileH, 0, 0, $tileW, $tileH)) { $w.Write([int]$n) }
        }
        $w.Write([int]$png.Length)
        $w.Write($png)
    } finally { $w.Dispose() }

    # --- tile definitions ---
    $w = New-Object IO.BinaryWriter ([IO.File]::Create((Join-Path $media $s.Tiles)))
    try {
        $w.Write([Text.Encoding]::ASCII.GetBytes('tdef'))
        $w.Write([int]1)            # version
        $w.Write([int]1)            # tilesets
        Write-TileString $w $s.Tileset
        Write-TileString $w "$($s.Tileset).png"
        foreach ($n in @($columns, $s.Rows, 1, ($columns * $s.Rows))) { $w.Write([int]$n) }   # width, height, tileset id, tile count
        for ($i = 0; $i -lt $columns * $s.Rows; $i++) {
            if ($i -ge $s.Used) { $w.Write([int]0); continue }
            $tile = & $s.Props $i
            $w.Write([int]$tile.Count)
            foreach ($key in $tile.Keys) {
                Write-TileString $w $key
                Write-TileString $w $tile[$key]
            }
        }
    } finally { $w.Dispose() }
}
"Built tile files in $media"

if ($Install) {
    $target = Join-Path $env:USERPROFILE 'Zomboid\mods\DisplayYourInstruments'
    New-Item -ItemType Directory -Force $target | Out-Null
    Copy-Item (Join-Path $mod '*') $target -Recurse -Force
    "Installed to $target"
}
