# Reads the game's .pack texture files: Read-PackIndex lists the sprites in one pack, Get-Sprite cuts one out as a full-size bitmap.
# Dot-source it: . .\tools\read-pack.ps1
function Read-PackIndex([string]$path) {
    $fs = [IO.File]::OpenRead($path); $br = New-Object IO.BinaryReader($fs)
    function Read-Str { $n = $br.ReadInt32(); [Text.Encoding]::ASCII.GetString($br.ReadBytes($n)) }
    $magic = [Text.Encoding]::ASCII.GetString($br.ReadBytes(4))
    if ($magic -ne 'PZPK') { throw "old pack format $path" }
    $null = $br.ReadInt32(); $pages = $br.ReadInt32()
    $list = New-Object 'Collections.Generic.List[object]'
    for ($p = 0; $p -lt $pages; $p++) {
        $page = Read-Str; $count = $br.ReadInt32(); $null = $br.ReadInt32()
        $entries = @(for ($e = 0; $e -lt $count; $e++) { $name = Read-Str; $v = New-Object int[] 8; for ($k = 0; $k -lt 8; $k++) { $v[$k] = $br.ReadInt32() }; , @($name, $v) })
        $len = $br.ReadInt32(); $at = $fs.Position; $null = $fs.Seek($len, 'Current')
        foreach ($en in $entries) { $list.Add([pscustomobject]@{ Name = $en[0]; V = $en[1]; At = $at; Len = $len; Page = $page; Pack = $path }) }
    }
    $br.Close(); $list
}
function Get-Sprite($entry, $pages) {
    $key = "$($entry.Pack)|$($entry.At)"
    if (-not $pages.ContainsKey($key)) {
        $fs = [IO.File]::OpenRead($entry.Pack); $null = $fs.Seek($entry.At, 'Begin'); $b = New-Object byte[] $entry.Len; $null = $fs.Read($b, 0, $entry.Len); $fs.Close()
        $pages[$key] = [Drawing.Bitmap]::FromStream((New-Object IO.MemoryStream(, $b)))
    }
    $v = $entry.V
    $full = New-Object Drawing.Bitmap $v[6], $v[7]
    $gr = [Drawing.Graphics]::FromImage($full)
    $gr.DrawImage($pages[$key], (New-Object Drawing.Rectangle $v[4], $v[5], $v[2], $v[3]), (New-Object Drawing.Rectangle $v[0], $v[1], $v[2], $v[3]), 'Pixel')
    $gr.Dispose(); $full
}
