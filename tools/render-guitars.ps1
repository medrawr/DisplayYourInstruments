# Renders the stand, empty and holding each vanilla guitar, from the game's own 3D models.
# Output is a sheet of 128x256 tiles, 8 per row, that build.ps1 turns into game files.
param(
    [string]$Game = 'C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid',
    [string]$Out  = (Join-Path (Split-Path -Parent $PSScriptRoot) 'art\display_your_instruments_01.png')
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

public class StandRenderer {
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
    public double YokeUp = 0.58;    // where the yoke grips the neck, measured up from the arms (lower for the violin)
    const double ArmX = 0.075;       // half the distance between the two lower arms
    const double Bar = 0.012;       // thickness of the yoke
    const double NeckBack = -0.010; // model Z of the back of the neck, the same for every instrument
    static double[] P(double x, double y, double z) { return new double[] { x, y, z }; }
    static double[] Leaning(double x, double outward, double up) {
        double l = Math.Sqrt(1 + Lean*Lean);
        return P(x, RestY + (outward - up*Lean)/l, RestHeight + (up + outward*Lean)/l);
    }

    public bool Metal;   // metal stand instead of the wooden one
    public void Stand() {
        double[] wood = Metal ? new double[] { 86, 92, 102 } : new double[] { 122, 84, 50 }, rubber = { 52, 48, 46 };
        const double back = -0.085; // the post runs behind the deepest body
        double[] hub = Leaning(0, back, -0.02), top = Leaning(0, back, YokeUp);
        Tube(hub, top, 0.014, wood);
        double[][] legs = { P(-0.17, 0.12, 0.012), P(0.17, 0.12, 0.012), P(0.00, -0.21, 0.012) };
        foreach (double[] leg in legs) {
            Tube(hub, leg, 0.012, wood);
            if (Metal) {   // black rubber feet, like the mic stand and the drum kit
                double[] d = Norm(Sub(leg, hub));
                double[] start = { leg[0] - d[0] * 0.045, leg[1] - d[1] * 0.045, leg[2] - d[2] * 0.045 };
                Tube(start, P(leg[0] + d[0] * 0.006, leg[1] + d[1] * 0.006, leg[2] + d[2] * 0.006), 0.021, new double[] { 26, 26, 28 });
            }
        }
        Tube(top, Leaning(NeckX, 0, YokeUp), Bar, wood);
        Tube(Leaning(NeckX - 0.042, 0, YokeUp), Leaning(NeckX + 0.042, 0, YokeUp), Bar, rubber);
        for (int side = -1; side <= 1; side += 2) {
            double n = NeckX + side * 0.042, x = side * ArmX;
            Tube(Leaning(n, 0, YokeUp), Leaning(n, 0.045, YokeUp + 0.008), 0.010, rubber);
            Tube(hub, Leaning(x, back + 0.03, -0.013), 0.012, wood);
            Tube(Leaning(x, back + 0.03, -0.013), Leaning(x, 0.050, -0.013), 0.013, rubber);
            Tube(Leaning(x, 0.050, -0.013), Leaning(x, 0.050, 0.035), 0.012, rubber);
        }
    }
    public bool Flip;   // turn the model round, for one whose front faces the other way
    public bool Center;
    public double NeckX;   // where the neck ends up across the stand; the yoke reaches over to it
    public void Guitar(string model, string texture, double scale) {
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
        // Lower the instrument until its body touches the two arms.
        double drop = 9;
        foreach (int[] f in faces) for (int k = 0; k < 3; k++) {
            double[] a = verts[f[k]], b = verts[f[(k + 1) % 3]];
            for (int q = 0; q <= 20; q++) {
                double x = Math.Abs(a[0] + (b[0] - a[0]) * q / 20) * scale;
                if (Math.Abs(x - ArmX) < 0.013) drop = Math.Min(drop, (hi[1] - a[1] - (b[1] - a[1]) * q / 20) * scale);
            }
        }
        if (drop > 1) throw new Exception("No contact with the stand: " + model);
        Info += string.Format(CultureInfo.InvariantCulture, "  lowered {0:F3}", drop);
        foreach (int[] f in faces) {
            double[][] p = new double[3][], t = new double[3][];
            for (int k = 0; k < 3; k++) {
                double[] v = verts[f[k]];
                p[k] = Leaning(v[0] * scale, (v[2] - NeckBack) * scale + Bar, (hi[1] - v[1]) * scale - drop);
                t[k] = uvs[f[k]];
            }
            Triangle(p, t, tex, null);
        }
    }
    double[] Frame { get { return Metal ? new double[] { 86, 92, 102 } : new double[] { 122, 84, 50 }; } }
    static readonly double[] Black = { 40, 38, 40 };
    // Three legs on the ground meeting at a hub. The metal stand has black rubber feet.
    void Legs(double[] hub, double[][] feet) {
        foreach (double[] foot in feet) {
            Tube(hub, foot, 0.014, Frame);
            if (Metal) {
                double[] d = Norm(Sub(foot, hub));
                Tube(P(foot[0] - d[0] * 0.045, foot[1] - d[1] * 0.045, foot[2] - d[2] * 0.045), P(foot[0] + d[0] * 0.006, foot[1] + d[1] * 0.006, foot[2] + d[2] * 0.006), 0.021, new double[] { 26, 26, 28 });
            }
        }
    }
    // Reads an instrument's mesh: corner points, their texture coordinates and the triangles.
    static void Load(string model, List<double[]> verts, List<double[]> uvs, List<int[]> faces) {
        string[] lines = File.ReadAllLines(model);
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
    }
    // Draws a mesh whose corner points are already where they belong on the tile.
    void Mesh(List<double[]> at, List<double[]> uvs, List<int[]> faces, string texture) {
        Color[,] tex;
        using (Bitmap bmp = new Bitmap(texture)) {
            tex = new Color[bmp.Width, bmp.Height];
            for (int y = 0; y < bmp.Height; y++) for (int x = 0; x < bmp.Width; x++) tex[x, y] = bmp.GetPixel(x, y);
        }
        foreach (int[] f in faces) {
            double[][] p = new double[3][], t = new double[3][];
            for (int k = 0; k < 3; k++) { double[] q = at[f[k]]; p[k] = P(q[0], q[1], q[2]); t[k] = uvs[f[k]]; }
            Triangle(p, t, tex, null);
        }
    }
    // For the saxophone: seen in profile, leaning back with its bell toward the back, on a low tripod. An arm comes up
    // behind the bell with a short strap over it, and a rest sits under the bottom bow.
    public void SaxStand(string model, string texture, double scale) {
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>();
        List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        double foot = -9, left = 9, right = -9;
        foreach (double[] v in verts) { foot = Math.Max(foot, v[1]); left = Math.Min(left, v[2]); right = Math.Max(right, v[2]); }
        double lean = 16 * Math.PI / 180;
        List<double[]> at = new List<double[]>();   // across, front(+)/back(-), height, height before leaning
        foreach (double[] v in verts) {
            double y = v[0] * scale, h = (foot - v[1]) * scale;
            at.Add(new double[] { -(v[2] - (left + right) / 2) * scale, y * Math.Cos(lean) - h * Math.Sin(lean), y * Math.Sin(lean) + h * Math.Cos(lean), h });
        }
        double low = 9, back = 9, front = -9;
        foreach (double[] q in at) { low = Math.Min(low, q[2]); back = Math.Min(back, q[1]); front = Math.Max(front, q[1]); }
        foreach (double[] q in at) { q[1] += 0.02 - (back + front) / 2; q[2] += 0.125 - low; }
        double[] bottom = at[0], rim = null;
        foreach (double[] q in at) {
            if (q[2] < bottom[2]) bottom = q;
            if (q[3] < 0.45 && (rim == null || q[1] < rim[1])) rim = q;   // the back-most point of the lower half is the bell's rim
        }
        double height = rim[2] - 0.022, behind = 9;                      // where the strap goes, and the back of the bell there
        foreach (double[] q in at) if (q[3] < 0.45 && Math.Abs(q[2] - height) < 0.03) behind = Math.Min(behind, q[1]);
        if (behind > 8) throw new Exception("No bell to hold in " + model);

        double[] hub = P(0.02, -0.03, 0.09), neck = P(0.02, -0.03, 0.12);
        Legs(hub, new double[][] { P(-0.19, 0.10, 0.012), P(0.21, 0.10, 0.012), P(0.0, -0.22, 0.012) });
        Tube(hub, P(0.02, -0.03, 0.14), 0.026, Black);
        Tube(neck, P(0, behind - 0.008, height - 0.01), 0.017, Frame);
        Tube(neck, P(0, bottom[1], bottom[2] - 0.01), 0.016, Black);
        // The strap runs level across the screen from the back of the bell, slanted like the rim. It is moved along the
        // line of sight, which leaves it in the same place on screen but in front of the bell.
        double side = East ? -1 : 1, width = 0.034, pull = 0.12;
        double[] start = P(side * 0.6124 * pull, behind + 0.6124 * pull, height + 0.5 * pull);
        Tube(start, P(start[0] - side * 0.7071 * width, start[1] + 0.7071 * width, start[2] + width * 0.55), 0.013, Black);
        Mesh(at, uvs, faces, texture);
    }
    // For the trumpet and flute: only legs show; the instrument stands on the hub and covers whatever holds it.
    public void PegStand() {
        Legs(P(0, 0, 0.05), new double[][] { P(-0.18, 0.11, 0.012), P(0.18, 0.11, 0.012), P(0.0, -0.21, 0.012) });
    }
    // Stands an instrument upright with its lowest point at height z0 and its lower end (the bell of a trumpet) over the
    // middle of the tile.
    public double Turned;   // degrees to spin an upright instrument about its own length, to show a better side
    public void Upright(string model, string texture, double scale, double z0, bool sideOn) {
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>();
        List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        if (sideOn) foreach (double[] v in verts) { double a0 = v[0]; v[0] = v[2]; v[2] = -a0; }
        double turn = Turned * Math.PI / 180;
        foreach (double[] v in verts) {
            double x = v[0], z = v[2];
            v[0] = x * Math.Cos(turn) + z * Math.Sin(turn); v[2] = z * Math.Cos(turn) - x * Math.Sin(turn);
        }
        double foot = -9;
        foreach (double[] v in verts) foot = Math.Max(foot, v[1]);   // the model's +Y end is the bottom
        double[] lo = { 9, 9 }, hi = { -9, -9 };                      // across (x) and front to back (z), near the foot only
        foreach (double[] v in verts) {
            if (foot - v[1] > 0.02) continue;
            lo[0] = Math.Min(lo[0], v[0]); hi[0] = Math.Max(hi[0], v[0]); lo[1] = Math.Min(lo[1], v[2]); hi[1] = Math.Max(hi[1], v[2]);
        }
        List<double[]> at = new List<double[]>();
        foreach (double[] v in verts)
            at.Add(P((v[0] - (lo[0] + hi[0]) / 2) * scale, (v[2] - (lo[1] + hi[1]) / 2) * scale, z0 + (foot - v[1]) * scale));
        Mesh(at, uvs, faces, texture);
    }
    static double[] Nums(string s) {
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
            if (n > 0) sheet.SetPixel(offsetX + x, offsetY + y, Color.FromArgb(255 * n / (SS*SS), (int)(r/n), (int)(g/n), (int)(b/n)));
        }
    }
}
'@

$models   = Join-Path $Game 'media\models_X\weapons'
$textures = Join-Path $Game 'media\textures\weapons'

# Order matters: the position here is the sprite number used in DisplayYourInstruments.lua.
$tiles = @(
    $null,
    @('2handed\Guitar_ElectricBlack',     '2handed\Guitar_ElectricRed'),      # the game also uses the black mesh for red
    @('2handed\Guitar_ElectricBlue',      '2handed\Guitar_ElectricBlue'),
    @('2handed\Guitar_ElectricBlack',     '2handed\Guitar_ElectricBlack'),
    @('2handed\Guitar_Acoustic',          '2handed\Guitar_Acoustic'),
    @('2handed\Guitar_ElectricBassRed',   '2handed\Guitar_ElectricBassRed'),
    @('2handed\Guitar_ElectricBassBlue',  '2handed\Guitar_ElectricBassBlue'),
    @('2handed\Guitar_ElectricBassBlack', '2handed\Guitar_ElectricBassBlack'),
    @('1handed\Banjo', '1handed\Banjo')
)

# Tiles 0-8 face south, 9-17 the same facing east (DisplayYourInstruments.EAST_OFFSET). Tiles 18-35 repeat all
# eighteen on the metal stand (DisplayYourInstruments.METAL_OFFSET).
$sheet = New-Object Drawing.Bitmap 1024, 1792, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
foreach ($metal in $false, $true) {
    foreach ($east in $false, $true) {
        for ($i = 0; $i -lt $tiles.Count; $i++) {
            $r = New-Object StandRenderer
            $r.East = $east
            $r.Metal = $metal
            $r.Stand()
            if ($tiles[$i]) {
                $r.Guitar((Join-Path $models "$($tiles[$i][0]).x"), (Join-Path $textures "$($tiles[$i][1]).png"), 1.5)   # 1.5 matches the size of items placed in the world
                "tile $i  metal=$metal east=$east  $($tiles[$i][1])  $($r.Info)"
            }
            $n = $i + $(if ($east) { 9 } else { 0 }) + $(if ($metal) { 18 } else { 0 })
            $r.CopyTo($sheet, ($n % 8) * 128, [int][Math]::Floor($n / 8) * 256)
        }
    }
}
# The keytar, added after the guitars so their tile numbers stay put: 36 wood south, 37 wood east, 38 metal south, 39 metal east.
$n = 36
foreach ($metal in $false, $true) {
    foreach ($east in $false, $true) {
        $r = New-Object StandRenderer
        $r.East = $east; $r.Metal = $metal; $r.Flip = $true; $r.Center = $true
        $r.Guitar((Join-Path $models '2handed\Keytar.x'), (Join-Path $textures '2handed\Keytar.png'), 1.5)
        $r.Stand()   # after the keytar, so the yoke knows where its neck is
        $r.CopyTo($sheet, ($n % 8) * 128, [int][Math]::Floor($n / 8) * 256)
        $n++
    }
}
# Violin, saxophone, trumpet and flute, four tiles each in the same order as the keytar's: tiles 40-55.
$one = Join-Path $models '1handed'; $oneTex = Join-Path $textures '1handed'
foreach ($kind in 'Violin', 'Saxophone', 'Trumpet', 'Flute') {
    $model = Join-Path $one "$kind.x"; $texture = Join-Path $oneTex "$kind.png"
    foreach ($metal in $false, $true) {
        foreach ($east in $false, $true) {
            $r = New-Object StandRenderer
            $r.East = $east; $r.Metal = $metal
            switch ($kind) {
                'Violin'    { $r.YokeUp = 0.35; $r.Flip = $true; $r.Stand(); $r.Guitar($model, $texture, 1.5) }   # the guitar stand, shorter
                'Saxophone' { $r.SaxStand($model, $texture, 1.5) }
                'Trumpet'   { $r.PegStand(); $r.Upright($model, $texture, 1.5, 0.045, $true) }
                # turned so the mouthpiece and keys show best
                'Flute'     { $r.PegStand(); $r.Turned = $(if ($east) { 90 } else { 180 }); $r.Upright($model, $texture, 1.5, 0.045, $false) }
            }
            $r.CopyTo($sheet, ($n % 8) * 128, [int][Math]::Floor($n / 8) * 256)
            $n++
        }
    }
}
$sheet.Save($Out, [Drawing.Imaging.ImageFormat]::Png)
# Icons (32x32): the stand holding a guitar, cropped from the finished sheet.
function Save-Icon($sheet, [int]$tile, [int]$size, [string]$path) {
    $x0 = ($tile % 8) * 128; $y0 = [int][Math]::Floor($tile / 8) * 256
    $minX = 999; $minY = 999; $maxX = -1; $maxY = -1
    for ($y = 0; $y -lt 256; $y++) { for ($x = 0; $x -lt 128; $x++) {
        if ($sheet.GetPixel($x0 + $x, $y0 + $y).A -gt 20) { $minX = [Math]::Min($minX, $x); $maxX = [Math]::Max($maxX, $x); $minY = [Math]::Min($minY, $y); $maxY = [Math]::Max($maxY, $y) }
    } }
    $w = $maxX - $minX + 1; $h = $maxY - $minY + 1; $side = [Math]::Max($w, $h)
    $icon = New-Object Drawing.Bitmap $size, $size, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($icon)
    $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::HighQuality
    $inner = $size - 4
    $scale = $inner / $side
    $dw = [int]($w * $scale); $dh = [int]($h * $scale)
    $g.DrawImage($sheet, (New-Object Drawing.Rectangle ([int](($size - $dw) / 2)), ([int](($size - $dh) / 2)), $dw, $dh), (New-Object Drawing.Rectangle ($x0 + $minX), ($y0 + $minY), $w, $h), [Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()
    $icon.Save($path, [Drawing.Imaging.ImageFormat]::Png)
    $icon.Dispose()
}
$textureDir = Join-Path (Split-Path -Parent $Out | Split-Path -Parent) 'DisplayYourInstruments\42\media\textures'
New-Item -ItemType Directory -Force $textureDir | Out-Null
Save-Icon $sheet 4  32 (Join-Path $textureDir 'Item_GuitarStandWood.png')
Save-Icon $sheet 20 32 (Join-Path $textureDir 'Item_GuitarStandMetal.png')
# The icon beside the loot window's container list (the shelf it shows by default).
Save-Icon $sheet 4  32 (Join-Path $textureDir 'Container_GuitarStandWood.png')
Save-Icon $sheet 20 32 (Join-Path $textureDir 'Container_GuitarStandMetal.png')
$sheet.Dispose()
"Saved $Out"
