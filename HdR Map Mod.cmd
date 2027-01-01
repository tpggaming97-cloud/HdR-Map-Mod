@echo off
rem HdR Map Mod - minimapul si harta pe monitorul 2: oglindeste live o zona din fereastra WoW.
rem Minimapul: oglindire de ferestre din Windows (DWM). Harta: citeste de pe ecran linia de pixeli desenata de addonul HdRMapMod.
rem Nu citeste memoria jocului, nu ii trimite taste sau clickuri si nu foloseste internetul.
set "MM2_SELF=%~f0"
start "HdR Map Mod" /min powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -Command "try { $t=[IO.File]::ReadAllText($env:MM2_SELF); $m='//CS'+'START'; Add-Type -IgnoreWarnings -TypeDefinition $t.Substring($t.IndexOf($m)) -ReferencedAssemblies System.Windows.Forms,System.Drawing; [MinimapMonitor2.Program]::Run() } catch { $e=($_ | Out-String); Add-Type -AssemblyName System.Windows.Forms; [void][Windows.Forms.MessageBox]::Show($e,'HdR Map Mod - error') }"
exit /b

//CSSTART
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;

namespace MinimapMonitor2
{
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X, Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct ThumbProps
    {
        public uint Flags;
        public RECT Dest;
        public RECT Source;
        public byte Opacity;
        [MarshalAs(UnmanagedType.Bool)] public bool Visible;
        [MarshalAs(UnmanagedType.Bool)] public bool ClientOnly;
    }

    public static class Native
    {
        public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
        [DllImport("dwmapi.dll")] public static extern int DwmRegisterThumbnail(IntPtr dest, IntPtr src, out IntPtr thumb);
        [DllImport("dwmapi.dll")] public static extern int DwmUnregisterThumbnail(IntPtr thumb);
        [DllImport("dwmapi.dll")] public static extern int DwmUpdateThumbnailProperties(IntPtr thumb, ref ThumbProps props);
        [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
        [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
        [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
        [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
        [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr h);
        [DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr h);
        [DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr h, IntPtr dc);
        [DllImport("gdi32.dll")] public static extern bool BitBlt(IntPtr to, int x, int y, int w, int h, IntPtr from, int fx, int fy, uint rop);
        [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int max);
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
        [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    }

    public static class Program
    {
        public static void Run()
        {
            // Pixeli reali pe fiecare monitor, chiar daca au scalari diferite in Windows.
            try { Native.SetThreadDpiAwarenessContext(new IntPtr(-4)); }
            catch (EntryPointNotFoundException) { Native.SetProcessDPIAware(); }
            // Un singur program odata: a doua pornire il aduce in fata pe primul.
            bool first;
            using (System.Threading.EventWaitHandle wake = new System.Threading.EventWaitHandle(
                false, System.Threading.EventResetMode.AutoReset, "HdRMapMod.Open", out first))
            {
                if (!first) { wake.Set(); return; }
                Application.EnableVisualStyles();
                Application.Run(new MirrorForm(wake));
            }
        }
    }

    public static class Theme
    {
        public static readonly Color Back = Color.FromArgb(0x12, 0x12, 0x14);
        public static readonly Color Card = Color.FromArgb(0x1E, 0x1E, 0x1E);
        public static readonly Color Row = Color.FromArgb(0x27, 0x27, 0x2A);
        public static readonly Color Orange = Color.FromArgb(0xF6, 0xA2, 0x4E);
        public static readonly Color Gold = Color.FromArgb(0xFF, 0xD2, 0x3C);
        public static readonly Color Fire = Color.FromArgb(0xF0, 0x64, 0x14);
        public static readonly Color Blue = Color.FromArgb(0x42, 0xD0, 0xF6);
        public static readonly Color DeepBlue = Color.FromArgb(0x0A, 0x66, 0xB4);
        public static readonly Color Text = Color.FromArgb(0xF2, 0xEE, 0xE4);
        public static readonly Color Muted = Color.FromArgb(0xA6, 0xA6, 0xAC);

        static string family;
        public static Font Make(float px, FontStyle style)
        {
            if (family == null)
            {
                family = "Segoe UI";
                try { using (FontFamily f = new FontFamily("Bahnschrift")) family = f.Name; }
                catch (ArgumentException) { }
            }
            return new Font(family, px, style, GraphicsUnit.Pixel);
        }

        // Forma inclinata a butoanelor din HdR Menu.
        public static GraphicsPath Slant(RectangleF r)
        {
            float k = r.Height * 0.28f;
            GraphicsPath p = new GraphicsPath();
            p.AddPolygon(new PointF[] {
                new PointF(r.Left + k, r.Top), new PointF(r.Right, r.Top),
                new PointF(r.Right - k, r.Bottom), new PointF(r.Left, r.Bottom) });
            return p;
        }

        public static void DrawText(Graphics g, string t, float px, FontStyle st, Color c, RectangleF box, StringAlignment al)
        {
            using (Font f = Make(px, st))
            using (Brush b = new SolidBrush(c))
            using (StringFormat sf = new StringFormat())
            {
                sf.Alignment = al; sf.LineAlignment = StringAlignment.Center;
                g.DrawString(t, f, b, box, sf);
            }
        }
    }

    public class PageButton
    {
        public string Id, Label, Note;
        public RectangleF Box;
        public Color Accent;
        public float Px;
        public PageButton(string id, string label, string note, RectangleF box, Color accent, float px)
        { Id = id; Label = label; Note = note; Box = box; Accent = accent; Px = px; }
    }

    public class ClickedArgs : EventArgs
    {
        public readonly string Id;
        public ClickedArgs(string id) { Id = id; }
    }

    // Pagina initiala si intrebarea de inchidere. Desenate la 1280 x 720 si scalate pe monitor.
    public class MenuView : Control
    {
        const float W = 1280, H = 720;
        bool confirm;
        string note = "";
        PageButton hover;
        readonly List<PageButton> home = new List<PageButton>();
        readonly List<PageButton> ask = new List<PageButton>();
        readonly PageButton autoButton = new PageButton("auto", "", null, new RectangleF(370, 556, 360, 42), Theme.Muted, 18);
        public event EventHandler<ClickedArgs> Clicked;

        public MenuView()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            BackColor = Theme.Back;
            home.Add(new PageButton("minimap", "MINIMAP", "Always live", new RectangleF(240, 390, 390, 130), Theme.Orange, 44));
            home.Add(new PageButton("map", "MAP", "Zones live, dungeons with bosses", new RectangleF(650, 390, 390, 130), Theme.Blue, 44));
            home.Add(autoButton);
            home.Add(new PageButton("close", "CLOSE", null, new RectangleF(750, 556, 160, 42), Theme.Muted, 18));
            ask.Add(new PageButton("yes", "YES", null, new RectangleF(400, 400, 230, 84), Theme.Orange, 34));
            ask.Add(new PageButton("no", "NO", null, new RectangleF(650, 400, 230, 84), Theme.Blue, 34));
        }

        public bool Auto
        {
            set
            {
                autoButton.Label = value ? "AUTO IN DUNGEONS: ON" : "AUTO IN DUNGEONS: OFF";
                autoButton.Accent = value ? Theme.Gold : Theme.Muted;
                Invalidate();
            }
        }

        public bool Confirm
        {
            get { return confirm; }
            set { confirm = value; hover = null; Cursor = Cursors.Default; Invalidate(); }
        }

        public string Note { set { if (note != value) { note = value; Invalidate(); } } }

        float Zoom { get { return Math.Max(0.1f, Math.Min(Width / W, Height / H)); } }

        PageButton Hit(Point p)
        {
            float z = Zoom;
            PointF q = new PointF((p.X - (Width - W * z) / 2) / z, (p.Y - (Height - H * z) / 2) / z);
            foreach (PageButton b in confirm ? ask : home) if (b.Box.Contains(q)) return b;
            return null;
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            PageButton b = Hit(e.Location);
            if (b == hover) return;
            hover = b;
            Cursor = b == null ? Cursors.Default : Cursors.Hand;
            Invalidate();
        }

        protected override void OnMouseLeave(EventArgs e)
        {
            base.OnMouseLeave(e);
            hover = null; Invalidate();
        }

        protected override void OnMouseClick(MouseEventArgs e)
        {
            base.OnMouseClick(e);
            PageButton b = e.Button == MouseButtons.Left ? Hit(e.Location) : null;
            if (b != null && Clicked != null) Clicked(this, new ClickedArgs(b.Id));
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            float z = Zoom;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = TextRenderingHint.AntiAlias;
            g.TranslateTransform((Width - W * z) / 2, (Height - H * z) / 2);
            g.ScaleTransform(z, z);

            RectangleF card = new RectangleF(140, 40, 1000, 640);
            using (Brush b = new SolidBrush(Theme.Card)) g.FillRectangle(b, card);
            using (Pen p = new Pen(Color.FromArgb(58, 58, 62), 1)) g.DrawRectangle(p, card.X, card.Y, card.Width, card.Height);

            DrawLogo(g);
            RectangleF line = new RectangleF(card.X, 226, card.Width, 3);
            using (LinearGradientBrush b = new LinearGradientBrush(line, Theme.Orange, Theme.Blue, 0f)) g.FillRectangle(b, line);

            if (confirm)
                Theme.DrawText(g, "Do you want to close the app?", 42, FontStyle.Bold, Theme.Text, new RectangleF(160, 280, 960, 80), StringAlignment.Center);
            else
            {
                Theme.DrawText(g, "Welcome", 58, FontStyle.Bold, Theme.Text, new RectangleF(160, 244, 960, 80), StringAlignment.Center);
                Theme.DrawText(g, "Choose what to show on this monitor", 23, FontStyle.Regular, Theme.Muted, new RectangleF(160, 326, 960, 40), StringAlignment.Center);
            }
            foreach (PageButton b in confirm ? ask : home) DrawButton(g, b, b == hover);

            string foot = confirm ? "Y / Enter = Yes     N / Esc = No"
                : (note.Length > 0 ? note.Replace("\n", " ") : "1 = Minimap     2 = Map     A = auto     M = other monitor     Esc = close");
            Theme.DrawText(g, foot, 17, FontStyle.Regular, !confirm && note.Length > 0 ? Theme.Orange : Theme.Muted,
                new RectangleF(160, 622, 960, 40), StringAlignment.Center);
        }

        void DrawLogo(Graphics g)
        {
            using (FontFamily ff = new FontFamily("Segoe UI"))
            using (GraphicsPath p = new GraphicsPath())
            {
                p.AddString("HdR", ff, (int)(FontStyle.Bold | FontStyle.Italic), 120, new PointF(0, 0), StringFormat.GenericTypographic);
                RectangleF b = p.GetBounds();
                using (Matrix m = new Matrix())
                {
                    m.Translate(640 - b.X - b.Width / 2, 62 - b.Y);
                    p.Transform(m);
                }
                b = p.GetBounds();
                using (Pen o = new Pen(Theme.DeepBlue, 14)) { o.LineJoin = LineJoin.Round; g.DrawPath(o, p); }
                using (Pen o = new Pen(Color.FromArgb(10, 10, 14), 7)) { o.LineJoin = LineJoin.Round; g.DrawPath(o, p); }
                using (LinearGradientBrush f = new LinearGradientBrush(RectangleF.Inflate(b, 2, 2), Theme.Gold, Theme.Fire, 90f)) g.FillPath(f, p);
            }
            Theme.DrawText(g, "M A P   M O D", 24, FontStyle.Bold, Theme.Orange, new RectangleF(160, 172, 960, 40), StringAlignment.Center);
        }

        static void DrawButton(Graphics g, PageButton b, bool hot)
        {
            using (GraphicsPath p = Theme.Slant(b.Box))
            using (Brush back = new SolidBrush(Theme.Row))
            using (Brush tint = new SolidBrush(Color.FromArgb(hot ? 80 : 26, b.Accent)))
            using (Pen edge = new Pen(b.Accent, hot ? 3f : 2f))
            {
                g.FillPath(back, p); g.FillPath(tint, p); g.DrawPath(edge, p);
            }
            RectangleF t = b.Box;
            if (b.Note != null)
            {
                t = new RectangleF(b.Box.X, b.Box.Y + 14, b.Box.Width, 66);
                Theme.DrawText(g, b.Note, 15, FontStyle.Regular, Theme.Muted,
                    new RectangleF(b.Box.X + 20, b.Box.Y + 80, b.Box.Width - 40, 32), StringAlignment.Center);
            }
            Theme.DrawText(g, b.Label, b.Px, FontStyle.Bold, hot ? Color.White : Theme.Text, t, StringAlignment.Center);
        }
    }

    // Strat semitransparent folosit doar cand alegi minimapul.
    public class SelectForm : Form
    {
        public Point Center;
        public int Radius;
        public bool Dragging;
        public event EventHandler Done;
        public event EventHandler Cancelled;

        public SelectForm()
        {
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            ShowInTaskbar = false;
            BackColor = Color.Black;
            Opacity = 0.5;
            Cursor = Cursors.Cross;
            DoubleBuffered = true;
            KeyPreview = true;
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            if (e.Button != MouseButtons.Left) return;
            Center = e.Location; Radius = 0; Dragging = true; Invalidate();
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            if (!Dragging) return;
            double dx = e.X - Center.X, dy = e.Y - Center.Y;
            Radius = (int)Math.Round(Math.Sqrt(dx * dx + dy * dy));
            Invalidate();
        }

        protected override void OnMouseUp(MouseEventArgs e)
        {
            if (!Dragging) return;
            Dragging = false;
            if (Radius >= 8 && Done != null) Done(this, EventArgs.Empty);
            else Invalidate();
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Escape && Cancelled != null) Cancelled(this, EventArgs.Empty);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            using (Font f = Theme.Make(34, FontStyle.Bold))
            using (StringFormat sf = new StringFormat())
            {
                sf.Alignment = StringAlignment.Center;
                sf.LineAlignment = StringAlignment.Center;
                g.DrawString("Click the CENTER of the minimap and drag to its edge\n(Esc = back)",
                    f, Brushes.White, ClientRectangle, sf);
            }
            if (Radius > 0)
            {
                Rectangle r = new Rectangle(Center.X - Radius, Center.Y - Radius, Radius * 2, Radius * 2);
                using (Pen p = new Pen(Theme.Orange, 4)) { g.DrawEllipse(p, r); g.DrawRectangle(p, r); }
            }
        }
    }

    // Ce trimite addonul prin linia de pixeli din coltul stanga-sus al jocului.
    public class Link
    {
        public const int Block = 3, Blocks = 130;
        public bool HasPos, InInstance, Capture, HasFacing, ShownInstance, Big, Stale;
        public int Map, Page, Shown, ShownPage, Seq;
        public int Scan = -1;         // procente, cat timp se salveaza toate dungeon-urile
        public double X, Y, Facing;   // X, Y: 0..1; Facing: grade, spre stanga fata de nord
        public Rectangle Rect;
        public Rectangle LiveRect;           // harta live a altui addon (DungeonJournal), pe ecranul jocului
        public int[] Class = new int[4];     // grupul: 0 = nu se vede, altfel ID-ul clasei
        public double[] PX = new double[4], PY = new double[4];
        int[] w; int pos;

        int Get(int n)
        {
            int v = 0;
            for (int i = 0; i < n; i++, pos++) v = v * 2 + ((w[pos / 16] >> (15 - pos % 16)) & 1);
            return v;
        }

        public static string KeyOf(bool instance, int map, int page) { return instance ? "i" + map + "-" + page : "m" + map; }
        public string ShownKey { get { return KeyOf(ShownInstance, Shown, ShownPage); } }

        public static Link Read(Bitmap b)
        {
            int[] w = new int[24];
            // Primele doua blocuri arata cum se vad "stins" si "aprins" pe ecranul asta; linia e aproape neagra.
            Color lo = b.GetPixel(1, 0), hi = b.GetPixel(Block + 1, 0);
            if (hi.R - lo.R < 6 || hi.G - lo.G < 6 || hi.B - lo.B < 6) return null;
            for (int i = 0; i < 384; i++)
            {
                Color c = b.GetPixel((i / 3 + 2) * Block + 1, 0);
                int v = i % 3 == 0 ? 2 * c.R - lo.R - hi.R : (i % 3 == 1 ? 2 * c.G - lo.G - hi.G : 2 * c.B - lo.B - hi.B);
                if (v >= 0) w[i / 16] |= 1 << (15 - i % 16);
            }
            int sum = 7;
            for (int i = 0; i < 23; i++) sum = (sum * 31 + w[i]) & 0xFFFF;
            if (sum != w[23]) return null;
            Link l = new Link(); l.w = w;
            if (l.Get(12) != 0xA5C || l.Get(4) != 5) return null;
            int f = l.Get(8);
            l.HasPos = (f & 1) != 0; l.InInstance = (f & 2) != 0; l.Capture = (f & 4) != 0; l.HasFacing = (f & 8) != 0;
            l.ShownInstance = (f & 32) != 0; l.Big = (f & 128) != 0;
            l.Map = l.Get(16); l.Page = l.Get(5); l.X = l.Get(16) / 65535.0; l.Y = l.Get(16) / 65535.0;
            int turn = l.Get(10); l.Facing = turn * 360.0 / 1024;
            if ((f & 64) != 0) { l.Scan = turn; l.HasFacing = false; }
            else if (l.Page == 31 && turn == 1) l.Stale = true;
            l.Shown = l.Get(16); l.ShownPage = l.Get(5);
            int x = l.Get(13), y = l.Get(13), ww = l.Get(13), hh = l.Get(13);
            l.Rect = new Rectangle(x, y, ww, hh); l.Seq = l.Get(8);
            for (int i = 0; i < 4; i++) { l.Class[i] = l.Get(4); l.PX[i] = l.Get(16) / 65535.0; l.PY[i] = l.Get(16) / 65535.0; }
            int lx = l.Get(13), ly = l.Get(13), lw = l.Get(13), lh = l.Get(13);
            l.LiveRect = new Rectangle(lx, ly, lw, lh);
            return l;
        }
    }

    public enum Mode { Menu, Minimap, Map }

    public class MirrorForm : Form
    {
        IntPtr src = IntPtr.Zero;
        IntPtr thumb = IntPtr.Zero;
        readonly Timer timer = new Timer();
        SelectForm select;
        bool placed, help = true, haveRegion;
        int screenIndex = -1;
        // Zona, raportata la inaltimea jocului si ancorata in dreapta sus, ca interfata WoW.
        double fromRight, fromTop, side;
        string status = "";
        Mode mode = Mode.Menu;
        readonly MenuView menu = new MenuView();
        readonly Timer live = new Timer();
        Link link;                 // ultimul semnal bun de la addon
        DateTime linkTime = DateTime.MinValue;
        bool linked;
        int copiedSeq = -1, pendingSeq = -1;
        Bitmap pending; DateTime pendingTime; string pendingKey;
        string mapKey = "";
        int viewPage;              // etajul ales cu PageUp / PageDown; 0 = cel trimis de addon
        Bitmap mapImage, mapFit;   // harta salvata si varianta la marimea monitorului
        double zoom = 1, ax, ay, facing;
        bool arrow;
        bool faded;                // pozitia DungeonJournal e veche: punct semitransparent
        DateTime freshTime = DateTime.MinValue;
        readonly double[] mateX = new double[4], mateY = new double[4];
        readonly bool[] mate = new bool[4];
        // Culorile claselor din WoW, dupa ID.
        static readonly int[] ClassRgb = { 0xFFFFFF, 0xC69B6D, 0xF48CBA, 0xAAD372, 0xFFF468, 0xFFFFFF, 0xC41E3A, 0x0070DD,
            0x3FC7EB, 0x8788EE, 0x00FF98, 0xFF7C0A, 0xA330C9, 0x33937F, 0xFFFFFF, 0xFFFFFF };
        // Fereastra hartii: tot monitorul sau o zona din el (fractii din monitor).
        bool mapFull = true, sizing;
        double winX, winY, winW, winH;
        Size lastClient = Size.Empty;
        readonly string cfg = Path.Combine(Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "MinimapMonitor2"), "config.txt");
        string MapDir { get { return Path.Combine(Path.GetDirectoryName(cfg), "maps"); } }
        // In dungeon minimapul sta langa harta; in rest harta ia tot monitorul.
        bool Inside { get { return mode == Mode.Map && link != null && link.InInstance; } }
        // Pagina 31: poza hartii DungeonJournal, cu punctul lui live. Se poarta ca o harta de zona.
        bool Journal { get { return Inside && link.Page == 31; } }
        bool Dungeon { get { return Inside && link.Page != 31; } }
        // DungeonJournal isi arata harta live in joc: o oglindim pe toata fereastra.
        bool Live { get { return Inside && linked && (link.Big || mapImage == null) && link.LiveRect.Width >= 60 && link.LiveRect.Height >= 60; } }
        bool Mirror { get { return mode == Mode.Minimap || Dungeon; } }

        // Modul automat: ascuns langa ceas, apare in dungeon si se ascunde la iesire.
        readonly System.Threading.EventWaitHandle wake;
        readonly NotifyIcon tray = new NotifyIcon();
        readonly ToolStripMenuItem autoItem = new ToolStripMenuItem("Auto in dungeons");
        bool auto, inDungeon, allowShow = true, quiet, begun;
        int autoCount;
        bool scanOpened, scanWasHidden;      // harta deschisa singura cat addonul salveaza dungeon-urile
        DateTime nextSearch = DateTime.MinValue;
        DateTime heard = DateTime.MinValue;
        IntPtr iconHandle = IntPtr.Zero;

        public MirrorForm(System.Threading.EventWaitHandle wakeUp)
        {
            wake = wakeUp;
            Text = "HdR Map Mod";
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            BackColor = Theme.Back;
            DoubleBuffered = true;
            KeyPreview = true;
            MinimumSize = new Size(240, 160);
            LoadConfig();
            BuildMenu();
            BuildTray();
            allowShow = !auto;
            timer.Interval = 250;
            timer.Tick += delegate { Tick(); };
            live.Interval = 500;
            live.Tick += delegate { LiveTick(); };
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            Begin();
        }

        // Cu modul automat pornit, programul incepe ascuns.
        protected override void SetVisibleCore(bool value)
        {
            if (value && !allowShow)
            {
                if (!IsHandleCreated) CreateHandle();
                BeginInvoke(new MethodInvoker(Begin));
                value = false;
            }
            base.SetVisibleCore(value);
        }

        // In dungeon fereastra apare fara sa ia mouse-ul sau tastele de la joc.
        protected override bool ShowWithoutActivation { get { return quiet; } }

        void Begin()
        {
            if (begun) return;
            begun = true;
            tray.Visible = true;
            Tick();
            if (!placed) PlaceOn(PickScreen());
            timer.Start();
            live.Start();
            if (auto) TrayTip();
        }

        void BuildTray()
        {
            using (Bitmap b = new Bitmap(32, 32))
            {
                using (Graphics g = Graphics.FromImage(b))
                using (Brush back = new SolidBrush(Theme.DeepBlue))
                using (Brush dot = new SolidBrush(Theme.Orange))
                {
                    g.SmoothingMode = SmoothingMode.AntiAlias;
                    g.FillEllipse(back, 1, 1, 30, 30);
                    g.FillPolygon(dot, new PointF[] { new PointF(16, 5), new PointF(24, 25), new PointF(16, 20), new PointF(8, 25) });
                }
                IntPtr h = b.GetHicon();
                using (Icon t = Icon.FromHandle(h)) tray.Icon = (Icon)t.Clone();
                Icon = tray.Icon;
                // Clone pastreaza aceeasi imagine, deci handle-ul ramane pana la inchidere.
                iconHandle = h;
            }
            tray.Text = "HdR Map Mod";
            ContextMenuStrip m = new ContextMenuStrip();
            m.Items.Add("Open", null, delegate { OpenByHand(); });
            autoItem.Click += delegate { SetAuto(!auto); };
            m.Items.Add(autoItem);
            m.Items.Add("Exit", null, delegate { Close(); });
            tray.ContextMenuStrip = m;
            tray.DoubleClick += delegate { OpenByHand(); };
            autoItem.Checked = auto;
            menu.Auto = auto;
        }

        void TrayTip()
        {
            tray.ShowBalloonTip(4000, "HdR Map Mod", "Waiting for a dungeon. Double-click this icon to open.", ToolTipIcon.None);
        }

        void OpenByHand()
        {
            allowShow = true;
            Show();
            Activate();
        }

        void HideAway()
        {
            SetMode(Mode.Menu);
            Hide();
        }

        void SetAuto(bool on)
        {
            auto = on;
            autoItem.Checked = on;
            menu.Auto = on;
            inDungeon = false; autoCount = 0;
            SaveConfig();
            if (on) { HideAway(); TrayTip(); }
            else OpenByHand();
        }

        // Doua citiri la fel, ca o citire ratata sa nu inchida harta.
        void AutoStep(Link l)
        {
            if (!auto) return;
            if (l != null) heard = DateTime.UtcNow;
            else if (inDungeon && (DateTime.UtcNow - heard).TotalSeconds > 15)
            {
                // Addonul doarme afara: fara semnal mult timp inseamna ca am iesit.
                inDungeon = false;
                HideAway();
            }
            if (l == null || l.Scan >= 0) return;
            if (l.InInstance == inDungeon) { autoCount = 0; return; }
            if (++autoCount < 2) return;
            autoCount = 0;
            inDungeon = l.InInstance;
            if (!inDungeon) { HideAway(); return; }
            if (!AwayFromGame())
            {
                tray.ShowBalloonTip(5000, "HdR Map Mod", "No second monitor found, so the map stays hidden. Double-click this icon to open it anyway.", ToolTipIcon.None);
                return;
            }
            ShowQuiet();
        }

        // Singura, harta nu are voie sa acopere jocul: alt monitor sau deloc.
        bool AwayFromGame()
        {
            if (!mapFull || src == IntPtr.Zero) return true;
            Screen[] all = Screen.AllScreens;
            string game = Screen.FromHandle(src).DeviceName;
            if (all[PickScreen()].DeviceName != game) return true;
            for (int i = 0; i < all.Length; i++) if (all[i].DeviceName != game) { screenIndex = i; return true; }
            return false;
        }

        // Harta apare deasupra, fara sa ia mouse-ul sau tastele de la joc.
        void ShowQuiet()
        {
            quiet = true;
            try
            {
                SetMode(Mode.Map);
                allowShow = true;
                Show();
                // Deasupra celorlalte ferestre de pe monitorul 2, dar fara sa devina activa.
                Native.SetWindowPos(Handle, new IntPtr(-1), 0, 0, 0, 0, 0x13);
                Native.SetWindowPos(Handle, new IntPtr(-2), 0, 0, 0, 0, 0x13);
                UpdateThumb();
            }
            finally { quiet = false; }
        }

        void BuildMenu()
        {
            menu.Dock = DockStyle.Fill;
            menu.Clicked += delegate(object sender, ClickedArgs e)
            {
                if (e.Id == "minimap") SetMode(Mode.Minimap);
                else if (e.Id == "map") SetMode(Mode.Map);
                else if (e.Id == "auto") SetAuto(!auto);
                else if (e.Id == "close") menu.Confirm = true;
                else if (e.Id == "yes") Close();
                else menu.Confirm = false;
            };
            Controls.Add(menu);
        }

        void SetMode(Mode m)
        {
            EndSelect();
            mode = m;
            // Doar harta are nevoie de pozitie fluida; in rest ajunge o privire de doua ori pe secunda.
            live.Interval = m == Mode.Map ? 30 : 500;
            menu.Confirm = false;
            menu.Visible = m == Mode.Menu;
            if (m != Mode.Menu && !quiet) Focus();
            if (placed) PlaceOn(PickScreen());
            Tick();
            UpdateThumb();
            Invalidate();
        }

        void Tick()
        {
            if (wake.WaitOne(0)) OpenByHand();
            if (src != IntPtr.Zero && !Native.IsWindow(src))
            {
                Detach();
                if (auto && inDungeon) { inDungeon = false; HideAway(); }
            }
            if (src == IntPtr.Zero)
            {
                // Cautarea trece prin toate ferestrele din Windows: o data la doua secunde ajunge.
                if (DateTime.UtcNow < nextSearch) return;
                nextSearch = DateTime.UtcNow.AddSeconds(2);
                IntPtr found = FindGame(Handle);
                if (found == IntPtr.Zero) { SetStatus("Waiting for WoW to start..."); return; }
                int hr = Native.DwmRegisterThumbnail(Handle, found, out thumb);
                if (hr != 0) { thumb = IntPtr.Zero; SetStatus("Windows refused to mirror the game (0x" + hr.ToString("X8") + ")"); return; }
                src = found;
                lastClient = Size.Empty;
                PlaceOn(PickScreen());
            }
            if (Native.IsIconic(src)) { SetStatus("WoW is minimized."); return; }
            SetStatus("");
            Size c = GameSize();
            if (c.Width < 100 || c.Height < 100) return;
            if (mode == Mode.Minimap && !haveRegion && select == null) StartSelect();
            if (c != lastClient) { lastClient = c; UpdateThumb(); }
        }

        // Copiaza de pe ecran o zona din fereastra jocului.
        Bitmap Grab(Rectangle m)
        {
            if (m.Width < 1 || m.Height < 1) return null;
            POINT o; o.X = 0; o.Y = 0;
            if (!Native.ClientToScreen(src, ref o)) return null;
            Bitmap b = new Bitmap(m.Width, m.Height, PixelFormat.Format32bppRgb);
            // Copiere simpla (SRCCOPY). Fara CAPTUREBLT, care face cursorul sa clipeasca.
            bool ok = false;
            IntPtr screen = Native.GetDC(IntPtr.Zero);
            using (Graphics g = Graphics.FromImage(b))
            {
                IntPtr dc = g.GetHdc();
                try { ok = Native.BitBlt(dc, 0, 0, m.Width, m.Height, screen, o.X + m.X, o.Y + m.Y, 0x00CC0020); }
                finally { g.ReleaseHdc(dc); }
            }
            Native.ReleaseDC(IntPtr.Zero, screen);
            if (ok) return b;
            b.Dispose();
            return null;
        }

        void LiveTick()
        {
            if (src == IntPtr.Zero || Native.IsIconic(src)) return;
            if (mode != Mode.Map)
            {
                Link peek = PeekLink();
                if (peek != null && peek.Scan < 0) scanOpened = false;
                if (peek != null && peek.Scan >= 0 && !scanOpened && select == null && AwayFromGame())
                {
                    // /hdrmap scan: hartile se salveaza doar cu harta deschisa, deci o deschidem noi.
                    scanOpened = true; scanWasHidden = !Visible;
                    linkTime = DateTime.UtcNow;
                    ShowQuiet();
                    return;
                }
                AutoStep(peek);
                return;
            }
            Link seen = ReadLink();
            AutoStep(seen);
            if (mode != Mode.Map) return;
            bool now = (DateTime.UtcNow - linkTime).TotalSeconds < 3;
            if (scanOpened && (!now || (seen != null && seen.Scan < 0)))
            {
                scanOpened = false;
                if (scanWasHidden) HideAway(); else SetMode(Mode.Menu);
                return;
            }
            if (now != linked) { linked = now; UpdateThumb(); Invalidate(); }
            if (link != null && link.HasPos && !Dungeon) MoveArrow();
            if (link != null) MoveMates();
            if (link != null && linked && link.HasPos && !link.Stale) freshTime = DateTime.UtcNow;
            bool old = Journal && (DateTime.UtcNow - freshTime).TotalMilliseconds > 400;
            if (old != faded) { faded = old; Invalidate(); }
        }

        Link PeekLink()
        {
            using (Bitmap b = Grab(new Rectangle(0, 0, Link.Block * Link.Blocks, 1)))
                return b == null ? null : Link.Read(b);
        }

        Link ReadLink()
        {
            Link l = PeekLink();
            if (l == null) return null;
            bool wasDungeon = Dungeon, wasLive = Live;
            Link old = link;
            link = l; linkTime = DateTime.UtcNow;
            if (old == null || old.InInstance != l.InInstance || old.Map != l.Map || old.Page != l.Page) viewPage = 0;
            string key = Link.KeyOf(l.InInstance, l.Map, viewPage > 0 ? viewPage : l.Page);
            if (l.Map != 0 && key != mapKey) { mapKey = key; arrow = false; Array.Clear(mate, 0, 4); LoadMapImage(); }
            if (old == null || old.Scan != l.Scan || (l.InInstance && (old.HasPos != l.HasPos || old.X != l.X || old.Y != l.Y))) Invalidate();
            if (old == null || old.LiveRect != l.LiveRect) { DropFit(); UpdateThumb(); Invalidate(); }
            if (Dungeon != wasDungeon || Live != wasLive) { DropFit(); UpdateThumb(); Invalidate(); }
            CopyMap(l);
            return l;
        }

        // Harta deschisa in joc e copiata o data, apoi salvata doar daca era inca deschisa dupa copiere.
        void CopyMap(Link l)
        {
            if (!l.Capture) { DropPending(); copiedSeq = -1; return; }
            if (pending != null && pendingSeq == l.Seq)
            {
                if ((DateTime.UtcNow - pendingTime).TotalMilliseconds < 150) return;
                Bitmap done = pending; pending = null;
                copiedSeq = l.Seq;
                try
                {
                    Directory.CreateDirectory(MapDir);
                    done.Save(Path.Combine(MapDir, pendingKey + ".png"), ImageFormat.Png);
                }
                catch (Exception) { }
                if (pendingKey == mapKey) SetMapImage(done); else done.Dispose();
                return;
            }
            if (l.Seq == copiedSeq) return;
            Rectangle m = l.Rect;
            m.Intersect(new Rectangle(Point.Empty, GameSize()));
            if (m.Width < 100 || m.Height < 100) return;
            DropPending();
            pending = Grab(m);
            pendingSeq = l.Seq; pendingTime = DateTime.UtcNow;
            pendingKey = l.ShownKey;
        }

        void FlipPage(int by)
        {
            if (!Dungeon) return;
            int page = (viewPage > 0 ? viewPage : link.Page) + by;
            if (page < 1 || !File.Exists(Path.Combine(MapDir, Link.KeyOf(true, link.Map, page) + ".png"))) return;
            viewPage = page;
            mapKey = Link.KeyOf(true, link.Map, page);
            LoadMapImage();
        }

        void DropPending() { if (pending != null) { pending.Dispose(); pending = null; } }
        void DropFit() { if (mapFit != null) { mapFit.Dispose(); mapFit = null; } }

        void SetMapImage(Bitmap b)
        {
            if (mapImage != null) mapImage.Dispose();
            mapImage = b;
            DropFit();
            UpdateThumb();
            Invalidate();
        }

        void LoadMapImage()
        {
            Bitmap b = null;
            try
            {
                string f = Path.Combine(MapDir, mapKey + ".png");
                if (File.Exists(f)) using (Bitmap t = new Bitmap(f)) b = new Bitmap(t);
            }
            catch (Exception) { b = null; }
            SetMapImage(b);
        }

        // Sageata aluneca spre pozitia noua, ca sa nu sara.
        void MoveArrow()
        {
            double dx = link.X - ax, dy = link.Y - ay;
            double turn = ((link.Facing - facing) % 360 + 540) % 360 - 180;
            if (!arrow || Math.Abs(dx) + Math.Abs(dy) > 0.05) { ax = link.X; ay = link.Y; facing = link.Facing; arrow = true; Invalidate(); return; }
            if (Math.Abs(dx) + Math.Abs(dy) < 0.00005 && Math.Abs(turn) < 0.5) return;
            // DungeonJournal isi netezeste singur punctul; in rest o netezire scurta.
            double k = Journal ? 1 : 0.5;
            ax += dx * k; ay += dy * k; facing += turn * 0.5;
            Invalidate();
        }

        // Grupul: la fel ca sageata, aluneca spre pozitia noua.
        void MoveMates()
        {
            bool changed = false;
            for (int i = 0; i < 4; i++)
            {
                bool on = link.Class[i] != 0;
                if (on)
                {
                    double dx = link.PX[i] - mateX[i], dy = link.PY[i] - mateY[i], far = Math.Abs(dx) + Math.Abs(dy);
                    if (!mate[i] || far > 0.05) { mateX[i] = link.PX[i]; mateY[i] = link.PY[i]; if (far > 0) changed = true; }
                    else if (far > 0.00005) { mateX[i] += dx * 0.3; mateY[i] += dy * 0.3; changed = true; }
                }
                if (on != mate[i]) { mate[i] = on; changed = true; }
            }
            if (changed) Invalidate();
        }

        void DrawMates(Graphics g, double left, double top, double w, double h, float spread, float r)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            for (int i = 0; i < 4; i++)
            {
                if (!mate[i]) continue;
                double turn = Math.PI * (i + 0.5) / 2;
                float x = (float)(left + mateX[i] * w + spread * Math.Cos(turn)), y = (float)(top + mateY[i] * h - spread * Math.Sin(turn));
                Color c = Color.FromArgb(255, Color.FromArgb(ClassRgb[link.Class[i] & 15]));
                using (Brush b = new SolidBrush(c)) g.FillEllipse(b, x - r, y - r, r * 2, r * 2);
                using (Pen p = new Pen(Color.Black, 2)) g.DrawEllipse(p, x - r, y - r, r * 2, r * 2);
            }
        }

        Rectangle MapArea()
        {
            if (!Dungeon || !haveRegion) return ClientRectangle;
            Rectangle a = MiniArea();
            return new Rectangle(0, 0, a.Left, ClientSize.Height);
        }

        // Unde sta minimapul pe monitor.
        Rectangle MiniArea()
        {
            if (!Dungeon) return ClientRectangle;
            int side = Math.Min(ClientSize.Height, ClientSize.Width * 3 / 10);
            return new Rectangle(ClientSize.Width - side, (ClientSize.Height - side) / 2, side, side);
        }

        static Rectangle FitIn(Rectangle area, Size s)
        {
            double k = Math.Min((double)area.Width / s.Width, (double)area.Height / s.Height);
            int w = Math.Max(1, (int)Math.Round(s.Width * k)), h = Math.Max(1, (int)Math.Round(s.Height * k));
            return new Rectangle(area.X + (area.Width - w) / 2, area.Y + (area.Height - h) / 2, w, h);
        }

        void DrawMap(Graphics g)
        {
            if (Live) return;   // oglinda acopera harta noastra
            Rectangle area = MapArea();
            bool scanning = linked && link != null && link.Scan >= 0;
            if (mapImage == null || scanning)
            {
                string m = scanning ? "Saving dungeon maps: " + link.Scan + "%\nDo not cover the game window."
                    : !linked ? "The addon sleeps outside dungeons.\n/hdrmap world turns on live zone maps."
                    : Journal ? "Open the map (M) once here.\nIt will stay on this monitor, with you on it."
                    : (Dungeon ? "This dungeon map is not saved yet.\nOpen the map (M) here,\nor type /hdrmap scan once in a city."
                               : "Open the map (M) once in this zone.\nIt will stay here, with you on it.");
                g.TextRenderingHint = TextRenderingHint.AntiAlias;
                Theme.DrawText(g, m, Math.Max(13f, Math.Min(34f, area.Width / 24f)), FontStyle.Bold, Theme.Orange, area, StringAlignment.Center);
                return;
            }
            Rectangle fit = FitIn(area, mapImage.Size);
            double z = Dungeon ? 1 : zoom, w = fit.Width * z, h = fit.Height * z;
            double left = Origin(area.X, area.Width, w, ax), top = Origin(area.Y, area.Height, h, ay);
            if (z == 1 && !sizing)
            {
                if (mapFit == null || mapFit.Size != fit.Size)
                {
                    DropFit();
                    mapFit = new Bitmap(fit.Width, fit.Height, PixelFormat.Format32bppPArgb);
                    using (Graphics q = Graphics.FromImage(mapFit))
                    {
                        q.InterpolationMode = InterpolationMode.HighQualityBicubic;
                        q.PixelOffsetMode = PixelOffsetMode.HighQuality;
                        q.DrawImage(mapImage, new Rectangle(Point.Empty, fit.Size));
                    }
                }
                g.DrawImage(mapFit, fit);
            }
            else
            {
                double k = mapImage.Width / w;
                RectangleF to = RectangleF.Intersect(new RectangleF((float)left, (float)top, (float)w, (float)h), area);
                RectangleF from = new RectangleF((float)((to.X - left) * k), (float)((to.Y - top) * k), (float)(to.Width * k), (float)(to.Height * k));
                g.InterpolationMode = InterpolationMode.Bilinear;
                g.DrawImage(mapImage, to, from, GraphicsUnit.Pixel);
            }
            if (Dungeon)
            {
                // In dungeon jocul da doar numele camerei: cerc in mijlocul ei, nu pozitie exacta.
                if (viewPage > 0 && viewPage != link.Page) return;
                float dot = Math.Max(6f, (float)h / 90f);
                if (!link.HasPos) { DrawMates(g, left, top, w, h, Math.Max(16f, (float)h / 28f), dot); return; }
                float cx = (float)(left + link.X * w), cy = (float)(top + link.Y * h), rad = Math.Max(16f, (float)h / 28f);
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.TextRenderingHint = TextRenderingHint.AntiAlias;
                using (Brush glow = new SolidBrush(Color.FromArgb(90, Theme.Blue))) g.FillEllipse(glow, cx - rad, cy - rad, rad * 2, rad * 2);
                using (Pen ring = new Pen(Theme.Blue, 3)) g.DrawEllipse(ring, cx - rad, cy - rad, rad * 2, rad * 2);
                Theme.DrawText(g, "YOU", rad * 0.7f, FontStyle.Bold, Color.White, new RectangleF(cx - rad * 2, cy - rad, rad * 4, rad * 2), StringAlignment.Center);
                DrawMates(g, left, top, w, h, rad, dot);
                return;
            }
            DrawMates(g, left, top, w, h, 0, 9f * Math.Max(0.6f, ClientSize.Height / 1080f));
            if (!arrow) return;
            GraphicsState st = g.Save();
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TranslateTransform((float)(left + ax * w), (float)(top + ay * h));
            float u = Math.Max(0.6f, ClientSize.Height / 1080f);
            g.ScaleTransform(u, u);
            using (Brush glow = new SolidBrush(Color.FromArgb(faded ? 20 : 70, Theme.Blue))) g.FillEllipse(glow, -26, -26, 52, 52);
            using (Pen ring = new Pen(Color.FromArgb(faded ? 90 : 255, Theme.Blue), 2)) g.DrawEllipse(ring, -26, -26, 52, 52);
            if (!link.HasFacing)
            {
                // DungeonJournal da locul, nu si directia: punct in loc de sageata.
                using (Brush b = new SolidBrush(Color.FromArgb(faded ? 90 : 255, Theme.Orange))) g.FillEllipse(b, -10, -10, 20, 20);
                using (Pen p = new Pen(Color.FromArgb(faded ? 110 : 255, Color.Black), 2)) g.DrawEllipse(p, -10, -10, 20, 20);
                g.Restore(st);
                return;
            }
            g.RotateTransform((float)-facing);
            PointF[] tri = new PointF[] { new PointF(0, -19), new PointF(13, 15), new PointF(0, 7), new PointF(-13, 15) };
            using (Brush b = new SolidBrush(Theme.Orange)) g.FillPolygon(b, tri);
            using (Pen p = new Pen(Color.Black, 2)) g.DrawPolygon(p, tri);
            g.Restore(st);
        }

        // Marginea hartii pe o axa: centrata daca incape, altfel urmareste personajul.
        static double Origin(int start, int view, double size, double at)
        {
            if (size <= view) return start + (view - size) / 2;
            return start + Math.Max(view - size, Math.Min(0, view / 2.0 - at * size));
        }

        void Detach()
        {
            EndSelect();
            if (thumb != IntPtr.Zero) Native.DwmUnregisterThumbnail(thumb);
            thumb = IntPtr.Zero; src = IntPtr.Zero;
        }

        void SetStatus(string s) { if (s != status) { status = s; menu.Note = s; Invalidate(); } }

        static IntPtr FindGame(IntPtr self)
        {
            IntPtr best = IntPtr.Zero; int bestScore = 1; 
            Native.EnumWindows(delegate(IntPtr h, IntPtr l)
            {
                if (h == self || !Native.IsWindowVisible(h)) return true;
                StringBuilder sb = new StringBuilder(256);
                Native.GetWindowText(h, sb, 256);
                if (sb.Length == 0) return true;
                uint pid; Native.GetWindowThreadProcessId(h, out pid);
                string name;
                try { using (Process p = Process.GetProcessById((int)pid)) name = p.ProcessName.ToLowerInvariant(); }
                catch (Exception) { return true; }
                if (name == "explorer" || name.StartsWith("wowup") || name.StartsWith("wowhead")) return true;
                int score = 0;
                if (sb.ToString() == "World of Warcraft") score += 2;
                if (name.StartsWith("wow")) score += 2;
                if (score > bestScore) { bestScore = score; best = h; }
                return true;
            }, IntPtr.Zero);
            return best;
        }

        int PickScreen()
        {
            Screen[] all = Screen.AllScreens;
            if (screenIndex >= 0 && screenIndex < all.Length) return screenIndex;
            string game = src != IntPtr.Zero ? Screen.FromHandle(src).DeviceName : Screen.PrimaryScreen.DeviceName;
            for (int i = 0; i < all.Length; i++) if (all[i].DeviceName != game) return i;
            return 0;
        }

        void PlaceOn(int i)
        {
            placed = true;
            Rectangle full = Screen.AllScreens[i].Bounds;
            Bounds = mode == Mode.Map && !mapFull ? WindowOn(full) : full;
            if (select != null) select.Bounds = Bounds;
            UpdateThumb();
            Invalidate();
        }

        Rectangle WindowOn(Rectangle full)
        {
            int w = Math.Max(MinimumSize.Width, Math.Min(full.Width, (int)Math.Round(winW * full.Width)));
            int h = Math.Max(MinimumSize.Height, Math.Min(full.Height, (int)Math.Round(winH * full.Height)));
            int x = full.X + (int)Math.Round(winX * full.Width), y = full.Y + (int)Math.Round(winY * full.Height);
            x = Math.Max(full.Left, Math.Min(x, full.Right - w));
            y = Math.Max(full.Top, Math.Min(y, full.Bottom - h));
            return new Rectangle(x, y, w, h);
        }

        // Dupa mutare sau redimensionare cu mouse-ul: tine minte monitorul si zona.
        void RememberWindow()
        {
            Screen on = Screen.FromRectangle(Bounds);
            Screen[] all = Screen.AllScreens;
            for (int i = 0; i < all.Length; i++) if (all[i].DeviceName == on.DeviceName) screenIndex = i;
            Rectangle f = on.Bounds;
            if (Bounds == f) mapFull = true;
            else
            {
                mapFull = false;
                winX = (double)(Left - f.Left) / f.Width; winY = (double)(Top - f.Top) / f.Height;
                winW = (double)Width / f.Width; winH = (double)Height / f.Height;
            }
            SaveConfig();
        }

        void ToggleFull()
        {
            if (mode != Mode.Map) return;
            mapFull = !mapFull;
            if (!mapFull && (winW <= 0 || winH <= 0))
            {
                // Prima data: 60% din inaltimea monitorului, cu proportiile hartii.
                Rectangle f = Screen.AllScreens[PickScreen()].Bounds;
                double aspect = mapImage != null ? (double)mapImage.Width / mapImage.Height : 1.5;
                winH = 0.6; winW = Math.Min(0.9, winH * f.Height * aspect / f.Width);
                winX = (1 - winW) / 2; winY = (1 - winH) / 2;
            }
            PlaceOn(PickScreen());
            SaveConfig();
        }

        // Fereastra nu are chenar, asa ca marginile si mutarea sunt tratate aici, doar pentru harta.
        protected override void WndProc(ref Message m)
        {
            if (mode == Mode.Map)
            {
                if (m.Msg == 0x84) // WM_NCHITTEST
                {
                    long v = m.LParam.ToInt64();
                    Point p = PointToClient(new Point((short)(v & 0xFFFF), (short)((v >> 16) & 0xFFFF)));
                    const int edge = 12;
                    bool l = p.X < edge, r = p.X >= ClientSize.Width - edge;
                    bool t = p.Y < edge, b = p.Y >= ClientSize.Height - edge;
                    int hit = mapFull ? 1 : 2;   // interior: fix pe tot monitorul, mutabil ca fereastra
                    if (t) hit = l ? 13 : (r ? 14 : 12);
                    else if (b) hit = l ? 16 : (r ? 17 : 15);
                    else if (l) hit = 10;
                    else if (r) hit = 11;
                    m.Result = new IntPtr(hit);
                    return;
                }
                if (m.Msg == 0xA3) { ToggleFull(); return; } // dublu click pe fereastra mutabila
                if (m.Msg == 0x231) sizing = true;
                if (m.Msg == 0x214) { KeepAspect(ref m); return; }
            }
            base.WndProc(ref m);
            if (m.Msg == 0x232 && sizing)
            {
                sizing = false;
                if (mode == Mode.Map) RememberWindow();
                UpdateThumb();
                Invalidate();
            }
        }

        // La redimensionare pastreaza proportiile hartii, ca sa nu apara benzi goale.
        void KeepAspect(ref Message m)
        {
            m.Result = new IntPtr(1);
            if (Dungeon || mapImage == null || zoom != 1) return;
            RECT q = (RECT)Marshal.PtrToStructure(m.LParam, typeof(RECT));
            double aspect = (double)mapImage.Width / mapImage.Height;
            int grip = m.WParam.ToInt32();   // 3 sus, 6 jos, 4-5 colturi sus; restul: laterale si colturi jos
            if (grip == 3 || grip == 6) q.Right = q.Left + (int)Math.Round((q.Bottom - q.Top) * aspect);
            else
            {
                int h = (int)Math.Round((q.Right - q.Left) / aspect);
                if (grip == 4 || grip == 5) q.Top = q.Bottom - h; else q.Bottom = q.Top + h;
            }
            Marshal.StructureToPtr(q, m.LParam, false);
        }

        protected override void OnResize(EventArgs e)
        {
            base.OnResize(e);
            if (mode != Mode.Map) return;
            UpdateThumb();
            Invalidate();
        }

        protected override void OnMouseDoubleClick(MouseEventArgs e)
        {
            base.OnMouseDoubleClick(e);
            if (e.Button == MouseButtons.Left) ToggleFull();
        }

        Size GameSize()
        {
            RECT r;
            if (src == IntPtr.Zero || !Native.GetClientRect(src, out r)) return Size.Empty;
            return new Size(r.Right - r.Left, r.Bottom - r.Top);
        }

        static RECT ToRect(Rectangle r)
        {
            RECT x; x.Left = r.Left; x.Top = r.Top; x.Right = r.Right; x.Bottom = r.Bottom; return x;
        }

        Rectangle Fit(Size s) { return FitIn(ClientRectangle, s); }

        void UpdateThumb()
        {
            if (thumb == IntPtr.Zero) return;
            Size c = GameSize();
            if (c.Width < 100 || c.Height < 100) return;
            Rectangle from = new Rectangle(Point.Empty, c);
            bool liveMap = select == null && Live;
            if (liveMap)
            {
                from.Intersect(link.LiveRect);
                if (from.Width < 16 || from.Height < 16) return;
            }
            else if (select == null && Mirror && haveRegion)
            {
                int s = Math.Max(16, Math.Min((int)Math.Round(side * c.Height), Math.Min(c.Width, c.Height)));
                int x = c.Width - (int)Math.Round(fromRight * c.Height);
                int y = (int)Math.Round(fromTop * c.Height);
                x = Math.Max(0, Math.Min(x, c.Width - s));
                y = Math.Max(0, Math.Min(y, c.Height - s));
                from = new Rectangle(x, y, s, s);
            }
            ThumbProps p = new ThumbProps();
            p.Flags = 0x1F; // destinatie, sursa, opacitate, vizibil, doar zona client
            p.Dest = ToRect(FitIn(select == null && !liveMap ? MiniArea() : ClientRectangle, from.Size));
            p.Source = ToRect(from);
            p.Opacity = 255; p.ClientOnly = true;
            p.Visible = select != null || liveMap || (Mirror && haveRegion);
            if (from.Width < 1 || from.Height < 1) return;
            Native.DwmUpdateThumbnailProperties(thumb, ref p);
        }

        void StartSelect()
        {
            if (mode != Mode.Minimap || select != null || thumb == IntPtr.Zero) return;
            select = new SelectForm();
            select.Bounds = Bounds;
            select.Done += delegate { FinishSelect(); };
            select.Cancelled += delegate { if (haveRegion) EndSelect(); else SetMode(Mode.Menu); };
            UpdateThumb();
            select.Show(this);
            select.Bounds = Bounds;
            select.Activate();
        }

        void FinishSelect()
        {
            Size c = GameSize();
            if (c.Width < 100 || c.Height < 100) return;
            Rectangle f = Fit(c);
            double k = (double)c.Width / f.Width, h = c.Height;
            double r = select.Radius * k;
            double cx = (select.Center.X - f.X) * k, cy = (select.Center.Y - f.Y) * k;
            fromRight = (c.Width - (cx - r)) / h;
            fromTop = (cy - r) / h;
            side = 2 * r / h;
            haveRegion = true;
            SaveConfig();
            EndSelect();
        }

        void EndSelect()
        {
            if (select == null) return;
            SelectForm s = select; select = null;
            s.Hide();
            BeginInvoke(new MethodInvoker(s.Dispose));
            UpdateThumb();
            Invalidate();
        }

        // Muta sau redimensioneaza zona cu pixeli din joc.
        void Nudge(int dx, int dy, int grow)
        {
            Size c = GameSize();
            if (!Mirror || !haveRegion || select != null || c.Height < 100) return;
            double h = c.Height;
            double max = Math.Min(c.Width, c.Height) / h;
            double ns = Math.Max(32 / h, Math.Min(side + 2 * grow / h, max));
            double d = (ns - side) / 2;
            side = ns;
            fromRight = Math.Max(side, Math.Min(fromRight + d - dx / h, c.Width / h));
            fromTop = Math.Max(0, Math.Min(fromTop - d + dy / h, 1 - side));
            UpdateThumb();
            SaveConfig();
        }

        protected override void OnMouseWheel(MouseEventArgs e) { ZoomBy(e.Delta > 0); }

        void ZoomBy(bool closer)
        {
            if (Live) return;
            if (Mirror) { Nudge(0, 0, closer ? -3 : 3); return; }
            if (mode != Mode.Map) return;
            zoom = Math.Max(1, Math.Min(8, closer ? zoom * 1.25 : zoom / 1.25));
            if (zoom < 1.01) zoom = 1;
            SaveConfig(); Invalidate();
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys k)
        {
            if (k == Keys.Escape)
            {
                if (mode != Mode.Menu) SetMode(Mode.Menu);
                else menu.Confirm = !menu.Confirm;
                return true;
            }
            if (mode == Mode.Menu && menu.Confirm)
            {
                if (k == Keys.Y || k == Keys.Enter) Close();
                else if (k == Keys.N) menu.Confirm = false;
                return true;
            }
            if (k == Keys.D1 || k == Keys.NumPad1) { SetMode(Mode.Minimap); return true; }
            if (k == Keys.D2 || k == Keys.NumPad2) { SetMode(Mode.Map); return true; }
            if (k == Keys.M)
            {
                screenIndex = (PickScreen() + 1) % Screen.AllScreens.Length;
                SaveConfig(); PlaceOn(screenIndex); return true;
            }
            if (k == Keys.A && mode == Mode.Menu) { SetAuto(!auto); return true; }
            if (mode == Mode.Menu) return base.ProcessCmdKey(ref msg, k);
            switch (k)
            {
                case Keys.S: StartSelect(); return true;
                case Keys.R: ToggleFull(); return true;
                case Keys.PageUp: FlipPage(-1); return true;
                case Keys.PageDown: FlipPage(1); return true;
                case Keys.H: help = !help; SaveConfig(); Invalidate(); return true;
                case Keys.Left: Nudge(-1, 0, 0); return true;
                case Keys.Right: Nudge(1, 0, 0); return true;
                case Keys.Up: Nudge(0, -1, 0); return true;
                case Keys.Down: Nudge(0, 1, 0); return true;
                case Keys.Add: case Keys.Oemplus: case Keys.Oemplus | Keys.Shift: ZoomBy(true); return true;
                case Keys.Subtract: case Keys.OemMinus: ZoomBy(false); return true;
            }
            return base.ProcessCmdKey(ref msg, k);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            if (mode == Mode.Map && src != IntPtr.Zero) DrawMap(e.Graphics);
            e.Graphics.ResetTransform();
            if (mode == Mode.Map && !mapFull)
            {
                using (Pen rim = new Pen(Theme.Orange, 2)) e.Graphics.DrawRectangle(rim, 1, 1, ClientSize.Width - 2, ClientSize.Height - 2);
            }
            string t = status;
            // Intr-o fereastra mica textul ar acoperi harta.
            if (help && ClientSize.Width >= 800 && ClientSize.Height >= 450 && mode != Mode.Menu) t += (t.Length > 0 ? "\n\n" : "") + (mode == Mode.Minimap
                ? "S  -  select minimap\nWheel, + / -  -  zoom\nArrows  -  move\n2  -  Map"
                : (linked ? (Live || Journal ? "DungeonJournal: live map" : "Addon: connected") : "Addon: sleeping or not found") + "\nWheel, + / -  -  zoom\nDrag edges  -  resize\nR / double-click  -  " + (mapFull ? "window" : "full screen")
                    + (mapFull ? "" : "\nDrag inside  -  move") + (Dungeon ? "\nPageUp / PageDown  -  floor" : "") + "\n1  -  Minimap"
                    + (Dungeon && !haveRegion ? " (pick it once\n      to see it here too)" : ""))
                + "\nM  -  other monitor\nH  -  hide this text\nEsc  -  menu";
            if (t.Length == 0 || mode == Mode.Menu) return;
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = TextRenderingHint.AntiAlias;
            using (Font f = Theme.Make(17, FontStyle.Regular))
            using (Brush back = new SolidBrush(Color.FromArgb(225, Theme.Card)))
            using (Brush bar = new SolidBrush(Theme.Blue))
            using (Brush ink = new SolidBrush(Theme.Text))
            {
                RectangleF tag = new RectangleF(20, 20, 190, 34);
                using (GraphicsPath p = Theme.Slant(tag))
                using (Pen edge = new Pen(Theme.Orange, 2)) { g.FillPath(back, p); g.DrawPath(edge, p); }
                Theme.DrawText(g, "HdR MAP MOD", 16, FontStyle.Bold, Theme.Text, tag, StringAlignment.Center);
                SizeF z = g.MeasureString(t, f);
                g.FillRectangle(back, 20, 66, z.Width + 28, z.Height + 20);
                g.FillRectangle(bar, 20, 66, 4, z.Height + 20);
                g.DrawString(t, f, ink, 34, 76);
            }
        }

        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            timer.Stop();
            live.Stop();
            tray.Visible = false;
            tray.Dispose();
            if (iconHandle != IntPtr.Zero) Native.DestroyIcon(iconHandle);
            if (thumb != IntPtr.Zero) Native.DwmUnregisterThumbnail(thumb);
            thumb = IntPtr.Zero;
            base.OnFormClosed(e);
        }

        void LoadConfig()
        {
            try
            {
                if (!File.Exists(cfg)) return;
                string[] a = File.ReadAllText(cfg).Split(';');
                CultureInfo inv = CultureInfo.InvariantCulture;
                double r = double.Parse(a[0], inv), t = double.Parse(a[1], inv), s = double.Parse(a[2], inv);
                int scr = int.Parse(a[3], inv);
                bool hp = a[4].Trim() == "1";
                fromRight = r; fromTop = t; side = s; screenIndex = scr; help = hp;
                haveRegion = side > 0;
                if (a.Length > 5) zoom = Math.Max(1, Math.Min(8, double.Parse(a[5], inv)));
                if (a.Length > 11) auto = a[11].Trim() == "1";
                if (a.Length > 10)
                {
                    winX = double.Parse(a[7], inv); winY = double.Parse(a[8], inv);
                    winW = double.Parse(a[9], inv); winH = double.Parse(a[10], inv);
                    mapFull = a[6] == "1" || winW <= 0 || winH <= 0;
                }
            }
            catch (Exception) { haveRegion = side > 0; }   // ce s-a citit pana aici ramane bun
        }

        void SaveConfig()
        {
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(cfg));
                CultureInfo inv = CultureInfo.InvariantCulture;
                File.WriteAllText(cfg, string.Join(";", new string[] {
                    fromRight.ToString("R", inv), fromTop.ToString("R", inv), side.ToString("R", inv),
                    screenIndex.ToString(inv), help ? "1" : "0", zoom.ToString("R", inv),
                    mapFull ? "1" : "0", winX.ToString("R", inv), winY.ToString("R", inv), winW.ToString("R", inv), winH.ToString("R", inv), auto ? "1" : "0" }));
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }
}
