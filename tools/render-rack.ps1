# Renders the guitar rack from the game's own 3D models, as a sheet of 128x256 tiles, 8 per row:
#   tiles 0-3    the empty frame: wood facing south, wood facing east, metal south, metal east
#   tiles 4-83   one instrument in one slot, as a transparent layer to stack on a frame:
#                tile = 4 + facing * 40 + slot * 8 + look   (facing 0 = south, 1 = east; look 0-7 = tiles 1-8 of the stand sheet)
#   tiles 84-93  the keytar, which only the racks show: tile = 84 + facing * 5 + slot
# Also draws the rack icons for the inventory and the loot window.
param(
    [string]$Game = 'C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid',
    [string]$Out  = (Join-Path (Split-Path -Parent $PSScriptRoot) 'art\display_your_instruments_02.png'),
    [string]$Preview = '',      # also draw a picture of sample racks to this path
    [switch]$PreviewOnly         # draw only that picture, not the sheet
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;

public class RackRenderer {
    const int W = 128, H = 256, SS = 4;
    float[] depth = new float[W * SS * H * SS];
    float[] rgb = new float[W * SS * H * SS * 3];
    bool[] hit = new bool[W * SS * H * SS];
    public string Info = "";

    // World: X runs along the stand's width, Y points out of its front, Z is up. One unit is one tile.
    static double[] Project(double[] p) {
        double sx = 64 + (p[0] - p[1]) * 64;
        double sy = 224 + (p[0] + p[1]) * 32 - p[2] * 78.4;
        double near = (p[0] + p[1]) * 0.6124 + p[2] * 0.5;
        return new double[] { sx * SS, sy * SS, near };
    }

    static double[] Sub(double[] a, double[] b) { return new double[] { a[0]-b[0], a[1]-b[1], a[2]-b[2] }; }
    static double[] Cross(double[] a, double[] b) { return new double[] { a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0] }; }
    static double Dot(double[] a, double[] b) { return a[0]*b[0] + a[1]*b[1] + a[2]*b[2]; }
    static double[] Norm(double[] a) { double l = Math.Sqrt(Dot(a, a)); if (l < 1e-9) l = 1; return new double[] { a[0]/l, a[1]/l, a[2]/l }; }

    // Facing east instead of south: the whole scene is turned a quarter turn about the tile's centre.
    public bool East;
    static double[] Turn(double[] q) { return new double[] { q[1], -q[0], q[2] }; }

    void Triangle(double[][] p, double[][] uv, Color[,] tex, double[] flat) {
        if (East) p = new double[][] { Turn(p[0]), Turn(p[1]), Turn(p[2]) };
        double[] n = Norm(Cross(Sub(p[1], p[0]), Sub(p[2], p[0])));
        double[] view = { 0.6124, 0.6124, 0.5 };
        if (Dot(n, view) < 0) n = new double[] { -n[0], -n[1], -n[2] };
        double light = 0.68 + 0.5 * Math.Max(0, Dot(n, Norm(new double[] { -0.15, 0.75, 0.75 })));
        double[] a = Project(p[0]), b = Project(p[1]), c = Project(p[2]);
        double area = (b[0]-a[0])*(c[1]-a[1]) - (b[1]-a[1])*(c[0]-a[0]);
        if (Math.Abs(area) < 1e-9) return;
        int x0 = Math.Max(0, (int)Math.Min(a[0], Math.Min(b[0], c[0]))), x1 = Math.Min(W*SS-1, (int)Math.Max(a[0], Math.Max(b[0], c[0])) + 1);
        int y0 = Math.Max(0, (int)Math.Min(a[1], Math.Min(b[1], c[1]))), y1 = Math.Min(H*SS-1, (int)Math.Max(a[1], Math.Max(b[1], c[1])) + 1);
        for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) {
            double px = x + 0.5, py = y + 0.5;
            double w0 = ((b[0]-px)*(c[1]-py) - (b[1]-py)*(c[0]-px)) / area;
            double w1 = ((c[0]-px)*(a[1]-py) - (c[1]-py)*(a[0]-px)) / area;
            double w2 = 1 - w0 - w1;
            if (w0 < 0 || w1 < 0 || w2 < 0) continue;
            float near = (float)(w0*a[2] + w1*b[2] + w2*c[2]);
            int i = y * W * SS + x;
            if (hit[i] && near <= depth[i]) continue;
            double r, g, bl;
            if (tex != null) {
                double u = w0*uv[0][0] + w1*uv[1][0] + w2*uv[2][0], v = w0*uv[0][1] + w1*uv[1][1] + w2*uv[2][1];
                int tw = tex.GetLength(0), th = tex.GetLength(1);
                Color k = tex[Math.Min(tw-1, Math.Max(0, (int)(u*tw))), Math.Min(th-1, Math.Max(0, (int)(v*th)))];
                r = k.R; g = k.G; bl = k.B;
            } else { r = flat[0]; g = flat[1]; bl = flat[2]; }
            hit[i] = true; depth[i] = near;
            rgb[i*3] = (float)Math.Min(255, r*light); rgb[i*3+1] = (float)Math.Min(255, g*light); rgb[i*3+2] = (float)Math.Min(255, bl*light);
        }
    }

    void Tube(double[] a, double[] b, double radius, double[] color) {
        double[] d = Norm(Sub(b, a));
        double[] s = Norm(Cross(d, Math.Abs(d[2]) < 0.9 ? new double[] {0,0,1} : new double[] {1,0,0}));
        double[] t = Cross(d, s);
        const int N = 10;
        for (int i = 0; i < N; i++) {
            double q0 = 2*Math.PI*i/N, q1 = 2*Math.PI*(i+1)/N;
            double[][] v = new double[4][];
            for (int j = 0; j < 4; j++) {
                double q = (j == 0 || j == 3) ? q0 : q1; double[] o = j < 2 ? a : b;
                v[j] = new double[3];
                for (int k = 0; k < 3; k++) v[j][k] = o[k] + radius * (Math.Cos(q)*s[k] + Math.Sin(q)*t[k]);
            }
            Triangle(new double[][] { v[0], v[1], v[2] }, null, null, color);
            Triangle(new double[][] { v[0], v[2], v[3] }, null, null, color);
            Triangle(new double[][] { a, v[0], v[1] }, null, null, color);
            Triangle(new double[][] { b, v[2], v[3] }, null, null, color);
        }
    }

    const double Lean = 0.16;       // how far the guitar leans back per unit of height
    const double RestHeight = 0.13; // height of the arms the body rests on
    const double RestY = 0.03;
    const double YokeUp = 0.58;     // where the yoke grips the neck, measured up from the arms
    public const double ArmX = 0.075;       // half the distance between the two lower arms
    const double Bar = 0.012;       // thickness of the yoke
    const double NeckBack = -0.010; // model Z of the back of the neck, the same for every instrument
    static double[] P(double x, double y, double z) { return new double[] { x, y, z }; }
    static double[] Leaning(double x, double outward, double up) {
        double l = Math.Sqrt(1 + Lean*Lean);
        return P(x, RestY + (outward - up*Lean)/l, RestHeight + (up + outward*Lean)/l);
    }

    public bool Metal;   // metal frame instead of the wooden one
    // A row of slots along X. Instruments stand side by side with their faces turned along the row (toward +X),
    // lean back against a top rail, and their necks sit between rubber pads. The bodies rest on two low rails.
    public double HalfWidth = 0.46;
    public void Rack(int slots, double spacing) {
        HalfWidth = slots * spacing / 2 + 0.04;
        double[] wood = Metal ? new double[] { 86, 92, 102 } : new double[] { 122, 84, 50 }, rubber = { 52, 48, 46 };
        const double back = -0.085;
        Tube(Leaning(-HalfWidth, back, YokeUp), Leaning(HalfWidth, back, YokeUp), 0.014, wood);              // top rail
        Tube(Leaning(-HalfWidth, -0.07, -0.013), Leaning(HalfWidth, -0.07, -0.013), 0.013, rubber);          // back low rail
        Tube(Leaning(-HalfWidth, 0.07, -0.013), Leaning(HalfWidth, 0.07, -0.013), 0.013, rubber);            // front low rail
        for (int side = -1; side <= 1; side += 2) {
            double x = side * HalfWidth;
            Tube(Leaning(x, back, -0.02), Leaning(x, back, YokeUp), 0.014, wood);                            // end post
            Tube(Leaning(x, back, -0.02), Leaning(x, 0.07, -0.013), 0.012, wood);
            Tube(P(x, -0.12, 0.012), P(x, 0.12, 0.012), 0.012, wood);                                        // foot
            // Struts from the foot up to the bottom of the post and the two low rails, so nothing floats.
            foreach (double[] top in new double[][] { Leaning(x, back, -0.02), Leaning(x, -0.07, -0.013), Leaning(x, 0.07, -0.013) })
                Tube(P(x, top[1], 0.012), top, 0.012, wood);
            if (Metal) { Tube(P(x, 0.065, 0.012), P(x, 0.125, 0.012), 0.021, new double[] { 26, 26, 28 }); Tube(P(x, -0.125, 0.012), P(x, -0.065, 0.012), 0.021, new double[] { 26, 26, 28 }); }
        }
        for (int i = 0; i <= slots; i++) {
            double x = (i - slots / 2.0) * spacing;
            Tube(Leaning(x, back, YokeUp), Leaning(x, 0.045, YokeUp + 0.008), 0.010, rubber);                // pad between slots
        }
    }    public bool Flip;     // turn the model round, for one whose front faces the other way
    public bool Settle;   // lower it until it rests on both low rails, for one without a flat bottom
    public bool Center;
    public double NeckX;
    public void Guitar(string model, string texture, double scale, double slotX, double spacing) {
        string[] lines = File.ReadAllLines(model);
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>();
        List<int[]> faces = new List<int[]>();
        for (int i = 0; i < lines.Length; i++) {
            if (Regex.IsMatch(lines[i], @"^\s*Mesh\s") && verts.Count == 0) {
                int n = (int)Nums(lines[++i])[0];
                for (int k = 0; k < n; k++) verts.Add(Nums(lines[++i]));
                while (lines[++i].Trim().Length == 0) { }
                int f = (int)Nums(lines[i])[0];
                for (int k = 0; k < f; k++) { double[] q = Nums(lines[++i]); faces.Add(new int[] { (int)q[1], (int)q[2], (int)q[3] }); }
            } else if (Regex.IsMatch(lines[i], @"^\s*MeshTextureCoords\s") && uvs.Count == 0) {
                int n = (int)Nums(lines[++i])[0];
                for (int k = 0; k < n; k++) uvs.Add(Nums(lines[++i]));
            }
        }
        if (verts.Count == 0 || faces.Count == 0 || uvs.Count != verts.Count) throw new Exception("Could not read " + model);
        if (Flip) foreach (double[] v in verts) { v[0] = -v[0]; v[2] = -v[2]; }
        if (Center) {   // put the middle of the body in the middle, for one whose neck is off to a side
            double left = 9, right = -9;
            foreach (double[] v in verts) { left = Math.Min(left, v[0]); right = Math.Max(right, v[0]); }
            double mid = (left + right) / 2;
            foreach (double[] v in verts) v[0] -= mid;
            NeckX = -mid * scale;
        }
        double[] lo = { 9, 9, 9 }, hi = { -9, -9, -9 };
        foreach (double[] v in verts) for (int k = 0; k < 3; k++) { lo[k] = Math.Min(lo[k], v[k]); hi[k] = Math.Max(hi[k], v[k]); }
        // The models are held by the neck, so the body is the +Y end. Turn it upside down to stand on its body. X is not negated: the game's models are left-handed.
        Info = string.Format(CultureInfo.InvariantCulture, "x {0:F2}..{1:F2}  y {2:F2}..{3:F2}  z {4:F2}..{5:F2}", lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]);
        Color[,] tex;
        using (Bitmap bmp = new Bitmap(texture)) {
            tex = new Color[bmp.Width, bmp.Height];
            for (int y = 0; y < bmp.Height; y++) for (int x = 0; x < bmp.Width; x++) tex[x, y] = bmp.GetPixel(x, y);
        }
        // Stand the instrument on its body, face toward +X (-X facing east), with its back against the edge of its slot.
        // Facing east the whole scene is turned a quarter turn, so the faces are turned the other way to stay visible.
        double dir = East ? -1 : 1;
        double xBack = slotX - dir * (spacing / 2 - 0.02);
        double drop = 0;
        if (Settle) {
            double[] touch = { 9, 9 };   // the lowest point of the instrument above each rail
            foreach (int[] f in faces) for (int k = 0; k < 3; k++) {
                double[] a = verts[f[k]], b = verts[f[(k + 1) % 3]];
                for (int q = 0; q <= 20; q++) {
                    double outward = -dir * (a[0] + (b[0] - a[0]) * q / 20) * scale;
                    double up = (hi[1] - a[1] - (b[1] - a[1]) * q / 20) * scale;
                    for (int rail = 0; rail < 2; rail++)
                        if (Math.Abs(outward - (rail == 0 ? -0.07 : 0.07)) < 0.013) touch[rail] = Math.Min(touch[rail], up);
                }
            }
            foreach (double t0 in touch) if (t0 < 1) drop = Math.Max(drop, t0);
            Info += string.Format(CultureInfo.InvariantCulture, "  lowered {0:F3} (rails {1:F3}, {2:F3})", drop, touch[0], touch[1]);
        }
        foreach (int[] f in faces) {
            double[][] p = new double[3][], t = new double[3][];
            for (int k = 0; k < 3; k++) {
                double[] v = verts[f[k]];
                double[] q = Leaning(0, -dir * v[0] * scale, (hi[1] - v[1]) * scale - drop);
                p[k] = P(xBack + dir * ((v[2] - NeckBack) * scale + Bar), q[1], q[2]);
                t[k] = uvs[f[k]];
            }
            Triangle(p, t, tex, null);
        }
    }    static double[] Nums(string s) {
        MatchCollection m = Regex.Matches(s, @"-?\d+(\.\d+)?([eE][-+]?\d+)?");
        double[] r = new double[m.Count];
        for (int i = 0; i < r.Length; i++) r[i] = double.Parse(m[i].Value, CultureInfo.InvariantCulture);
        return r;
    }

    public void CopyTo(Bitmap sheet, int offsetX, int offsetY) {
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
            double r = 0, g = 0, b = 0; int n = 0;
            for (int j = 0; j < SS; j++) for (int i = 0; i < SS; i++) {
                int q = (y*SS + j) * W * SS + x*SS + i;
                if (!hit[q]) continue;
                r += rgb[q*3]; g += rgb[q*3+1]; b += rgb[q*3+2]; n++;
            }
            // Crisp edges: a pixel is solid when at least half of it is covered, otherwise clear.
            if (n * 2 >= SS*SS) sheet.SetPixel(offsetX + x, offsetY + y, Color.FromArgb(255, (int)(r/n), (int)(g/n), (int)(b/n)));
        }
    }
}
'@

$models   = Join-Path $Game 'media\models_X\weapons'
$textures = Join-Path $Game 'media\textures\weapons'
$Slots = 5
$Spacing = 0.17
$KeytarLook = 8    # after the eight guitar looks; its layers are tiles 84-93

# Same eight looks, in the same order, as the stands (tiles 1-8).
$looks = @(
    @('2handed\Guitar_ElectricBlack',     '2handed\Guitar_ElectricRed'),
    @('2handed\Guitar_ElectricBlue',      '2handed\Guitar_ElectricBlue'),
    @('2handed\Guitar_ElectricBlack',     '2handed\Guitar_ElectricBlack'),
    @('2handed\Guitar_Acoustic',          '2handed\Guitar_Acoustic'),
    @('2handed\Guitar_ElectricBassRed',   '2handed\Guitar_ElectricBassRed'),
    @('2handed\Guitar_ElectricBassBlue',  '2handed\Guitar_ElectricBassBlue'),
    @('2handed\Guitar_ElectricBassBlack', '2handed\Guitar_ElectricBassBlack'),
    @('1handed\Banjo', '1handed\Banjo')
)

function Render-Layer([bool]$metal, [bool]$east, [int]$slot, [int]$look) {
    $r = New-Object RackRenderer
    $r.East = $east; $r.Metal = $metal
    if ($slot -lt 0) { $r.Rack($Slots, $Spacing) }
    else {
        $x = ($slot - ($Slots - 1) / 2.0) * $Spacing
        $files = if ($look -eq $KeytarLook) { $r.Flip = $true; $r.Settle = $true; $r.Center = $true; @('2handed\Keytar', '2handed\Keytar') } else { $looks[$look] }
        $r.Guitar((Join-Path $models "$($files[0]).x"), (Join-Path $textures "$($files[1]).png"), 1.5, $x, $Spacing)
    }
    $bmp = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $r.CopyTo($bmp, 0, 0)
    $bmp
}

if ($Preview) {
    # rows: wooden south, wooden east, metal south; columns: different mixes of instruments (-1 = empty slot)
    $mixes = @( @(3, 0, 5, 7, 8), @(8, 1, 4, -1, 2), @(8, 8, 8, 8, 8) )
    $rows  = @( @($false, $false), @($false, $true), @($true, $false) )
    $crop = New-Object Drawing.Rectangle 0, 105, 128, 140
    $Z = 3
    $canvas = New-Object Drawing.Bitmap ($crop.Width * $Z * $mixes.Count), ($crop.Height * $Z * $rows.Count), ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($canvas); $g.Clear([Drawing.Color]::FromArgb(255, 70, 90, 70))
    $g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'
    for ($row = 0; $row -lt $rows.Count; $row++) {
        for ($m = 0; $m -lt $mixes.Count; $m++) {
            $metal = $rows[$row][0]; $east = $rows[$row][1]
            $cell = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $cg = [Drawing.Graphics]::FromImage($cell)
            $base = Render-Layer $metal $east -1 0; $cg.DrawImage($base, 0, 0); $base.Dispose()
            $order = @(0..($Slots - 1)); if ($east) { [array]::Reverse($order) }
            foreach ($s in $order) {
                if ($mixes[$m][$s] -ge 0) { $l = Render-Layer $metal $east $s $mixes[$m][$s]; $cg.DrawImage($l, 0, 0); $l.Dispose() }
            }
            $cg.Dispose()
            $dest = New-Object Drawing.Rectangle ($m * $crop.Width * $Z), ($row * $crop.Height * $Z), ($crop.Width * $Z), ($crop.Height * $Z)
            $g.DrawImage($cell, $dest, $crop, 'Pixel'); $cell.Dispose()
        }
    }
    $canvas.Save($Preview, [Drawing.Imaging.ImageFormat]::Png); $g.Dispose()
    "preview: $Preview"
}
if (-not $PreviewOnly) {
    $tileW = 128; $tileH = 256; $columns = 8; $rows = 12
    $sheet = New-Object Drawing.Bitmap ($tileW * $columns), ($tileH * $rows), ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $sg = [Drawing.Graphics]::FromImage($sheet)
    function Put-Tile([int]$n, $layer) { $sg.DrawImage($layer, (($n % $columns) * $tileW), ([int][Math]::Floor($n / $columns) * $tileH)); $layer.Dispose() }
    $n = 0
    foreach ($metal in $false, $true) { foreach ($east in $false, $true) { Put-Tile $n (Render-Layer $metal $east -1 0); $n++ } }
    foreach ($f in 0, 1) {
        for ($slot = 0; $slot -lt $Slots; $slot++) {
            for ($look = 0; $look -lt $looks.Count; $look++) {
                Put-Tile (4 + $f * $Slots * 8 + $slot * 8 + $look) (Render-Layer $false ($f -eq 1) $slot $look)
            }
        }
        for ($slot = 0; $slot -lt $Slots; $slot++) { Put-Tile (4 + 2 * $Slots * 8 + $f * $Slots + $slot) (Render-Layer $false ($f -eq 1) $slot $KeytarLook) }
        "overlays facing $f done"
    }
    $sg.Dispose()
    $sheet.Save($Out, [Drawing.Imaging.ImageFormat]::Png); $sheet.Dispose()
    "sheet: $Out"

    # Icons (32x32): a rack holding five instruments.
    $textureDir = Join-Path (Split-Path -Parent (Split-Path -Parent $Out)) 'DisplayYourInstruments\42\media\textures'
    foreach ($metal in $false, $true) {
        $cell = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $cg = [Drawing.Graphics]::FromImage($cell)
        $base = Render-Layer $metal $false -1 0; $cg.DrawImage($base, 0, 0); $base.Dispose()
        $mix = @(3, 0, 5, 7, 8)
        for ($s = 0; $s -lt $Slots; $s++) { $l = Render-Layer $metal $false $s $mix[$s]; $cg.DrawImage($l, 0, 0); $l.Dispose() }
        $cg.Dispose()
        $icon = New-Object Drawing.Bitmap 32, 32, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $ig = [Drawing.Graphics]::FromImage($icon); $ig.InterpolationMode = 'HighQualityBicubic'
        $ig.DrawImage($cell, (New-Object Drawing.Rectangle 0, 0, 32, 32), (New-Object Drawing.Rectangle 0, 118, 128, 128), 'Pixel')
        $kind = if ($metal) { 'Metal' } else { 'Wood' }
        foreach ($prefix in 'Item', 'Container') { $icon.Save((Join-Path $textureDir "${prefix}_GuitarRack$kind.png"), [Drawing.Imaging.ImageFormat]::Png) }
        $ig.Dispose(); $icon.Dispose(); $cell.Dispose()
    }
    "icons written"
}