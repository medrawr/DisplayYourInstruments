# Renders the instrument display cabinet from the game's own 3D models, as a sheet of 128x256 tiles, 8 per row.
# The cabinet stands across two tiles. Each picture is the whole cabinet cut at the seam, so the two halves join up in the game.
#   tiles 0-15   the empty cabinet frame: tile = finish * 4 + facing * 2 + half
#                (finish 0 light wood, 1 medium wood, 2 white, 3 black; facing 0 south on a north wall, 1 east on a west wall;
#                 half 0 the left tile as you face the cabinet, 1 the right tile)
#   tiles 16-133 the instruments, transparent layers drawn over a frame (the numbering is in the sheet layout comment below)
param(
    [string]$Game = 'C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid',
    [string]$Out  = (Join-Path (Split-Path -Parent $PSScriptRoot) 'art\display_your_instruments_05.png'),
    [double]$Grain = 1,        # how much of the game wardrobe's wood grain the two wood finishes get (0 none, 1 as strong as the game's)
    [switch]$PaneledBack,      # slats on the back instead of a plain wood panel
    [string]$Preview = '',     # also draw each finish with its two halves put back together, to this path
    [string]$ModGuitars = '',  # a JSON list of { model, texture } of another mod's guitars: draws only their cabinet layers (see make-guitar-displays.ps1)
    [string]$ModOut = '',      # where those layers go: one row per guitar, 12 tiles each (left slots south 0-4, east 5-9, favorite south 10, east 11)
    [string]$TextureDir = (Join-Path (Split-Path -Parent $PSScriptRoot) 'DisplayYourInstruments\42\media\textures')   # the inventory and loot window icons go here
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$src = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'render-wall.ps1'))
$code = [regex]::Match($src, "(?s)-TypeDefinition @'\r?\n(.*?)\r?\n'@").Groups[1].Value
# a cut along the wall (ClipLo..ClipHi, in the cabinet's own units) and a move of the middle of the picture onto one tile
$turnLine = 'if (East) p = new double[][] { Turn(p[0]), Turn(p[1]), Turn(p[2]) };'
if (-not $code.Contains($turnLine)) { throw 'render-wall.ps1 changed: the turn line is gone' }
$code = $code.Replace($turnLine, $turnLine + ' if (ShiftX != 0 || ShiftY != 0) p = new double[][] { new double[] { p[0][0] - ShiftX, p[0][1] - ShiftY, p[0][2] }, new double[] { p[1][0] - ShiftX, p[1][1] - ShiftY, p[1][2] }, new double[] { p[2][0] - ShiftX, p[2][1] - ShiftY, p[2][2] } };')
$cutLine = 'if (w0 < 0 || w1 < 0 || w2 < 0) continue;'
if (-not $code.Contains($cutLine)) { throw 'render-wall.ps1 changed: the pixel test is gone' }
$code = $code.Replace($cutLine, $cutLine + ' double ux = w0*unturned[0][0] + w1*unturned[1][0] + w2*unturned[2][0]; if (ux < ClipLo || ux >= ClipHi) continue;')
$writeLine = 'hit[i] = true; depth[i] = near;'
if (-not $code.Contains($writeLine)) { throw 'render-wall.ps1 changed: the pixel write is gone' }
$code = $code.Replace($writeLine, $writeLine + ' inst[i] = Marking;')
$flatLine = '} else { r = flat[0]; g = flat[1]; bl = flat[2]; }'
if (-not $code.Contains($flatLine)) { throw 'render-wall.ps1 changed: the flat color line is gone' }
$code = $code.Replace($flatLine, '} else { r = flat[0]; g = flat[1]; bl = flat[2]; if (Grain > 0) { double gm = GrainAt(w0*unturned[0][0] + w1*unturned[1][0] + w2*unturned[2][0], w0*unturned[0][1] + w1*unturned[1][1] + w2*unturned[2][1], w0*unturned[0][2] + w1*unturned[1][2] + w2*unturned[2][2], unturned); r *= gm; g *= gm; bl *= gm; } }')
$code = $code.Replace('    bool[] hit = new bool[W * SS * H * SS];', '    bool[] hit = new bool[W * SS * H * SS];' + [Environment]::NewLine + '    bool[] inst = new bool[W * SS * H * SS]; bool[] savedHit; float[] savedDepth; public bool Marking;')
$extra = @'
    public double ClipLo = -99, ClipHi = 99, ShiftX = 0, ShiftY = 0;
    // wood grain on flat-colored boxes: streaks along the longer side of each face, a different pattern on each board
    public double Grain = 0; public bool HGrain = false;
    static double Hash(int i) { unchecked { uint h = (uint)i * 2654435761u; h ^= h >> 15; h *= 2246822519u; h ^= h >> 13; return (h & 0xFFFF) / 65535.0; } }
    static double Noise(double t) { int i = (int)Math.Floor(t); double f = t - i; f = f * f * (3 - 2 * f); return Hash(i) * (1 - f) + Hash(i + 1) * f; }
    // the grain itself: ratios of a patch of the game's own wood to its average, laid over each face
    float[] gmap; int gw, gh;
    public void SetGrainMap(float[] m, int w, int h) { gmap = m; gw = w; gh = h; }
    static int Fold(int i, int n) { i %= 2 * n; if (i < 0) i += 2 * n; return i < n ? i : 2 * n - 1 - i; }
    double GrainAt(double x, double y, double z, double[][] tri) {
        if (gmap != null) {
            double[] lo2 = { 9, 9, 9 }, hi2 = { -9, -9, -9 };
            foreach (double[] v in tri) for (int k = 0; k < 3; k++) { lo2[k] = Math.Min(lo2[k], v[k]); hi2[k] = Math.Max(hi2[k], v[k]); }
            double[] e2 = { hi2[0] - lo2[0], hi2[1] - lo2[1], hi2[2] - lo2[2] }; double[] p2 = { x, y, z };
            int fl = 0; for (int k = 1; k < 3; k++) if (e2[k] < e2[fl]) fl = k;
            int al = -1, cr = -1; for (int k = 0; k < 3; k++) { if (k == fl) continue; if (al < 0) al = k; else cr = k; }
            if (fl == 2) { al = 0; cr = 1; } else if (HGrain) { al = (fl == 0) ? 1 : 0; cr = 2; } else { al = 2; cr = (fl == 0) ? 1 : 0; }     // a top runs along the cabinet, anything standing runs up and down
            int off = (int)Math.Floor(Hash((int)Math.Round(p2[fl] * 100) + fl * 977) * 4000);
            int iu = Fold((int)Math.Floor(p2[cr] * 64) + off, gw), iv = Fold((int)Math.Floor(p2[al] * 78) + off / 3, gh);
            double amp = Grain * (fl == 2 ? 0.4 : 1.0);
            return 1 + amp * (gmap[iv * gw + iu] - 1);
        }
        double[] lo = { 9, 9, 9 }, hi = { -9, -9, -9 };
        foreach (double[] v in tri) for (int k = 0; k < 3; k++) { lo[k] = Math.Min(lo[k], v[k]); hi[k] = Math.Max(hi[k], v[k]); }
        double[] e = { hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2] }; double[] p = { x, y, z };
        int flat = 0; for (int k = 1; k < 3; k++) if (e[k] < e[flat]) flat = k;
        int a = -1, c = -1; for (int k = 0; k < 3; k++) { if (k == flat) continue; if (a < 0) a = k; else c = k; }
        if (e[c] > e[a] * 1.02) { int s = a; a = c; c = s; }     // a: along the grain
        double seed = p[flat] * 9.7 + (int)Math.Round(lo[c] * 50) * 0.13;
        double cc = p[c] * 38 + seed, aa = p[a];
        double g = 0.55 * Noise(cc + 2.5 * Noise(aa * 2.3 + seed)) + 0.30 * Noise(cc * 2.6 + aa * 1.7) + 0.15 * Noise(p[c] * 8 + seed);
        double m = 1 + Grain * (g - 0.5) * 2;
        if (Noise(cc * 1.9 + 11) > 0.86) m *= 1 - Grain * 0.7;
        return m;
    }
    public void Solid(double x0, double y0, double z0, double x1, double y1, double z1, double r, double g, double b) { Box(P(x0, y0, z0), P(x1, y1, z1), new double[] { r, g, b }); }
    public void Rod(double x0, double y0, double z0, double x1, double y1, double z1, double rad, double r, double g, double b) { Tube(P(x0, y0, z0), P(x1, y1, z1), rad, new double[] { r, g, b }); }
    public void Clear() { Array.Clear(hit, 0, hit.Length); Array.Clear(inst, 0, inst.Length); }
    // keep what is drawn now (the cabinet) as a hidden depth map, and go back to it before each instrument
    public void Save() { savedHit = (bool[])hit.Clone(); savedDepth = (float[])depth.Clone(); }
    public void Restore() { Array.Copy(savedHit, hit, hit.Length); Array.Copy(savedDepth, depth, depth.Length); Array.Clear(inst, 0, inst.Length); }
    // like CopyTo, but only what was drawn while Marking was on
    public void CopyLayer(Bitmap sheet, int offsetX, int offsetY) {
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
            double r = 0, g = 0, b = 0; int n = 0;
            for (int j = 0; j < SS; j++) for (int i = 0; i < SS; i++) {
                int q = (y*SS + j) * W * SS + x*SS + i;
                if (!hit[q] || !inst[q]) continue;
                r += rgb[q*3]; g += rgb[q*3+1]; b += rgb[q*3+2]; n++;
            }
            if (n * 2 >= SS*SS) sheet.SetPixel(offsetX + x, offsetY + y, Color.FromArgb(255, (int)(r/n), (int)(g/n), (int)(b/n)));
        }
    }
    // kind 0 guitar or banjo facing out, 1 keytar or violin or sax upright, 2 trumpet lying, 3 flute lying, 4 and 5 side-on (a guitar, a keytar), leaning by Lean.
    // x is the middle, y the back and z the bottom.
    public double Lean = 0; public bool Mirror = false;
    public void Place(string model, string texture, int kind, double scale, double x, double y, double z) {
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>();
        List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        List<double[]> at = new List<double[]>();
        foreach (double[] v in verts) {
            if (kind == 0) at.Add(P(v[0] * scale, v[2] * scale, -v[1] * scale));
            else if (kind == 1) at.Add(P(-v[0] * scale, -v[2] * scale, -v[1] * scale));
            else if (kind == 4) at.Add(P(v[2] * scale, -v[0] * scale, -v[1] * scale));
            else if (kind == 5) at.Add(P(-v[2] * scale, v[0] * scale, -v[1] * scale));
            else if (kind == 6) at.Add(P(v[2] * scale, -v[0] * scale, -v[1] * scale));   // like 1, turned a quarter to face left
            else if (kind == 2) at.Add(P(v[1] * scale, v[0] * scale, -v[2] * scale));
            else at.Add(P(v[1] * scale, v[2] * scale, v[0] * scale));
        }
        if (Mirror) foreach (double[] v in at) v[0] = -v[0];
        if ((kind == 4 || kind == 5) && Lean != 0) {
            double z0 = 9; foreach (double[] v in at) z0 = Math.Min(z0, v[2]);
            double sn = Math.Sin(Lean), cs = Math.Cos(Lean);
            foreach (double[] v in at) { double dz = v[2] - z0, dx = v[0]; v[0] = dx * cs + dz * sn; v[2] = z0 - dx * sn + dz * cs; }
        }
        double[] lo = { 9, 9, 9 }, hi = { -9, -9, -9 };
        foreach (double[] v in at) for (int k = 0; k < 3; k++) { lo[k] = Math.Min(lo[k], v[k]); hi[k] = Math.Max(hi[k], v[k]); }
        foreach (double[] v in at) { v[0] += x - (lo[0] + hi[0]) / 2; v[1] += y - lo[1]; v[2] += z - lo[2]; }
        Mesh(at, uvs, faces, texture);
    }
    // a mesh already in place: three numbers per corner, two texture numbers per corner
    public void Corners(double[] xyz, double[] uv, int[] faces3, string texture) {
        List<double[]> at = new List<double[]>(), uvs = new List<double[]>(); List<int[]> faces = new List<int[]>();
        for (int i = 0; i < xyz.Length / 3; i++) { at.Add(P(xyz[i*3], xyz[i*3+1], xyz[i*3+2])); uvs.Add(new double[] { uv[i*2], uv[i*2+1] }); }
        for (int i = 0; i < faces3.Length; i += 3) faces.Add(new int[] { faces3[i], faces3[i+1], faces3[i+2] });
        Mesh(at, uvs, faces, texture);
    }
    public double Height(string model, double scale) {
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>(); List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        double lo = 9, hi = -9; foreach (double[] v in verts) { lo = Math.Min(lo, v[1]); hi = Math.Max(hi, v[1]); }
        return (hi - lo) * scale;
    }
    // where the saxophone's bell rim is once it stands at (x, y, z): the middle of the rim (x, y), its height, and half its width
    public double[] Bell(string model, double scale, double x, double y, double z) {
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>(); List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        List<double[]> at = new List<double[]>();
        foreach (double[] v in verts) at.Add(P(-v[0] * scale, -v[2] * scale, -v[1] * scale));
        double[] lo = { 9, 9, 9 }, hi = { -9, -9, -9 };
        foreach (double[] v in at) for (int k = 0; k < 3; k++) { lo[k] = Math.Min(lo[k], v[k]); hi[k] = Math.Max(hi[k], v[k]); }
        foreach (double[] v in at) { v[0] += x - (lo[0] + hi[0]) / 2; v[1] += y - lo[1]; v[2] += z - lo[2]; }
        double rim = -9; foreach (double[] v in at) if (v[0] > x + 0.06 && v[2] < z + (hi[2] - lo[2]) * 0.62) rim = Math.Max(rim, v[2]);
        double a = 9, b = -9, c = 9, d = -9;
        foreach (double[] v in at) if (v[0] > x + 0.02 && v[2] > rim - 0.05 && v[2] <= rim) { a = Math.Min(a, v[0]); b = Math.Max(b, v[0]); c = Math.Min(c, v[1]); d = Math.Max(d, v[1]); }
        return new double[] { (a + b) / 2, (c + d) / 2, rim, (b - a) / 2 };
    }

'@
$code = $code.Replace("    // Reads an instrument's mesh", $extra + "    // Reads an instrument's mesh")
Add-Type -TypeDefinition $code -ReferencedAssemblies System.Drawing

$media = Join-Path $Game 'media'
$one = Join-Path $media 'models_X\weapons\1handed'
$two = Join-Path $media 'models_X\weapons\2handed'
$r = New-Object WallRenderer

function Box3($a, $b, $c) { $r.Solid($a[0], $a[1], $a[2], $b[0], $b[1], $b[2], $c[0], $c[1], $c[2]) }
function Rod3($a, $b, $rad, $c) { $r.Rod($a[0], $a[1], $a[2], $b[0], $b[1], $b[2], $rad, $c[0], $c[1], $c[2]) }
function Curve4($p0, $p1, $p2, $p3, $rad, $c) {
    $last = $p0
    for ($i = 1; $i -le 10; $i++) {
        $t = $i / 10.0; $u = 1 - $t
        $next = 0..2 | ForEach-Object { $u * $u * $u * $p0[$_] + 3 * $u * $u * $t * $p1[$_] + 3 * $u * $t * $t * $p2[$_] + $t * $t * $t * $p3[$_] }
        Rod3 $last $next $rad $c
        $last = $next
    }
}

# The wood of each finish, matched to the game's own wardrobes and dressers: light pine, medium red-brown, white and black.
# mah the body, mahDk the drawer fronts' frames, mahLt the trim and shelves, inner the back panel, honey the display bases.
$finishes = @(
    @{ Name = 'Light wood';  mah = 176,136,92; mahDk = 120,92,58; mahLt = 208,168,118; inner = 214,184,136; innerDk = 188,156,108; knob = 120,84,48;  honey = 132,86,46 },
    @{ Name = 'Medium wood'; grain = 1.0; mah = 112,64,32;  mahDk = 80,46,20;  mahLt = 142,82,46;   inner = 150,104,56;  innerDk = 124,84,44;   knob = 176,140,70; honey = 186,122,62 },
    @{ Name = 'White';       grain = 0;   mah = 214,211,196; mahDk = 158,155,140; mahLt = 238,236,224; inner = 226,222,206; innerDk = 198,194,178; knob = 176,140,70; honey = 186,122,62 },
    @{ Name = 'Black';       mah = 52,52,52;   mahDk = 30,30,30;  mahLt = 96,94,88;    inner = 84,82,78;    innerDk = 64,62,58;    knob = 176,140,70; honey = 186,122,62 }
)
$pad = 176, 40, 52
if ($Grain -gt 0) {
    # a patch of the side of the game's medium wood wardrobe (furniture_storage_01_36), as ratios to its own average brightness
    . (Join-Path $PSScriptRoot 'read-pack.ps1')
    $entry = $null
    foreach ($pk in Get-ChildItem (Join-Path $media 'texturepacks') -Filter *.pack) {
        try { $entry = Read-PackIndex $pk.FullName | Where-Object Name -eq 'furniture_storage_01_36' | Select-Object -First 1 } catch { }
        if ($entry) { break }
    }
    if (-not $entry) { throw 'the wardrobe sprite furniture_storage_01_36 is not in the game files' }
    $wardrobe = Get-Sprite $entry @{}
    $gx0 = 26; $gy0 = 112; $gw = 34; $gh = 90
    $lum = New-Object 'double[]' ($gw * $gh); $sum = 0
    for ($yy = 0; $yy -lt $gh; $yy++) { for ($xx = 0; $xx -lt $gw; $xx++) { $c = $wardrobe.GetPixel($gx0 + $xx, $gy0 + $yy); $l = 0.3 * $c.R + 0.59 * $c.G + 0.11 * $c.B; $lum[$yy * $gw + $xx] = $l; $sum += $l } }
    $mean = $sum / $lum.Length
    $gmap = New-Object 'single[]' $lum.Length
    for ($q = 0; $q -lt $lum.Length; $q++) { $gmap[$q] = [single]($lum[$q] / $mean) }
    $wardrobe.Dispose()
    $r.SetGrainMap($gmap, $gw, $gh)
}
$wall = -0.47; $front = -0.07

# Everything about the cabinet that is furniture: the case, drawers, posts, shelves, and the holders for each instrument.
function Draw-Frame($f, [bool]$east = $false) {
    $r.Grain = $Grain * $f.grain
    $mah = $f.mah; $mahDk = $f.mahDk; $mahLt = $f.mahLt; $inner = $f.inner; $innerDk = $f.innerDk; $knob = $f.knob; $honey = $f.honey
    Box3 @(-0.98, $wall, 0.49) @(0.98, ($wall + 0.02), 2.40) $inner
    if ($PaneledBack) { for ($x = -0.80; $x -lt 0.95; $x += 0.19) { Box3 @($x, ($wall + 0.02), 0.49) @(($x + 0.006), ($wall + 0.022), 2.40) $innerDk } }
    $r.HGrain = $true      # the grain of the drawer area runs along the cabinet
    Box3 @(-1.0, $wall, 0.0) @(1.0, ($front - 0.03), 0.46) $mah
    foreach ($d in @(@(-0.98, -0.04), @(0.0, 0.40), @(0.44, 0.98))) {
        $x0, $x1 = $d
        Box3 @($x0, ($front - 0.03), 0.10) @($x1, ($front - 0.012), 0.43) $mahDk
        Box3 @(($x0 + 0.018), ($front - 0.012), 0.118) @(($x1 - 0.018), $front, 0.412) $mahLt
        $m = ($x0 + $x1) / 2
        Rod3 @($m, $front, 0.265) @($m, ($front + 0.035), 0.265) 0.018 $knob
    }
    Box3 @(-1.0, $wall, 0.46) @(1.0, $front, 0.49) $mahLt
    $r.HGrain = $false
    foreach ($p in @(@(-1.0, -0.96, 2.43), @(-0.04, 0.0, 2.43), @(0.38, 0.42, 2.08), @(0.96, 1.0, 2.43))) {
        $x0, $x1, $top = $p
        Box3 @($x0, $wall, 0.49) @($x1, $front, $top) $mah
        Box3 @($x0, ($front - 0.01), 0.49) @($x1, $front, $top) $mahLt
    }
    Box3 @(0.0, $wall, 1.38) @(0.38, ($front - 0.01), 1.42) $mahLt
    Box3 @(0.0, $wall, 2.08) @(0.96, $front, 2.12) $mahLt
    Box3 @(-0.96, $wall, 1.82) @(-0.04, $front, 1.86) $mahLt
    Box3 @(-1.0, $wall, 2.36) @(1.0, $front, 2.43) $mah
    Box3 @(-1.0, ($front - 0.012), 2.36) @(1.0, $front, 2.43) $mahLt

    $r.Grain = 0     # the pegs, stands and holders stay plain, like the other stands
    # pegs at neck height between the five guitars
    $gshift = if ($east) { 0.16 } else { 0 }      # on the east facing the guitars stand against the right side instead
    for ($i = 0; $i -lt 4; $i++) {
        $x = -0.88 + $gshift + $i * 0.15
        Rod3 @(($x + 0.075), $wall, 1.26) @(($x + 0.075), -0.20, 1.26) 0.014 $mahLt
    }

    # the saxophone's foot, arm and the U that cradles its bell just under the rim, in the same light wood as the other stands
    # on the east facing the post hides the left of the shelf, so the saxophone and its stand stand a little further right
    $sx = if ($east) { 0.265 } else { 0.12 }; $sz = 0.545
    $dir = if ($east) { -1 } else { 1 }     # on the east facing the whole saxophone and stand are turned to face left
    $M = { param($x) $sx + $dir * ($x - $sx) }
    $bell = $r.Bell("$one\Saxophone.x", 1.5, $sx, -0.20, $sz)
    $bx = $bell[0]; $by = $bell[1]; $bz = $bell[2] - 0.05; $bw = $bell[3] + 0.012
    Rod3 @((& $M ($sx + 0.02)), -0.20, 0.49) @((& $M ($sx + 0.02)), -0.20, 0.52) 0.10 $honey
    $rim = $bell[2]; $rz = $rim - 0.075; $rr = $bw - 0.004; $tube = 0.017
    # half a ring: it wraps the back, front and right of the bell and is open towards the left
    for ($k = -4; $k -lt 4; $k++) {
        $a = $k * [Math]::PI / 8; $c2 = ($k + 1) * [Math]::PI / 8
        Rod3 @((& $M ($bx + $rr * [Math]::Cos($a))), ($by + $rr * [Math]::Sin($a)), $rz) @((& $M ($bx + $rr * [Math]::Cos($c2))), ($by + $rr * [Math]::Sin($c2)), $rz) $tube $honey
    }
    Curve4 @((& $M ($sx + 0.05)), -0.20, 0.52) @((& $M ($sx + 0.12)), -0.18, 0.62) @((& $M ($bx + $rr + 0.05)), ($by - 0.02), ($rz - 0.20)) @((& $M ($bx + $rr)), $by, ($rz - 0.006)) 0.022 $honey

    # the violin's S-shaped rest
    # on the east facing the violin sits a little further back and to the right, so it does not hang off the ledge
    $vdy = if ($east) { -0.05 } else { 0 }; $vdx = if ($east) { 0.11 } else { 0 }
    $vx = 0.16 + $vdx; $vz = 1.47; $top = $vz + $r.Height("$one\Violin.x", 1.5) - 0.08
    Rod3 @($vx, (-0.15 + $vdy), 1.42) @($vx, (-0.15 + $vdy), 1.445) 0.09 $honey
    # one gentle C that bows towards the back of the cabinet: up from the foot, back towards the wall, and forward to its upper bout
    if ($east) {
        # the violin faces out on both facings, so on this one the C bows sideways, out along the screen to its left, where it shows
        $yy = -0.22 + $vdy
        Curve4 @(($vx - 0.02), ($yy - 0.01), 1.44) @(($vx - 0.105), ($yy - 0.03), 1.52) @(($vx - 0.105), ($yy - 0.03), ($top - 0.10)) @(($vx - 0.02), ($yy - 0.01), $top) 0.02 $honey
    } else {
    Curve4 @(($vx - 0.04), (-0.21 + $vdy), 1.44) @(($vx - 0.05), -0.41, 1.52) @(($vx - 0.05), -0.41, ($top - 0.10)) @(($vx - 0.02), (-0.22 + $vdy), $top) 0.017 $honey
    }

    # the favorite guitar's neck hook
    $fx = 0.66; $hold = 1.62
    Box3 @(($fx - 0.12), ($wall + 0.02), ($hold - 0.06)) @(($fx + 0.12), ($wall + 0.035), ($hold + 0.05)) $mahLt
    Rod3 @($fx, $wall, $hold) @($fx, ($wall + 0.23), $hold) 0.016 $mahLt
    foreach ($s in -1, 1) {
        Rod3 @($fx, ($wall + 0.23), $hold) @(($fx + $s * 0.05), ($wall + 0.24), $hold) 0.013 $mahLt
        Rod3 @(($fx + $s * 0.05), ($wall + 0.24), $hold) @(($fx + $s * 0.05), ($wall + 0.3), $hold) 0.013 $mahLt
        Rod3 @(($fx + $s * 0.05), ($wall + 0.3), ($hold - 0.01)) @(($fx + $s * 0.05), ($wall + 0.3), ($hold + 0.04)) 0.019 $mahDk
    }

    # the trumpet's stepped base and pegs
    $tx = -0.50
    Box3 @(($tx - 0.30), -0.32, 1.86) @(($tx + 0.30), -0.12, 1.90) $mahLt
    Box3 @(($tx - 0.24), -0.29, 1.90) @(($tx + 0.24), -0.15, 1.93) $honey
    foreach ($px in ($tx - 0.13), ($tx + 0.13)) { Rod3 @($px, -0.22, 1.93) @($px, -0.22, 2.0) 0.012 $mahDk }

    # the harmonica's open box
    $hx = 0.66; $hy = -0.24; $h0 = 0.49
    Box3 @(($hx - 0.095), ($hy - 0.05), $h0) @(($hx + 0.095), ($hy + 0.05), ($h0 + 0.045)) $honey
    Box3 @(($hx - 0.095), ($hy - 0.065), ($h0 + 0.045)) @(($hx + 0.095), ($hy - 0.05), ($h0 + 0.125)) $honey
    Box3 @(($hx - 0.08), ($hy - 0.05), ($h0 + 0.05)) @(($hx + 0.08), ($hy - 0.045), ($h0 + 0.115)) $pad
    Box3 @(($hx - 0.08), ($hy - 0.035), ($h0 + 0.045)) @(($hx + 0.08), ($hy + 0.035), ($h0 + 0.065)) $pad

    # the flute's stepped base and pegs
    $fl = 0.48
    Box3 @(($fl - 0.36), -0.26, 2.12) @(($fl + 0.36), -0.10, 2.16) $mahLt
    Box3 @(($fl - 0.30), -0.23, 2.16) @(($fl + 0.30), -0.13, 2.19) $honey
    foreach ($px in ($fl - 0.19), ($fl + 0.19)) { Rod3 @($px, -0.18, 2.19) @($px, -0.18, 2.235) 0.012 $mahDk }
}

# --- the instruments, drawn as layers over the frame ---
$t1 = Join-Path $media 'textures\weapons\1handed'; $t2 = Join-Path $media 'textures\weapons\2handed'
# The nine guitar-like looks, in the order of the stands' tiles 1-8 and then the keytar: model, texture, and the way the model is turned.
$guitarLooks = @(
    @("$two\Guitar_ElectricBlack.x",     "$t2\Guitar_ElectricRed.png"),
    @("$two\Guitar_ElectricBlue.x",      "$t2\Guitar_ElectricBlue.png"),
    @("$two\Guitar_ElectricBlack.x",     "$t2\Guitar_ElectricBlack.png"),
    @("$two\Guitar_Acoustic.x",          "$t2\Guitar_Acoustic.png"),
    @("$two\Guitar_ElectricBassRed.x",   "$t2\Guitar_ElectricBassRed.png"),
    @("$two\Guitar_ElectricBassBlue.x",  "$t2\Guitar_ElectricBassBlue.png"),
    @("$two\Guitar_ElectricBassBlack.x", "$t2\Guitar_ElectricBassBlack.png"),
    @("$one\Banjo.x",                    "$t1\Banjo.png"),
    @("$two\Keytar.x",                   "$t2\Keytar.png")
)
$LayerLooks = $guitarLooks.Count     # 9
$KeytarLook = 8
if ($ModGuitars) {
    $guitarLooks = @(foreach ($m in (Get-Content $ModGuitars -Raw | ConvertFrom-Json)) { ,@($m.model, $m.texture) })
    $LayerLooks = $guitarLooks.Count; $KeytarLook = -1
}
$LeftSlots = 5
$wallFace = -0.47

# One of the five guitars standing side-on in the left half, leaning a little to the left on the pegs.
function Draw-Guitar([int]$slot, [int]$look) {
    $g = $guitarLooks[$look]
    $kind = if ($look -eq $KeytarLook) { 5 } else { 4 }
    if ($script:eastNow) { $kind = 9 - $kind }     # turned the other way on the east facing, so their faces show
    $r.Lean = if ($script:eastNow) { 0.07 } else { -0.07 }
    $gshift = if ($script:eastNow) { 0.16 } else { 0 }
    $r.Place($g[0], $g[1], $kind, 1.5, (-0.88 + $gshift + $slot * 0.15), -0.41, 0.49)
    $r.Lean = 0
}
# The favorite: faces out and hangs by its neck from the hook, whatever its height.
function Draw-Favorite([int]$look) {
    $g = $guitarLooks[$look]
    $kind = if ($look -eq $KeytarLook) { 1 } else { 0 }
    $hold = 1.62
    $z = $hold - $r.Height($g[0], 1.5) + 0.18
    $r.Place($g[0], $g[1], $kind, 1.5, 0.66, ($wallFace + 0.225), $z)
}
# On the east facing the trumpet is turned round, so its bell points the other way.
function Draw-Trumpet { $r.Mirror = $script:eastNow; $r.Place("$one\Trumpet.x", "$t1\Trumpet.png", 2, 1.5, -0.50, -0.24, 2.0); $r.Mirror = $false }
function Draw-Violin  { if ($script:eastNow) { $r.Place("$one\Violin.x", "$t1\Violin.png", 1, 1.5, 0.27, -0.24, 1.47) } else { $r.Place("$one\Violin.x", "$t1\Violin.png", 1, 1.5, 0.16, -0.19, 1.47) } }
function Draw-Sax     { $r.Mirror = $script:eastNow; $r.Place("$one\Saxophone.x", "$t1\Saxophone.png", 1, 1.5, $(if ($script:eastNow) { 0.265 } else { 0.12 }), -0.20, 0.545); $r.Mirror = $false }
function Draw-Flute   { $r.Place("$one\Flute.x", "$t1\Flute.png", 3, 1.5, 0.48, -0.19, 2.225) }
# The harmonica is only in the game as an .fbx model: 0.13 of a tile long, in its box on the bottom shelf.
. (Join-Path $PSScriptRoot 'read-fbx.ps1')
$harmonica = Read-Fbx (Join-Path $media 'models_X\WorldItems\Harmonica.fbx')
function Draw-Harmonica {
    $m = $harmonica
    $xs = for ($q = 0; $q -lt $m.V.Count; $q += 3) { $m.V[$q] }; $ys = for ($q = 1; $q -lt $m.V.Count; $q += 3) { $m.V[$q] }; $zs = for ($q = 2; $q -lt $m.V.Count; $q += 3) { $m.V[$q] }
    $ex = $xs | Measure-Object -Minimum -Maximum; $ey = $ys | Measure-Object -Minimum -Maximum; $ez = $zs | Measure-Object -Minimum -Maximum
    $s = 0.13 / ($ex.Maximum - $ex.Minimum)
    $at = @(0.66, -0.24, 0.555); $base = @((($ex.Minimum + $ex.Maximum) / 2), (($ey.Minimum + $ey.Maximum) / 2), $ez.Minimum)
    $xyz = New-Object 'Collections.Generic.List[double]'; $tex = New-Object 'Collections.Generic.List[double]'; $tri = New-Object 'Collections.Generic.List[int]'; $poly = @()
    for ($i = 0; $i -lt $m.P.Count; $i++) {
        $n = $m.P[$i]; $last = $n -lt 0; if ($last) { $n = -$n - 1 }
        foreach ($a in 0..2) { $xyz.Add($at[$a] + ($m.V[$n * 3 + $a] - $base[$a]) * $s) }
        $tex.Add($m.U[$m.I[$i] * 2]); $tex.Add(1 - $m.U[$m.I[$i] * 2 + 1])
        $poly += $i
        if ($last) { for ($j = 1; $j -lt $poly.Count - 1; $j++) { $tri.Add($poly[0]); $tri.Add($poly[$j]); $tri.Add($poly[$j + 1]) }; $poly = @() }
    }
    $r.Corners($xyz.ToArray(), $tex.ToArray(), $tri.ToArray(), (Join-Path $media 'textures\WorldItems\Harmonica.png'))
}

# Sheet layout, after the 16 frame tiles (see pz-files.ps1 and DisplayYourInstruments.lua):
#   left half guitar layers   16 + facing * 45 + slot * 9 + look        (16-105)   trumpet 106 + facing
#   right half                favorite 108 + facing * 9 + look          (108-125)  violin 126 + facing, saxophone 128 + facing, flute 130 + facing, harmonica 132 + facing
#   glass front (an option, drawn over everything else)   134 + facing * 2 + half   (134-137)
$GlassBase = 134; $LeftGuitarBase = 16; $TrumpetBase = 106; $FavoriteBase = 108; $ViolinBase = 126; $SaxBase = 128; $FluteBase = 130; $HarmonicaBase = 132
$usedTiles = 138

# Draws one half (0 left, 1 right) of the scene for one facing and puts the picture(s) into the sheet.
function Set-Half([bool]$east, [int]$half, [scriptblock]$draw) {
    $script:eastNow = $east
    $r.East = $east
    # (each half reaches a hair past the seam, so no light line shows where the two pictures meet)
    if ($half -eq 0) { $r.ClipLo = -99; $r.ClipHi = 0.015 } else { $r.ClipLo = -0.015; $r.ClipHi = 99 }
    $centre = if ($half -eq 0) { -0.5 } else { 0.5 }
    if ($east) { $r.ShiftX = 0; $r.ShiftY = -$centre } else { $r.ShiftX = $centre; $r.ShiftY = 0 }
    & $draw
}
function New-Tile { New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb) }
function Put-Sheet($tile, [int]$n) {
    $script:sg.DrawImage($tile, (($n % $columns) * 128), ([int][Math]::Floor($n / $columns) * 256))
}

if ($ModGuitars) { $usedTiles = 12 * $guitarLooks.Count; $columns = 12 } else { $columns = 8 }
$rows = [int][Math]::Ceiling($usedTiles / $columns)
$sheet = New-Object Drawing.Bitmap (128 * $columns), (256 * $rows), ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
$sg = [Drawing.Graphics]::FromImage($sheet)
$sg.CompositingMode = 'SourceCopy'
$previewTiles = @{}
for ($fi = 0; $fi -lt $(if ($ModGuitars) { 0 } else { $finishes.Count }); $fi++) {
    $f = $finishes[$fi]
    foreach ($facing in 0, 1) {
        foreach ($half in 0, 1) {
            $r.Clear()
            Set-Half ([bool]$facing) $half { Draw-Frame $f $script:eastNow }
            $tile = New-Tile; $r.CopyTo($tile, 0, 0)
            Put-Sheet $tile ($fi * 4 + $facing * 2 + $half)
            $previewTiles["$fi.$facing.$half"] = $tile
        }
    }
}
# the instruments are the same on every finish, drawn against the cabinet's depth (so posts and shelves hide them where they should)
foreach ($facing in 0, 1) {
    foreach ($half in 0, 1) {
        $r.Clear()
        Set-Half ([bool]$facing) $half { Draw-Frame $finishes[1] $script:eastNow }
        $r.Save()
        $layers = New-Object 'Collections.Generic.List[object]'
        if ($ModGuitars) {
            for ($g = 0; $g -lt $guitarLooks.Count; $g++) {
                if ($half -eq 0) { for ($slot = 0; $slot -lt $LeftSlots; $slot++) { $layers.Add(@(($g * 12 + $facing * 5 + $slot), [scriptblock]::Create("Draw-Guitar $slot $g"))) } }
                else { $layers.Add(@(($g * 12 + 10 + $facing), [scriptblock]::Create("Draw-Favorite $g"))) }
            }
        } elseif ($half -eq 0) {
            for ($slot = 0; $slot -lt $LeftSlots; $slot++) { for ($look = 0; $look -lt $LayerLooks; $look++) {
                $layers.Add(@(($LeftGuitarBase + $facing * 45 + $slot * 9 + $look), [scriptblock]::Create("Draw-Guitar $slot $look"))) } }
            $layers.Add(@(($TrumpetBase + $facing), { Draw-Trumpet }))
        } else {
            for ($look = 0; $look -lt $LayerLooks; $look++) { $layers.Add(@(($FavoriteBase + $facing * 9 + $look), [scriptblock]::Create("Draw-Favorite $look"))) }
            $layers.Add(@(($ViolinBase + $facing), { Draw-Violin }))
            $layers.Add(@(($SaxBase + $facing), { Draw-Sax }))
            $layers.Add(@(($FluteBase + $facing), { Draw-Flute }))
            $layers.Add(@(($HarmonicaBase + $facing), { Draw-Harmonica }))
        }
        foreach ($layer in $layers) {
            $n = $layer[0]
            $r.Restore(); $r.Marking = $true
            & $layer[1]
            $r.Marking = $false
            $tile = New-Tile; $r.CopyLayer($tile, 0, 0)
            Put-Sheet $tile $n
            $tile.Dispose()
        }
    }
}
if ($ModGuitars) {
    $sg.Dispose(); $sheet.Save($ModOut); $sheet.Dispose()
    "Wrote $ModOut ($($guitarLooks.Count) guitar(s))"
    exit
}
# the glass front: one pane across the whole front, over the posts and shelf edges, drawn faintly so everything shows through it
$glassAlpha = 0.30
foreach ($facing in 0, 1) {
    foreach ($half in 0, 1) {
        $r.Clear()
        Set-Half ([bool]$facing) $half { Draw-Frame $finishes[1] $script:eastNow }
        $r.Save(); $r.Restore(); $r.Marking = $true
        Box3 @(-0.96, ($front + 0.004), 0.49) @(0.96, ($front + 0.014), 2.36) @(200, 232, 242)
        $r.Marking = $false
        $solid = New-Tile; $r.CopyLayer($solid, 0, 0)
        $faint = New-Tile
        $fg = [Drawing.Graphics]::FromImage($faint)
        $ia = New-Object Drawing.Imaging.ImageAttributes; $cm = New-Object Drawing.Imaging.ColorMatrix; $cm.Matrix33 = [single]$glassAlpha; $ia.SetColorMatrix($cm)
        $fg.DrawImage($solid, (New-Object Drawing.Rectangle 0, 0, 128, 256), 0, 0, 128, 256, [Drawing.GraphicsUnit]::Pixel, $ia)
        $fg.Dispose(); $solid.Dispose()
        Put-Sheet $faint ($GlassBase + $facing * 2 + $half); $faint.Dispose()
    }
}
$r.East = $false; $r.ClipLo = -99; $r.ClipHi = 99; $r.ShiftX = 0; $r.ShiftY = 0
$sg.Dispose()
New-Item -ItemType Directory -Force (Split-Path -Parent $Out) | Out-Null
$sheet.Save($Out)
$sheet.Dispose()
"Wrote $Out ($usedTiles tiles)"
# Icons (32x32): the whole cabinet facing south, one per finish for the inventory, and the medium one for the loot window.
function Make-Icon($left, $right, [string]$path) {
    $whole = New-Object Drawing.Bitmap 192, 288, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $wg = [Drawing.Graphics]::FromImage($whole); $wg.DrawImage($left, 0, 0); $wg.DrawImage($right, 64, 32); $wg.Dispose()
    $x0 = 999; $x1 = -1; $y0 = 999; $y1 = -1
    for ($y = 0; $y -lt $whole.Height; $y++) { for ($x = 0; $x -lt $whole.Width; $x++) { if ($whole.GetPixel($x, $y).A -gt 40) { $x0 = [Math]::Min($x0, $x); $x1 = [Math]::Max($x1, $x); $y0 = [Math]::Min($y0, $y); $y1 = [Math]::Max($y1, $y) } } }
    $w = $x1 - $x0 + 1; $h = $y1 - $y0 + 1
    $scale = [Math]::Min(30.0 / $w, 30.0 / $h)
    $dw = [int][Math]::Round($w * $scale); $dh = [int][Math]::Round($h * $scale)
    $icon = New-Object Drawing.Bitmap 32, 32, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $ig = [Drawing.Graphics]::FromImage($icon); $ig.InterpolationMode = 'HighQualityBicubic'; $ig.PixelOffsetMode = 'HighQuality'
    $ig.DrawImage($whole, (New-Object Drawing.Rectangle ([int]((32 - $dw) / 2)), ([int]((32 - $dh) / 2)), $dw, $dh), (New-Object Drawing.Rectangle $x0, $y0, $w, $h), [Drawing.GraphicsUnit]::Pixel)
    $icon.Save($path, [Drawing.Imaging.ImageFormat]::Png)
    $ig.Dispose(); $icon.Dispose(); $whole.Dispose()
}
if ($TextureDir) {
    New-Item -ItemType Directory -Force $TextureDir | Out-Null
    $iconNames = 'Light', 'Medium', 'White', 'Black'
    for ($fi = 0; $fi -lt 4; $fi++) { Make-Icon $previewTiles["$fi.0.0"] $previewTiles["$fi.0.1"] (Join-Path $TextureDir "Item_InstrumentCabinet$($iconNames[$fi]).png") }
    Make-Icon $previewTiles['1.0.0'] $previewTiles['1.0.1'] (Join-Path $TextureDir 'Container_InstrumentCabinet.png')
    "Wrote the icons in $TextureDir"
}

if ($Preview) {
    # each finish, south then east, with the two halves where the game puts them: the right tile is one step along the wall,
    # which on screen is 64 across and 32 down (south), or 64 across and 32 up (east).
    $w = 256 + 40; $h = 320
    $pic = New-Object Drawing.Bitmap ($w * 2 * 2), ($h * 2), ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $pg = [Drawing.Graphics]::FromImage($pic)
    $pg.Clear([Drawing.Color]::FromArgb(196, 170, 122)); $pg.CompositingMode = 'SourceOver'
    for ($fi = 0; $fi -lt $finishes.Count; $fi++) {
        foreach ($facing in 0, 1) {
            $ox = (($fi % 2) * 2 + $facing) * $w + 20; $oy = [int][Math]::Floor($fi / 2) * $h + 20
            if ($facing -eq 0) { $pg.DrawImage($previewTiles["$fi.0.0"], $ox, $oy); $pg.DrawImage($previewTiles["$fi.0.1"], $ox + 64, $oy + 32) }
            else               { $pg.DrawImage($previewTiles["$fi.1.1"], $ox + 64, $oy); $pg.DrawImage($previewTiles["$fi.1.0"], $ox, $oy + 32) }
        }
    }
    $pg.Dispose()
    $pic.Save($Preview); $pic.Dispose()
    "Wrote $Preview"
}
