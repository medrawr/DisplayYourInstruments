# For guitar mods: draws a guitar on Display Your Instruments' stands, racks, wall hook, wall rack and cabinet from the mod's own
# model and skin, and writes everything the mod needs to show those pictures. Run it again after changing a skin.
#
#   powershell -ExecutionPolicy Bypass -File make-guitar-displays.ps1 -Mod "C:\path\to\YourMod"
#
# YourMod is the folder holding the 42 folder. Put a guitar-displays.json in it:
#   {
#     "name": "yourmod",          used in the names of the files written
#     "tiledefId": 4940,          a number no other mod uses for its tile definitions (100 to 8190)
#     "guitars": [
#       { "number": 1, "item": "YourMod.GuitarCustom",
#         "model": "models_X/weapons/2handed/YourGuitar.x", "texture": "textures/weapons/2handed/YourGuitar.png" }
#     ]
#   }
# model and texture are inside 42/media. Give each guitar its own number, and never change it once players have the mod:
# placed furniture remembers it. Needs the other scripts in this folder and an installed copy of the game.
#
# Each guitar gets 50 tiles:
#   0-3     on the stand: wood south, wood east, metal south, metal east
#   4-13    upright in one spot of a hook holding several: 4 + facing * 5 + spot
#   14-17   hung high on an outer spot, for three guitars together: 14 + facing * 2, then the left spot and the right spot
#   18-19   alone on the hook: south, east
#   20-29   in one slot of a floor rack, a transparent layer: 20 + facing * 5 + slot
#   30-37   in one slot of the wall rack, a transparent layer: 30 + facing * 4 + slot
#   38-47   in one slot of the cabinet, a transparent layer: 38 + facing * 5 + slot
#   48-49   hanging as the cabinet's favorite, a transparent layer: 48 + facing
param(
    [Parameter(Mandatory = $true)][string]$Mod,
    [string]$Game = 'C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'pz-files.ps1')

$media = Join-Path $Mod '42\media'
$config = Get-Content (Join-Path $Mod 'guitar-displays.json') -Raw | ConvertFrom-Json
$name = "$($config.name)".ToLower() -replace '[^a-z0-9]+', '_'
$files = "${name}_displays"
$guitars = @($config.guitars | Sort-Object number)
if (-not $name -or -not $config.tiledefId -or $guitars.Count -eq 0) { throw 'guitar-displays.json needs a name, a tiledefId and at least one guitar.' }
if (@($guitars.number | Where-Object { $_ -ge 1 } | Sort-Object -Unique).Count -ne $guitars.Count) { throw 'Every guitar needs its own number, 1 or higher.' }
foreach ($guitar in $guitars) {
    foreach ($part in $guitar.model, $guitar.texture) {
        if (-not (Test-Path (Join-Path $media $part))) { throw "$($guitar.item): there is no $part in $media" }
    }
}

# The renderers are the ones Display Your Instruments' own pictures are drawn with.
foreach ($script in 'render-guitars.ps1', 'render-rack.ps1', 'render-wall.ps1') {
    $source = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $script))
    $code = [regex]::Match($source, "(?s)-TypeDefinition @'\r?\n(.*?)\r?\n'@").Groups[1].Value
    Add-Type -TypeDefinition $code -ReferencedAssemblies System.Drawing
}

$tileW = 128; $tileH = 256; $columns = 8
$rows = 7; $used = 50
. (Join-Path $PSScriptRoot 'hook-place.ps1')   # Put-Along, Get-Top
$spots = -18, -14, 0, 14, 18     # as in render-wall.ps1

function Get-Picture($renderer) {
    $bmp = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $renderer.CopyTo($bmp, 0, 0)
    $bmp
}
function Put-Tile([int]$n, $picture) {
    $sg.DrawImage($picture, (($n % $columns) * $tileW), ([int][Math]::Floor($n / $columns) * $tileH))
    $picture.Dispose()
}
# the first four tiles are stands, the next sixteen wall hooks, the rest layers
function Get-GuitarProperties([int]$t) {
    if ($t -lt 4) { return Get-StandProperties (36 + $t) }
    if ($t -ge 20) { return [ordered]@{ Material = 'Undefined' } }
    $p = Get-WallProperties 0
    $p.Remove('Eoffset')
    if     ($t -ge 18) { $step = 1; $east = $t -eq 19 }
    elseif ($t -ge 14) { $step = 2; $east = $t -ge 16 }
    else               { $step = 5; $east = $t -ge 9 }
    if ($east) { $p['Facing'] = 'E'; $p['Soffset'] = [string](-$step) } else { $p['Facing'] = 'S'; $p['Eoffset'] = [string]$step }
    return $p
}

# The height three guitars are hung to: the top of the trumpet lying above the others.
$highest = foreach ($f in 0, 1) {
    $r = New-Object WallRenderer
    $r.East = ($f -eq 1)
    $r.Middle = 2.12
    $r.Flat((Join-Path $Game 'media\models_X\weapons\1handed\Trumpet.x'), (Join-Path $Game 'media\textures\weapons\1handed\Trumpet.png'), $false)
    $picture = Get-Picture $r
    Get-Top $picture ($f -eq 1)
    $picture.Dispose()
}

# The cabinet layers are drawn against the cabinet itself, by its own renderer: one row of 12 tiles per guitar.
$work = Join-Path ([IO.Path]::GetTempPath()) ('dyi-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force $work | Out-Null
$list = @(foreach ($guitar in $guitars) { @{ model = (Join-Path $media $guitar.model); texture = (Join-Path $media $guitar.texture) } })
[IO.File]::WriteAllText((Join-Path $work 'guitars.json'), (ConvertTo-Json -InputObject $list), (New-Object Text.UTF8Encoding($false)))
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'render-cabinet.ps1') -Game $Game -ModGuitars (Join-Path $work 'guitars.json') -ModOut (Join-Path $work 'cabinet.png') | Out-Null
if (-not (Test-Path (Join-Path $work 'cabinet.png'))) { throw 'The cabinet pictures could not be drawn.' }
$cabinetBytes = [IO.File]::ReadAllBytes((Join-Path $work 'cabinet.png'))
Remove-Item $work -Recurse -Force
$cabinet = [Drawing.Bitmap]::FromStream((New-Object IO.MemoryStream(, $cabinetBytes)))
$row = 0
$drawn = @(foreach ($guitar in $guitars) {
    $model = Join-Path $media $guitar.model
    $texture = Join-Path $media $guitar.texture
    $sheet = New-Object Drawing.Bitmap ($tileW * $columns), ($tileH * $rows), ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $sg = [Drawing.Graphics]::FromImage($sheet)

    $n = 0
    foreach ($metal in $false, $true) {
        foreach ($east in $false, $true) {
            $r = New-Object StandRenderer
            $r.East = $east; $r.Metal = $metal
            $r.Stand(); $r.Guitar($model, $texture, 1.5)
            Put-Tile $n (Get-Picture $r); $n++
        }
    }
    foreach ($f in 0, 1) {
        $r = New-Object WallRenderer
        $r.East = ($f -eq 1)
        $r.Hook(); $r.Guitar($model, $texture, 1.6, 0.0)
        $alone = Get-Picture $r
        for ($spot = 0; $spot -lt 5; $spot++) { Put-Along (4 + $f * 5 + $spot) $alone ($f -eq 1) $spots[$spot] }
        $raise = [int][Math]::Round((Get-Top $alone ($f -eq 1)) - $highest[$f])
        Put-Along (14 + $f * 2) $alone ($f -eq 1) $spots[0] $raise
        Put-Along (15 + $f * 2) $alone ($f -eq 1) $spots[4] $raise
        Put-Tile (18 + $f) $alone

        for ($slot = 0; $slot -lt 5; $slot++) {
            $r = New-Object RackRenderer
            $r.East = ($f -eq 1)
            $r.Guitar($model, $texture, 1.5, (($slot - 2) * 0.17), 0.17)
            Put-Tile (20 + $f * 5 + $slot) (Get-Picture $r)
        }
        for ($slot = 0; $slot -lt 4; $slot++) {
            $r = New-Object WallRenderer
            $r.East = ($f -eq 1)
            $r.Guitar($model, $texture, 1.6, (($slot - 1.5) * 0.25))
            Put-Tile (30 + $f * 4 + $slot) (Get-Picture $r)
        }
    }

    for ($i = 0; $i -lt 12; $i++) {
        $sg.DrawImage($cabinet, (New-Object Drawing.Rectangle ((38 + $i) % $columns * $tileW), ([int][Math]::Floor((38 + $i) / $columns) * $tileH), $tileW, $tileH), (New-Object Drawing.Rectangle ($i * $tileW), ($row * $tileH), $tileW, $tileH), [Drawing.GraphicsUnit]::Pixel)
    }
    $row++

    $sg.Dispose()
    $png = New-Object IO.MemoryStream
    $sheet.Save($png, [Drawing.Imaging.ImageFormat]::Png); $sheet.Dispose()
    @{ Item = $guitar.item; Number = [int]$guitar.number; Png = $png.ToArray()
       Tileset = ("$($guitar.item)".ToLower() -replace '[^a-z0-9]+', '_') + '_display' }
})

New-Item -ItemType Directory -Force (Join-Path $media 'texturepacks'), (Join-Path $media 'lua\shared') | Out-Null

# --- texture pack: one page per guitar ---
$w = New-Object IO.BinaryWriter ([IO.File]::Create((Join-Path $media "texturepacks\$files.pack")))
try {
    $w.Write([Text.Encoding]::ASCII.GetBytes('PZPK'))
    $w.Write([int]1)                  # version
    $w.Write([int]$drawn.Count)       # pages
    foreach ($d in $drawn) {
        Write-PackString $w $d.Tileset
        $w.Write([int]$used)
        $w.Write([int]1)              # has alpha
        for ($i = 0; $i -lt $used; $i++) {
            Write-PackString $w "$($d.Tileset)_$i"
            foreach ($n in @((($i % $columns) * $tileW), ([int][Math]::Floor($i / $columns) * $tileH), $tileW, $tileH, 0, 0, $tileW, $tileH)) { $w.Write([int]$n) }
        }
        $w.Write([int]$d.Png.Length)
        $w.Write([byte[]]$d.Png)
    }
} finally { $w.Dispose() }

# --- tile definitions: one tileset per guitar ---
$w = New-Object IO.BinaryWriter ([IO.File]::Create((Join-Path $media "$files.tiles")))
try {
    $w.Write([Text.Encoding]::ASCII.GetBytes('tdef'))
    $w.Write([int]1)                  # version
    $w.Write([int]$drawn.Count)       # tilesets
    foreach ($d in $drawn) {
        Write-TileString $w $d.Tileset
        Write-TileString $w "$($d.Tileset).png"
        foreach ($n in @($columns, $rows, $d.Number, ($columns * $rows))) { $w.Write([int]$n) }   # width, height, tileset number, tile count
        for ($i = 0; $i -lt $columns * $rows; $i++) {
            if ($i -ge $used) { $w.Write([int]0); continue }
            $tile = Get-GuitarProperties $i
            $w.Write([int]$tile.Count)
            foreach ($key in $tile.Keys) { Write-TileString $w $key; Write-TileString $w $tile[$key] }
        }
    }
} finally { $w.Dispose() }

# --- the lines that tell Display Your Instruments about the pictures ---
$utf8 = New-Object Text.UTF8Encoding($false)
$lua = @(
    '-- Written by make-guitar-displays.ps1. Shows these guitars on the furniture of Display Your Instruments when that mod'
    '-- is enabled too; without it this file does nothing.'
    'require "DisplayYourInstruments"'
    'if not (DisplayYourInstruments and DisplayYourInstruments.registerGuitar) then return end'
    ''
) + @($drawn | ForEach-Object { "DisplayYourInstruments.registerGuitar(`"$($_.Item)`", `"$($_.Tileset)_`")" })
[IO.File]::WriteAllLines((Join-Path $media "lua\shared\${name}_Displays.lua"), [string[]]$lua, $utf8)

# mod.info has to load the pack and the tile definitions
$info = Join-Path $Mod '42\mod.info'
$text = [IO.File]::ReadAllText($info)
$missing = @(@("pack=$files", "tiledef=$files $($config.tiledefId)") | Where-Object { $text -notmatch "(?m)^$([regex]::Escape($_))\s*$" })
if ($missing.Count) {
    if ($text -match "(?m)^tiledef=$files\s+(?!$($config.tiledefId)\s*$)") { throw "mod.info already loads $files with a different number; fix that line by hand." }
    [IO.File]::WriteAllText($info, $text.TrimEnd() + "`r`n" + ($missing -join "`r`n") + "`r`n", $utf8)
}
"Pictures for $($drawn.Count) guitar(s) written to $media"
