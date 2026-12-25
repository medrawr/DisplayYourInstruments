# Placing pictures on the sheet of a hook holding several instruments. Dot-sourced by render-wall.ps1 and make-guitar-displays.ps1;
# the caller provides $sg (the sheet's graphics), $columns, $tileW and $tileH.
# Slides a picture along the wall until its middle is $spot pixels from the middle of the wall. Moving along a wall
# also moves up or down the screen by half as much, so the slide is an even number of pixels.
function Put-Along([int]$n, $picture, [bool]$east, [int]$spot, [int]$raise = 0) {
    $lo = 128; $hi = -1
    for ($x = 0; $x -lt 128; $x++) { for ($y = 0; $y -lt 256; $y++) { if ($picture.GetPixel($x, $y).A -gt 0) { if ($x -lt $lo) { $lo = $x }; $hi = $x; break } } }
    $target = $(if ($east) { 32 } else { 96 }) + $spot
    $dx = 2 * [int][Math]::Round(($target - ($lo + $hi + 1) / 2) / 2)
    # A wide instrument at an outer spot stops at the edge of the tile.
    while ($hi + $dx -gt 127) { $dx -= 2 }
    while ($lo + $dx -lt 0) { $dx += 2 }
    $dy = if ($east) { -$dx / 2 } else { $dx / 2 }
    $cell = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $cg = [Drawing.Graphics]::FromImage($cell)
    $cg.DrawImage($picture, (New-Object Drawing.Rectangle $dx, ($dy - $raise), 128, 256), (New-Object Drawing.Rectangle 0, 0, 128, 256), 'Pixel')
    $cg.Dispose()
    $sg.DrawImage($cell, (New-Object Drawing.Rectangle (($n % $columns) * $tileW), ([int][Math]::Floor($n / $columns) * $tileH), 128, 256), (New-Object Drawing.Rectangle 0, 0, 128, 256), 'Pixel')
    $cell.Dispose()
}
# How high a picture reaches, measured along the slope of the wall so that sliding it does not change the answer.
function Get-Top($picture, [bool]$east) {
    $middle = if ($east) { 32 } else { 96 }; $lean = if ($east) { 0.5 } else { -0.5 }
    $top = 999.0
    for ($x = 0; $x -lt 128; $x++) { for ($y = 0; $y -lt 256; $y++) { if ($picture.GetPixel($x, $y).A -gt 0) { $top = [Math]::Min($top, $y + $lean * ($x - $middle)); break } } }
    $top
}
