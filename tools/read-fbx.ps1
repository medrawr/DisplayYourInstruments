# Reads the mesh of one of the game's binary .fbx item models (the harmonica has no .x file). Dot-source it, then:
#   $m = Read-Fbx '<path to .fbx>'   -> V corner points (x y z in a flat list), P polygon corners (a negative number ends a polygon),
#                                       U texture coordinates and I the texture coordinate used by each polygon corner.
function Get-FbxArray([string]$name, [string]$type) {
    $i = $script:fbxText.IndexOf($name + $type); if ($i -lt 0) { return $null }
    $p = $i + $name.Length + 1
    $count = [BitConverter]::ToInt32($script:fbxBytes, $p); $enc = [BitConverter]::ToInt32($script:fbxBytes, $p + 4); $len = [BitConverter]::ToInt32($script:fbxBytes, $p + 8); $p += 12
    $raw = New-Object byte[] $len; [Array]::Copy($script:fbxBytes, $p, $raw, 0, $len)
    if ($enc -eq 1) {
        $ms = New-Object IO.MemoryStream(,$raw); $ms.Position = 2
        $d = New-Object IO.Compression.DeflateStream($ms, [IO.Compression.CompressionMode]::Decompress); $o = New-Object IO.MemoryStream; $d.CopyTo($o); $raw = $o.ToArray()
    }
    for ($k = 0; $k -lt $count; $k++) { if ($type -eq 'd') { [BitConverter]::ToDouble($raw, $k * 8) } else { [BitConverter]::ToInt32($raw, $k * 4) } }
}
function Read-Fbx([string]$path) {
    $script:fbxBytes = [IO.File]::ReadAllBytes($path); $script:fbxText = [Text.Encoding]::GetEncoding(28591).GetString($script:fbxBytes)
    [pscustomobject]@{ V = @(Get-FbxArray 'Vertices' 'd'); P = @(Get-FbxArray 'PolygonVertexIndex' 'i'); U = @(Get-FbxArray 'UV' 'd'); I = @(Get-FbxArray 'UVIndex' 'i') }
}
