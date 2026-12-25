# Renders the wall displays from the game's own 3D models, as a sheet of 128x256 tiles, 8 per row:
#   tiles 0-3    the empty frames: wall hook facing south, hook facing east, wall rack south, wall rack east
#   tiles 4-19   one instrument on the hook, a transparent layer: tile = 4 + facing * 8 + look
#   tiles 20-83  one instrument in one slot of the wall rack:     tile = 20 + facing * 32 + slot * 8 + look
#   tiles 84-87  the hook holding a saxophone (84 south, 85 east) a violin (86, 87), a trumpet (88, 89), a flute (90, 91) or a keytar (92, 93): whole pictures, with their own holder
#                (facing 0 = south, on a north wall; 1 = east, on a west wall; look 0-7 = tiles 1-8 of the stand sheet)
# With -Grouped it draws the other sheet instead, for a hook holding two or more instruments: whole pictures, 16 per row.
#   tiles 0-129    one instrument upright in one spot: tile = look * 10 + facing * 5 + spot
#                  (look 0-7 as above, then 8 keytar, 9 violin, 10 saxophone, 11 trumpet, 12 flute;
#                  spot 0 left of three, 1 left of two, 2 middle of three, 3 right of two, 4 right of three)
#   tiles 130-139  lying flat above the others, south then east: trumpet upper (130), flute lower (132),
#                  trumpet lower (134), flute upper (136), trumpet upper over a flute (138). The lower spot is just above the upright instruments.
#   tiles 140-171  a guitar hung high on an outer spot, for three guitars together: 140 + look * 4 + facing * 2, then
#                  the left spot and the right spot. Its top is level with the upper trumpet.
# Also draws the icons for the inventory and the loot window.
param(
    [string]$Game = 'C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid',
    [string]$Out  = (Join-Path (Split-Path -Parent $PSScriptRoot) 'art\display_your_instruments_03.png'),
    [switch]$Grouped,            # draw the sheet for a hook holding several instruments
    [string]$Preview = '',      # also draw a picture of sample displays to this path
    [switch]$PreviewOnly         # draw only that picture, not the sheet
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;

public class WallRenderer {
    const int W = 128, H = 256, SS = 4;
    float[] depth = new float[W * SS * H * SS];
    float[] rgb = new float[W * SS * H * SS * 3];
    bool[] hit = new bool[W * SS * H * SS];
    public string Info = "";

    // World: X runs along the wall, Y points out of it into the room, Z is up. One unit is one tile.
    // Facing south the wall is the north edge of the tile (Y = -0.5); facing east the scene is turned onto the west edge.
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

    public bool East;
    static double[] Turn(double[] q) { return new double[] { q[1], -q[0], q[2] }; }

    bool evenLight;   // light the east view's model as if it faced south, for one too dark to read otherwise
    void Triangle(double[][] p, double[][] uv, Color[,] tex, double[] flat) {
        double[][] unturned = p;
        if (East) p = new double[][] { Turn(p[0]), Turn(p[1]), Turn(p[2]) };
        double[] n = Norm(Cross(Sub(p[1], p[0]), Sub(p[2], p[0])));
        double[] view = { 0.6124, 0.6124, 0.5 };
        if (Dot(n, view) < 0) n = new double[] { -n[0], -n[1], -n[2] };
        double light = 0.68 + 0.5 * Math.Max(0, Dot(n, Norm(new double[] { -0.15, 0.75, 0.75 })));
        light *= 1 - 0.3 * Math.Abs(n[0]);   // the sides of an instrument are darker, as in the game
        if (evenLight && East && tex != null) {
            double[] m = Norm(Cross(Sub(unturned[1], unturned[0]), Sub(unturned[2], unturned[0])));
            if (Dot(m, view) < 0) m = new double[] { -m[0], -m[1], -m[2] };
            light = (0.68 + 0.5 * Math.Max(0, Dot(m, Norm(new double[] { -0.15, 0.75, 0.75 })))) * (1 - 0.3 * Math.Abs(m[0]));
        }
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

    void Box(double[] lo, double[] hi, double[] color) {
        double[][] c = new double[8][];
        for (int i = 0; i < 8; i++) c[i] = new double[] { (i & 1) != 0 ? hi[0] : lo[0], (i & 2) != 0 ? hi[1] : lo[1], (i & 4) != 0 ? hi[2] : lo[2] };
        int[][] quads = { new[] {0,1,3,2}, new[] {4,5,7,6}, new[] {0,1,5,4}, new[] {2,3,7,6}, new[] {0,2,6,4}, new[] {1,3,7,5} };
        foreach (int[] q in quads) {
            Triangle(new double[][] { c[q[0]], c[q[1]], c[q[2]] }, null, null, color);
            Triangle(new double[][] { c[q[0]], c[q[2]], c[q[3]] }, null, null, color);
        }
    }

    public const double WallY = -0.47;      // the wall surface
    public const double HookZ = 1.50;       // height of the hooks
    const double Gap = 0.05;                // how far a hanging instrument is held off the wall
    const double NeckBack = -0.010;         // model Z of the back of the neck, the same for every instrument
    static double[] P(double x, double y, double z) { return new double[] { x, y, z }; }
    const double HeadLen = 0.13;            // from the top of the headstock down to the nut, where the fork holds the neck
    static readonly double[] Wood = { 108, 74, 44 };
    static readonly double[] Iron = { 62, 60, 64 };   // the large hook the recipe uses

    // A fork sticking out of the wall: two prongs with the neck between them and the headstock resting on top, tips turned up into a U.
    void Peg(double x, double z) {
        foreach (int side in new[] { -1, 1 }) {
            double px = x + side * 0.048;                                      // wide enough to clear the neck on both sides
            Tube(P(px, WallY, z), P(px, WallY + 0.10, z), 0.012, Iron);        // arm from the wall
            Tube(P(px, WallY + 0.10, z - 0.012), P(px, WallY + 0.10, z + 0.08), 0.012, Iron);   // post beside the neck, like the stand's pads
        }
    }

    // One hook on its own.
    public void Hook() { Box(P(-0.07, WallY, HookZ - 0.05), P(0.07, WallY + 0.014, HookZ + 0.05), Wood); Peg(0, HookZ); }

    // A wooden board along the wall with a peg for each slot.
    public void Board(int slots, double spacing) {
        double half = Math.Min(0.5, slots * spacing / 2 + 0.01);
        Box(P(-half, WallY, HookZ - 0.05), P(half, WallY + 0.025, HookZ + 0.05), Wood);
        for (int i = 0; i < slots; i++) Peg((i - (slots - 1) / 2.0) * spacing, HookZ);
    }

    // Hangs the instrument by its neck over the peg at slotX, its face toward the room.
    public void Guitar(string model, string texture, double scale, double slotX) {
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>();
        List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        double[] lo = { 9, 9, 9 }, hi = { -9, -9, -9 };
        foreach (double[] v in verts) for (int k = 0; k < 3; k++) { lo[k] = Math.Min(lo[k], v[k]); hi[k] = Math.Max(hi[k], v[k]); }
        Info = string.Format(CultureInfo.InvariantCulture, "x {0:F2}..{1:F2}  y {2:F2}..{3:F2}  z {4:F2}..{5:F2}", lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]);
        Color[,] tex;
        using (Bitmap bmp = new Bitmap(texture)) {
            tex = new Color[bmp.Width, bmp.Height];
            for (int y = 0; y < bmp.Height; y++) for (int x = 0; x < bmp.Width; x++) tex[x, y] = bmp.GetPixel(x, y);
        }
        // The models are held by the neck: the head is the low-Y end. It hangs with the head on top, just above the peg.
        double headZ = HookZ + HeadLen + 0.012;
        foreach (int[] f in faces) {
            double[][] p = new double[3][], t = new double[3][];
            for (int k = 0; k < 3; k++) {
                double[] v = verts[f[k]];
                p[k] = P(slotX + v[0] * scale, WallY + 0.02 + Gap + (v[2] - NeckBack) * scale, headZ - (v[1] - lo[1]) * scale);
                t[k] = uvs[f[k]];
            }
            Triangle(p, t, tex, null);
        }
    }

    // from `from`, along `step`, bowed down by `bow` in the middle
    void Curve(double[] from, double[] step, double bow) {
        double[] last = from;
        for (int i = 1; i <= 8; i++) {
            double q = i / 8.0;
            double[] next = P(from[0] + step[0] * q, from[1] + step[1] * q, from[2] + step[2] * q - bow * 4 * q * (1 - q));
            Tube(last, next, 0.012, Iron);
            last = next;
        }
    }
    // The points where the mesh crosses the height z.
    static List<double[]> CrossSection(List<double[]> at, List<int[]> faces, double z) {
        List<double[]> r = new List<double[]>();
        foreach (int[] f in faces) for (int e = 0; e < 3; e++) {
            double[] a = at[f[e]], b = at[f[(e + 1) % 3]];
            if ((a[2] - z) * (b[2] - z) > 0 || a[2] == b[2]) continue;
            double q = (z - a[2]) / (b[2] - a[2]);
            r.Add(P(a[0] + q * (b[0] - a[0]), a[1] + q * (b[1] - a[1]), z));
        }
        if (r.Count == 0) throw new Exception("The saxophone has no bell to hold.");
        return r;
    }
    // The saxophone in profile, leaning with its bell to the right, cradled at the bell and under the bottom curve.
    // It brings its own holder, so it is drawn without the frame's wooden plate and fork.
    public void Sax(string model, string texture, double scale) {
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>();
        List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        double foot = -9, near = 9, far = -9;
        foreach (double[] v in verts) { foot = Math.Max(foot, v[1]); near = Math.Min(near, v[2]); far = Math.Max(far, v[2]); }
        double lean = 20 * Math.PI / 180, mid = (near + far) / 2;
        List<double[]> at = new List<double[]>(), upright = new List<double[]>();   // upright: across and height before leaning
        foreach (double[] v in verts) {
            double x = -v[0] * scale, y = -(v[2] - mid) * scale, h = (foot - v[1]) * scale;
            upright.Add(new double[] { x, h });
            at.Add(P(x * Math.Cos(lean) + h * Math.Sin(lean), y, h * Math.Cos(lean) - x * Math.Sin(lean)));
        }
        double[] lo = { 9, 9, 9 }, hi = { -9, -9, -9 };
        foreach (double[] v in at) for (int k = 0; k < 3; k++) { lo[k] = Math.Min(lo[k], v[k]); hi[k] = Math.Max(hi[k], v[k]); }
        foreach (double[] v in at) { v[0] -= (lo[0] + hi[0]) / 2; v[1] += WallY + 0.065 - lo[1]; v[2] += 0.95 - lo[2]; }

        // the bell is the lower part on the right; its rim is the top of that
        double rimHeight = -9, rimRight = -9, rimZ = 0;
        for (int i = 0; i < at.Count; i++) if (upright[i][0] > 0.07 && upright[i][1] < 0.5) rimHeight = Math.Max(rimHeight, upright[i][1]);
        for (int i = 0; i < at.Count; i++) {
            if (upright[i][0] <= 0.05 || upright[i][1] >= 0.5 || upright[i][1] < rimHeight - 0.045) continue;
            if (at[i][0] > rimRight) { rimRight = at[i][0]; rimZ = at[i][2]; }
        }
        double side = East ? -1 : 1;   // the viewer's side, before the scene is turned
        double z = rimZ - 0.035, best = -9;
        double[] edge = null;          // the bell's right edge as seen on screen
        foreach (double[] v in CrossSection(at, faces, z)) if (v[0] - side * v[1] > best) { best = v[0] - side * v[1]; edge = v; }
        // An arm comes up under the bell from the wall; facing east it is behind the bell, out of sight.
        double back = (edge[1] - WallY) / 0.6124;
        if (!East) Tube(P(edge[0] - side * 0.6124 * back, WallY, z - 0.5 * back - 0.10), edge, 0.016, Iron);
        // The band and the bottom cradle are moved along the line of sight: same place on screen, but in front of the sax.
        double pull = 0.16;
        double[] band = P(edge[0] + side * 0.6124 * pull, edge[1] + 0.6124 * pull, edge[2] + 0.5 * pull - 0.018);
        Curve(band, P(-0.7071 * 0.066, side * 0.7071 * 0.066, 0.022), 0.024);
        double lowest = -1e9, half = 0.034;
        double[] bottom = null;        // the lowest point of the sax on screen
        foreach (double[] v in at) {
            double onScreen = (East ? v[1] - v[0] : v[0] + v[1]) * 32 - v[2] * 78.4;
            if (onScreen > lowest) { lowest = onScreen; bottom = v; }
        }
        double[] across = P(0.7071, -side * 0.7071, 0);
        double[] left = P(bottom[0] + side * 0.6124 * pull - across[0] * half, bottom[1] + 0.6124 * pull - across[1] * half, bottom[2] + 0.5 * pull + 0.022);
        Curve(left, P(across[0] * 2 * half, across[1] * 2 * half, 0), 0.028);

        Mesh(at, uvs, faces, texture);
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
            for (int k = 0; k < 3; k++) { p[k] = at[f[k]]; t[k] = uvs[f[k]]; }
            Triangle(p, t, tex, null);
        }
    }
    // The trumpet or flute lying flat on two small black pegs that stick out of the wall. The trumpet's go out
    // under its top pipe on each side of the valves and bend up in front of it; the flute rests on top of its.
    public double Middle = HookZ - 0.12;   // height of an instrument lying flat
    public void Flat(string model, string texture, bool flute) {
        double[] black = { 36, 34, 36 };
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>();
        List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        double turn = (East ? 110 : 90) * Math.PI / 180, scale = flute ? 1.5 : 1.6;   // the trumpet is rolled so its valves and loops show
        List<double[]> at = new List<double[]>();
        foreach (double[] v in verts) {
            if (flute) at.Add(P(v[1] * scale, v[2] * scale, v[0] * scale));
            else at.Add(P(v[1] * scale, (v[0] * Math.Sin(turn) - v[2] * Math.Cos(turn)) * scale, -(v[0] * Math.Cos(turn) + v[2] * Math.Sin(turn)) * scale));
        }
        double[] lo = { 9, 9, 9 }, hi = { -9, -9, -9 };
        foreach (double[] v in at) for (int k = 0; k < 3; k++) { lo[k] = Math.Min(lo[k], v[k]); hi[k] = Math.Max(hi[k], v[k]); }
        // The trumpet stands out from the wall, which carries it off center, so it is slid along the wall to the middle of the tile.
        double slide = flute ? 0 : (East ? -14.0 : 9.5) / 64;
        foreach (double[] v in at) { v[0] += slide - (lo[0] + hi[0]) / 2; v[1] += WallY + 0.05 - lo[1]; v[2] += Middle - (lo[2] + hi[2]) / 2; }
        Mesh(at, uvs, faces, texture);
        foreach (double where in flute ? new double[] { 0.33, 0.69 } : new double[] { 0.31, 0.57 }) {
            double x = (lo[0] + hi[0]) / 2 - (hi[0] - lo[0]) * (0.5 - where);   // where the model was just centred
            x += slide - (lo[0] + hi[0]) / 2;
            List<double[]> cut = new List<double[]>();
            foreach (int[] f in faces) for (int e = 0; e < 3; e++) {
                double[] a = at[f[e]], b = at[f[(e + 1) % 3]];
                if ((a[0] - x) * (b[0] - x) > 0 || a[0] == b[0]) continue;
                double q = (x - a[0]) / (b[0] - a[0]);
                cut.Add(P(x, a[1] + q * (b[1] - a[1]), a[2] + q * (b[2] - a[2])));
            }
            double top = -9, under = 9, front = -9;
            foreach (double[] c in cut) top = Math.Max(top, c[2]);
            foreach (double[] c in cut) if (flute || c[2] > top - 0.035) { under = Math.Min(under, c[2]); front = Math.Max(front, c[1]); }
            if (!flute) {   // out under the pipe, then bent up in front of it to cradle it
                double low = under - 0.008;
                Tube(P(x, front - 0.02, low), P(x, front + 0.030, low), 0.010, black);
                Tube(P(x, front + 0.030, low), P(x, front + 0.042, low + 0.018), 0.010, black);
                Tube(P(x, front + 0.042, low + 0.018), P(x, front + 0.036, top + 0.040), 0.010, black);
                continue;
            }
            double z = under - 0.006, tip = front + 0.014;   // short: only the end of the peg shows, past the instrument
            Tube(P(x, front - 0.02, z), P(x, tip, z), 0.010, black);
            Tube(P(x, tip, z - 0.004), P(x, tip, z + 0.014), 0.010, black);
        }
    }

    // The keytar upright on two small charcoal pegs, each tucked under its base and turned up in front. Its top
    // is level with a hanging guitar's.
    public void Keytar(string model, string texture, double slide) {
        double[] charcoal = { 90, 90, 98 };
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>();
        List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        double foot = -9, scale = 1.4;
        foreach (double[] v in verts) foot = Math.Max(foot, v[1]);
        List<double[]> at = new List<double[]>();
        foreach (double[] v in verts) at.Add(P(-v[0] * scale, -v[2] * scale, (foot - v[1]) * scale));
        double[] lo = { 9, 9, 9 }, hi = { -9, -9, -9 };
        foreach (double[] v in at) for (int k = 0; k < 3; k++) { lo[k] = Math.Min(lo[k], v[k]); hi[k] = Math.Max(hi[k], v[k]); }
        double z0 = HookZ + 0.14 - (hi[2] - lo[2]);
        foreach (double[] v in at) { v[0] -= (lo[0] + hi[0]) / 2; v[1] += WallY + 0.05 - lo[1]; v[2] += z0 - lo[2]; }
        double wide = (hi[0] - lo[0]) / 2;
        foreach (double side in new double[] { -0.70, 0.70 }) {
            double px = side * wide, under = 9, front = -9;
            List<double[]> cut = new List<double[]>();
            foreach (int[] f in faces) for (int e = 0; e < 3; e++) {
                double[] a = at[f[e]], b = at[f[(e + 1) % 3]];
                if ((a[0] - px) * (b[0] - px) > 0 || a[0] == b[0]) continue;
                double q = (px - a[0]) / (b[0] - a[0]);
                double cz = a[2] + q * (b[2] - a[2]);
                if (cz < z0 + 0.25) { under = Math.Min(under, cz); cut.Add(P(px, a[1] + q * (b[1] - a[1]), cz)); }
            }
            foreach (double[] c in cut) if (c[2] < under + 0.09) front = Math.Max(front, c[1]);
            double z = under - 0.006, tip = front + 0.018;
            Tube(P(px + slide, WallY, z), P(px + slide, tip, z), 0.010, charcoal);
            Tube(P(px + slide, tip, z - 0.004), P(px + slide, tip, z + 0.052), 0.010, charcoal);
        }
        foreach (double[] v in at) v[0] += slide;
        evenLight = true;
        Mesh(at, uvs, faces, texture);
        evenLight = false;
    }

    static readonly double[] Black = { 36, 34, 36 };
    // The trumpet upright, bell down on a small black bracket. It is turned further on a north wall to show its valves.
    public void TrumpetUp(string model, string texture) {
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>();
        List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        double turn = (East ? 62 : 90) * Math.PI / 180, foot = -9, scale = 1.6, z0 = 1.10;
        foreach (double[] v in verts) foot = Math.Max(foot, v[1]);
        List<double[]> at = new List<double[]>();
        foreach (double[] v in verts)
            at.Add(P(-(v[0] * Math.Cos(turn) + v[2] * Math.Sin(turn)) * scale, -(-v[0] * Math.Sin(turn) + v[2] * Math.Cos(turn)) * scale, (foot - v[1]) * scale));
        double[] mid = Stand(at, z0);
        double x = mid[0], y = mid[1], z = z0 - 0.055;
        Box(P(x - 0.028, WallY, z - 0.032), P(x + 0.028, WallY + 0.012, z + 0.032), Black);
        Tube(P(x, WallY, z), P(x, y, z), 0.013, Black);
        Tube(P(x, y, z - 0.008), P(x, y, z0 + 0.06), 0.015, Black);
        Mesh(at, uvs, faces, texture);
    }
    // The flute upright, its foot in a smaller bracket of the same kind.
    public void FluteUp(string model, string texture) {
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>();
        List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        double foot = -9, scale = 1.5, z0 = 1.00;
        foreach (double[] v in verts) foot = Math.Max(foot, v[1]);
        List<double[]> at = new List<double[]>();
        foreach (double[] v in verts) at.Add(P(v[0] * scale, v[2] * scale, (foot - v[1]) * scale));
        double[] mid = Stand(at, z0);
        double x = mid[0], y = mid[1], z = z0 - 0.028;
        Box(P(x - 0.018, WallY, z - 0.022), P(x + 0.018, WallY + 0.010, z + 0.022), Black);
        Tube(P(x, WallY, z), P(x, y, z), 0.008, Black);
        Tube(P(x, y, z - 0.004), P(x, y, z0 + 0.022), 0.013, Black);
        Mesh(at, uvs, faces, texture);
    }
    // Stands a mesh just off the wall with its lowest point at z0, and returns the middle of that lowest part.
    static double[] Stand(List<double[]> at, double z0) {
        double[] lo = { 9, 9, 9 }, hi = { -9, -9, -9 };
        foreach (double[] v in at) for (int k = 0; k < 3; k++) { lo[k] = Math.Min(lo[k], v[k]); hi[k] = Math.Max(hi[k], v[k]); }
        foreach (double[] v in at) { v[0] -= (lo[0] + hi[0]) / 2; v[1] += WallY + 0.05 - lo[1]; v[2] += z0 - lo[2]; }
        double x = 0, y = 0; int n = 0;
        foreach (double[] v in at) if (v[2] < z0 + 0.02) { x += v[0]; y += v[1]; n++; }
        return new double[] { x / n, y / n };
    }

    // The violin upright on a fork like the guitars', but narrower, with its scroll resting above the prongs.
    public void Violin(string model, string texture, double scale) {
        List<double[]> verts = new List<double[]>(), uvs = new List<double[]>();
        List<int[]> faces = new List<int[]>();
        Load(model, verts, uvs, faces);
        List<double[]> at = new List<double[]>();   // the model shows its back, so it is turned round
        foreach (double[] v in verts) at.Add(P(-v[0] * scale, -v[2] * scale, -v[1] * scale));
        double[] lo = { 9, 9, 9 }, hi = { -9, -9, -9 };
        foreach (double[] v in at) for (int k = 0; k < 3; k++) { lo[k] = Math.Min(lo[k], v[k]); hi[k] = Math.Max(hi[k], v[k]); }
        double back = WallY + 0.045, bottom = HookZ - 0.48;
        foreach (double[] v in at) { v[0] -= (lo[0] + hi[0]) / 2; v[1] += back - lo[1]; v[2] += bottom - lo[2]; }
        double z = bottom + hi[2] - lo[2] - 0.115;   // under the scroll
        Box(P(-0.06, WallY, z - 0.05), P(0.06, WallY + 0.014, z + 0.05), Wood);
        foreach (int side in new[] { -1, 1 }) {
            double px = side * 0.032;
            Tube(P(px, WallY, z), P(px, back + 0.10, z), 0.011, Iron);
            Tube(P(px, back + 0.10, z - 0.011), P(px, back + 0.10, z + 0.06), 0.011, Iron);
        }
        Mesh(at, uvs, faces, texture);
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
            // Crisp edges, like the racks: a pixel is solid when at least half of it is covered, otherwise clear.
            if (n * 2 >= SS*SS) sheet.SetPixel(offsetX + x, offsetY + y, Color.FromArgb(255, (int)(r/n), (int)(g/n), (int)(b/n)));
        }
    }
}
'@

$models   = Join-Path $Game 'media\models_X\weapons'
$textures = Join-Path $Game 'media\textures\weapons'
$Slots = 4
$Spacing = 0.25
$Scale = 1.6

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

# kind: 'hook' or 'board' for the empty frame; slot -1 draws the frame, otherwise the instrument in that slot (slot 0 of 1 for a hook).
function Render-Layer([string]$kind, [bool]$east, [int]$slot, [int]$look) {
    $r = New-Object WallRenderer
    $r.East = $east
    if ($slot -lt 0) { if ($kind -eq 'hook') { $r.Hook() } else { $r.Board($Slots, $Spacing) } }
    else {
        $x = if ($kind -eq 'hook') { 0.0 } else { ($slot - ($Slots - 1) / 2.0) * $Spacing }
        $r.Guitar((Join-Path $models "$($looks[$look][0]).x"), (Join-Path $textures "$($looks[$look][1]).png"), $Scale, $x)
    }
    $bmp = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $r.CopyTo($bmp, 0, 0)
    $bmp
}

if ($Preview) {
    # rows: south, east; columns: three hooks, then boards with different mixes of instruments (-1 = empty slot)
    $cases = @(
        @{ Kind = 'hook';  Mix = @(0) }, @{ Kind = 'hook'; Mix = @(3) }, @{ Kind = 'hook'; Mix = @(7) },
        @{ Kind = 'board'; Mix = @(0, 5, 6, 3) }, @{ Kind = 'board'; Mix = @(2, 1, 4, -1) }, @{ Kind = 'board'; Mix = @(6, 7, 6, 3) }
    )
    $crop = New-Object Drawing.Rectangle 0, 50, 128, 150
    $Z = 3
    $canvas = New-Object Drawing.Bitmap ($crop.Width * $Z * $cases.Count), ($crop.Height * $Z * 2), ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($canvas); $g.Clear([Drawing.Color]::FromArgb(255, 205, 200, 190))
    $g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'
    for ($row = 0; $row -lt 2; $row++) {
        $east = $row -eq 1
        for ($m = 0; $m -lt $cases.Count; $m++) {
            $cell = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $cg = [Drawing.Graphics]::FromImage($cell)
            $base = Render-Layer $cases[$m].Kind $east -1 0; $cg.DrawImage($base, 0, 0); $base.Dispose()
            for ($s = 0; $s -lt $cases[$m].Mix.Count; $s++) {
                if ($cases[$m].Mix[$s] -ge 0) { $l = Render-Layer $cases[$m].Kind $east $s $cases[$m].Mix[$s]; $cg.DrawImage($l, 0, 0); $l.Dispose() }
            }
            $cg.Dispose()
            $dest = New-Object Drawing.Rectangle ($m * $crop.Width * $Z), ($row * $crop.Height * $Z), ($crop.Width * $Z), ($crop.Height * $Z)
            $g.DrawImage($cell, $dest, $crop, 'Pixel'); $cell.Dispose()
        }
    }
    $canvas.Save($Preview, [Drawing.Imaging.ImageFormat]::Png); $g.Dispose()
    "preview: $Preview"
}
if ($Grouped) {
    $tileW = 128; $tileH = 256; $columns = 16; $rows = 11
    $spots = -18, -14, 0, 14, 18     # pixels from the middle of the wall
    $sheet = New-Object Drawing.Bitmap ($tileW * $columns), ($tileH * $rows), ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $sg = [Drawing.Graphics]::FromImage($sheet)

    # Draws one instrument with its holder, in the middle of the tile as far as its own shape puts it.
    function Render-Upright([int]$look, [bool]$east) {
        $flip = ($look -eq 10 -and $east)   # the saxophone on an east wall is the north one turned round
        $r = New-Object WallRenderer
        $r.East = $east -and -not $flip
        $one = { param($kind) (Join-Path $models "1handed\$kind.x"), (Join-Path $textures "1handed\$kind.png") }
        if ($look -lt 8) {
            $r.Hook()
            $r.Guitar((Join-Path $models "$($looks[$look][0]).x"), (Join-Path $textures "$($looks[$look][1]).png"), $Scale, 0.0)
        }
        elseif ($look -eq 8) { $r.Keytar((Join-Path $models '2handed\Keytar.x'), (Join-Path $textures '2handed\Keytar.png'), 0) }
        elseif ($look -eq 9) { $m = & $one 'Violin'; $r.Violin($m[0], $m[1], $Scale) }
        elseif ($look -eq 10) { $m = & $one 'Saxophone'; $r.Sax($m[0], $m[1], $Scale) }
        elseif ($look -eq 11) { $m = & $one 'Trumpet'; $r.TrumpetUp($m[0], $m[1]) }
        else { $m = & $one 'Flute'; $r.FluteUp($m[0], $m[1]) }
        $bmp = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $r.CopyTo($bmp, 0, 0)
        if ($flip) { $bmp.RotateFlip([Drawing.RotateFlipType]::RotateNoneFlipX) }
        $bmp
    }
    . (Join-Path $PSScriptRoot 'hook-place.ps1')   # Put-Along, Get-Top
    $highest = foreach ($f in 0, 1) {
        $r = New-Object WallRenderer
        $r.East = ($f -eq 1)
        $r.Middle = 2.12
        $r.Flat((Join-Path $models "1handed\Trumpet.x"), (Join-Path $textures "1handed\Trumpet.png"), $false)
        $picture = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $r.CopyTo($picture, 0, 0)
        Get-Top $picture ($f -eq 1)
        $picture.Dispose()
    }
    for ($look = 0; $look -lt 13; $look++) {
        foreach ($f in 0, 1) {
            $picture = Render-Upright $look ($f -eq 1)
            for ($spot = 0; $spot -lt 5; $spot++) { Put-Along ($look * 10 + $f * 5 + $spot) $picture ($f -eq 1) $spots[$spot] }
            if ($look -lt 8) {
                $raise = [int][Math]::Round((Get-Top $picture ($f -eq 1)) - $highest[$f])
                Put-Along (140 + $look * 4 + $f * 2) $picture ($f -eq 1) $spots[0] $raise
                Put-Along (141 + $look * 4 + $f * 2) $picture ($f -eq 1) $spots[4] $raise
            }
            $picture.Dispose()
        }
    }
    $n = 130
    foreach ($flat in @('Trumpet', 2.12), @('Flute', 1.72), @('Trumpet', 1.84), @('Flute', 2.01), @('Trumpet', 2.03)) {
        $kind = $flat[0]
        foreach ($f in 0, 1) {
            $r = New-Object WallRenderer
            $r.East = ($f -eq 1)
            $r.Middle = $flat[1]
            $r.Flat((Join-Path $models "1handed\$kind.x"), (Join-Path $textures "1handed\$kind.png"), $kind -eq 'Flute')
            $picture = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $r.CopyTo($picture, 0, 0)
            Put-Along $n $picture ($f -eq 1) 0
            $picture.Dispose()
            $n++
        }
    }
    $sg.Dispose()
    $sheet.Save($Out, [Drawing.Imaging.ImageFormat]::Png); $sheet.Dispose()
    "sheet: $Out"
}
elseif (-not $PreviewOnly) {
    $tileW = 128; $tileH = 256; $columns = 8; $rows = 12
    $sheet = New-Object Drawing.Bitmap ($tileW * $columns), ($tileH * $rows), ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $sg = [Drawing.Graphics]::FromImage($sheet)
    function Put-Tile([int]$n, $layer) { $sg.DrawImage($layer, (($n % $columns) * $tileW), ([int][Math]::Floor($n / $columns) * $tileH)); $layer.Dispose() }
    Put-Tile 0 (Render-Layer 'hook' $false -1 0); Put-Tile 1 (Render-Layer 'hook' $true -1 0)
    Put-Tile 2 (Render-Layer 'board' $false -1 0); Put-Tile 3 (Render-Layer 'board' $true -1 0)
    foreach ($f in 0, 1) {
        for ($look = 0; $look -lt $looks.Count; $look++) { Put-Tile (4 + $f * 8 + $look) (Render-Layer 'hook' ($f -eq 1) 0 $look) }
        for ($slot = 0; $slot -lt $Slots; $slot++) {
            for ($look = 0; $look -lt $looks.Count; $look++) { Put-Tile (20 + $f * 32 + $slot * 8 + $look) (Render-Layer 'board' ($f -eq 1) $slot $look) }
        }
        "layers facing $f done"
    }
    $n = 84
    foreach ($kind in 'Saxophone', 'Violin', 'Trumpet', 'Flute', 'Keytar') {
        $model = Join-Path $models "1handed\$kind.x"; $texture = Join-Path $textures "1handed\$kind.png"
        foreach ($f in 0, 1) {
            # the saxophone on an east wall is the north one turned round, so it shows its bell and keys like it does there
            $flip = ($kind -eq 'Saxophone' -and $f -eq 1)
            $r = New-Object WallRenderer
            $r.East = ($f -eq 1) -and -not $flip
            switch ($kind) {
                'Saxophone' { $r.Sax($model, $texture, $Scale) }
                'Violin' { $r.Violin($model, $texture, $Scale) }
                'Keytar' {
                    # its depth carries it off center, so it is slid along the wall to the middle of the tile
                    $slide = if ($f -eq 1) { -5.5 / 64 } else { 5.5 / 64 }
                    $r.Keytar((Join-Path $models '2handed\Keytar.x'), (Join-Path $textures '2handed\Keytar.png'), $slide)
                }
                default { $r.Flat($model, $texture, $kind -eq 'Flute') }
            }
            $bmp = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $r.CopyTo($bmp, 0, 0)
            if ($flip) { $bmp.RotateFlip([Drawing.RotateFlipType]::RotateNoneFlipX) }
            Put-Tile $n $bmp
            $n++
        }
    }
    $sg.Dispose()
    $sheet.Save($Out, [Drawing.Imaging.ImageFormat]::Png); $sheet.Dispose()
    "sheet: $Out"

    # Icons (32x32): a hook holding a violin, and a board holding four instruments.
    $textureDir = Join-Path (Split-Path -Parent (Split-Path -Parent $Out)) 'DisplayYourInstruments\42\media\textures'
    foreach ($kind in 'hook', 'board') {
        $cell = New-Object Drawing.Bitmap 128, 256, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $cg = [Drawing.Graphics]::FromImage($cell)
        if ($kind -eq 'hook') {
            # the hook holding the violin (tile 86 of the sheet just saved), cropped tight around the picture
            $saved = [Drawing.Bitmap]::FromStream((New-Object IO.MemoryStream (, [IO.File]::ReadAllBytes($Out))))
            $cg.DrawImage($saved, (New-Object Drawing.Rectangle 0, 0, 128, 256), (New-Object Drawing.Rectangle (86 % 8 * 128), ([int][Math]::Floor(86 / 8) * 256), 128, 256), 'Pixel')
            $saved.Dispose()
            $x0 = 128; $y0 = 256; $x1 = -1; $y1 = -1
            for ($y = 0; $y -lt 256; $y++) { for ($x = 0; $x -lt 128; $x++) { if ($cell.GetPixel($x, $y).A -gt 25) { if ($x -lt $x0) { $x0 = $x }; if ($x -gt $x1) { $x1 = $x }; if ($y -lt $y0) { $y0 = $y }; if ($y -gt $y1) { $y1 = $y } } } }
            $side = [Math]::Max($x1 - $x0 + 1, $y1 - $y0 + 1) + 12
            $crop = New-Object Drawing.Rectangle ([int](($x0 + $x1) / 2 - $side / 2)), ([int](($y0 + $y1) / 2 - $side / 2)), $side, $side
        } else {
            $base = Render-Layer $kind $false -1 0; $cg.DrawImage($base, 0, 0); $base.Dispose()
            for ($s = 0; $s -lt 4; $s++) { $l = Render-Layer $kind $false $s @(0, 5, 6, 3)[$s]; $cg.DrawImage($l, 0, 0); $l.Dispose() }
            $crop = New-Object Drawing.Rectangle 0, 70, 128, 128
        }
        $cg.Dispose()
        $icon = New-Object Drawing.Bitmap 32, 32, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $ig = [Drawing.Graphics]::FromImage($icon); $ig.InterpolationMode = 'HighQualityBicubic'
        $ig.DrawImage($cell, (New-Object Drawing.Rectangle 0, 0, 32, 32), $crop, 'Pixel')
        $name = if ($kind -eq 'hook') { 'GuitarWallHook' } else { 'GuitarWallRack' }
        foreach ($prefix in 'Item', 'Container') { $icon.Save((Join-Path $textureDir "${prefix}_$name.png"), [Drawing.Imaging.ImageFormat]::Png) }
        $ig.Dispose(); $icon.Dispose(); $cell.Dispose()
    }
    "icons written"
}
