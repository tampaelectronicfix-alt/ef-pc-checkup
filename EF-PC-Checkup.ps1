<#
    Electronic Fix - PC Checkup  v9.0
    Auto tests, hardware tests, quick fixes, before/after and customer reports.
    Run as Administrator - use Run-Checkup.bat.
#>

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName Microsoft.VisualBasic
[System.Windows.Forms.Application]::EnableVisualStyles()
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

$script:HasKeyState = $false
try {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class EFKeys {
    [DllImport("user32.dll")]
    public static extern short GetAsyncKeyState(int vKey);
}
"@ -ErrorAction Stop
    $script:HasKeyState = $true
} catch {}

try {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Windows.Forms;
using System.Runtime.InteropServices;

public static class EFDraw {
    public static GraphicsPath Round(RectangleF r, float rad) {
        GraphicsPath p = new GraphicsPath();
        float d = Math.Min(rad * 2, Math.Min(r.Width, r.Height));
        if (d < 1) { p.AddRectangle(r); return p; }
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }
    public static void Smooth(Graphics g) {
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.TextRenderingHint = TextRenderingHint.ClearTypeGridFit;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
    }
    public static Color ParentBack(Control c) {
        Control p = c.Parent;
        while (p != null) {
            EFCard card = p as EFCard;
            if (card != null) return card.FillColor;
            if (p.BackColor.A == 255) return p.BackColor;
            p = p.Parent;
        }
        return SystemColors.Control;
    }
}

// White rounded card on a gray background
public class EFCard : Panel {
    public Color FillColor = Color.White;
    public int Radius = 12;
    public Color BorderColor = Color.FromArgb(230, 232, 235);
    public EFCard() {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.UserPaint, true);
    }
    protected override void OnPaintBackground(PaintEventArgs e) {
        Color back = Parent != null ? EFDraw.ParentBack(this) : SystemColors.Control;
        e.Graphics.Clear(back);
    }
    protected override void OnPaint(PaintEventArgs e) {
        EFDraw.Smooth(e.Graphics);
        RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
        using (GraphicsPath p = EFDraw.Round(r, Radius))
        using (SolidBrush b = new SolidBrush(FillColor))
        using (Pen pen = new Pen(BorderColor)) {
            e.Graphics.FillPath(b, p);
            e.Graphics.DrawPath(pen, p);
        }
    }
}

// Rounded button: normal, primary (red), segment / toggle (Selected)
public class EFButton : Button {
    public Color FillColor = Color.FromArgb(241, 242, 244);
    public Color HoverColor = Color.FromArgb(229, 231, 234);
    public Color TextColor = Color.FromArgb(40, 44, 49);
    public Color SelectedFill = Color.White;
    public Color SelectedText = Color.FromArgb(34, 38, 43);
    public Color SelectedBorder = Color.Empty;
    public Color BorderColor = Color.Empty;
    public int Radius = 8;
    public bool Selected = false;
    public bool Bold = false;
    public bool AlignLeft = false;
    bool hover = false;
    bool down = false;
    public EFButton() {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.UserPaint, true);
        FlatStyle = FlatStyle.Flat;
        FlatAppearance.BorderSize = 0;
        Cursor = Cursors.Hand;
        TabStop = false;
    }
    public void SetPrimary(Color c) {
        FillColor = c;
        HoverColor = ControlPaint.Dark(c, 0.08f);
        TextColor = Color.White;
        Bold = true;
        Invalidate();
    }
    protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { hover = false; down = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnMouseDown(MouseEventArgs e) { down = true; Invalidate(); base.OnMouseDown(e); }
    protected override void OnMouseUp(MouseEventArgs e) { down = false; Invalidate(); base.OnMouseUp(e); }
    protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.Clear(EFDraw.ParentBack(this));
        EFDraw.Smooth(g);
        Color fill = Selected ? SelectedFill : (hover ? HoverColor : FillColor);
        if (down && !Selected) fill = ControlPaint.Dark(fill, 0.05f);
        Color txt = Selected ? SelectedText : TextColor;
        if (!Enabled) { fill = Color.FromArgb(236, 237, 239); txt = Color.FromArgb(160, 164, 170); }
        RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
        using (GraphicsPath p = EFDraw.Round(r, Radius)) {
            using (SolidBrush b = new SolidBrush(fill)) g.FillPath(b, p);
            Color bc = Selected && SelectedBorder != Color.Empty ? SelectedBorder : BorderColor;
            if (bc != Color.Empty) using (Pen pen = new Pen(bc, Selected && SelectedBorder != Color.Empty ? 1.5f : 1f)) g.DrawPath(pen, p);
        }
        using (Font f = new Font(Font, Bold || Selected ? FontStyle.Bold : FontStyle.Regular)) {
            TextFormatFlags fl = TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.SingleLine;
            Rectangle tr = new Rectangle(10, 0, Width - 20, Height);
            fl |= AlignLeft ? TextFormatFlags.Left : TextFormatFlags.HorizontalCenter;
            TextRenderer.DrawText(g, Text, f, tr, txt, fl);
        }
    }
}

// Thin rounded progress bar
public class EFProgress : Control {
    int max = 100, val = 0;
    public Color BarColor = Color.FromArgb(204, 0, 0);
    public Color TrackColor = Color.FromArgb(236, 238, 241);
    Timer anim;
    int phase = 0;
    bool busy = false;
    public EFProgress() {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.UserPaint, true);
        Height = 6;
        anim = new Timer();
        anim.Interval = 30;
        anim.Tick += delegate { phase = (phase + 2) % 140; Invalidate(); };
    }
    // Busy = a moving bar when we can't tell how long something takes
    public bool Busy {
        get { return busy; }
        set { busy = value; if (busy) anim.Start(); else anim.Stop(); Invalidate(); }
    }
    protected override void Dispose(bool disposing) { if (disposing && anim != null) anim.Dispose(); base.Dispose(disposing); }
    public int Maximum { get { return max; } set { max = Math.Max(1, value); Invalidate(); } }
    public int Value { get { return val; } set { val = Math.Max(0, Math.Min(max, value)); Invalidate(); } }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.Clear(EFDraw.ParentBack(this));
        EFDraw.Smooth(g);
        float rad = Height / 2f;
        using (GraphicsPath p = EFDraw.Round(new RectangleF(0, 0, Width - 1, Height - 1), rad))
        using (SolidBrush b = new SolidBrush(TrackColor)) g.FillPath(b, p);
        if (busy) {
            float seg = (Width - 1) * 0.28f;
            float x = ((Width - 1) + seg) * phase / 140f - seg;
            float x0 = Math.Max(0, x), x1 = Math.Min(Width - 1, x + seg);
            if (x1 - x0 >= Height) {
                using (GraphicsPath p = EFDraw.Round(new RectangleF(x0, 0, x1 - x0, Height - 1), rad))
                using (SolidBrush b = new SolidBrush(BarColor)) g.FillPath(b, p);
            }
            return;
        }
        float w = (Width - 1) * (float)val / max;
        if (w >= Height) {
            using (GraphicsPath p = EFDraw.Round(new RectangleF(0, 0, w, Height - 1), rad))
            using (SolidBrush b = new SolidBrush(BarColor)) g.FillPath(b, p);
        }
    }
}

// Coloured summary counter: big number + caption
public class EFChip : Control {
    public Color FillColor = Color.FromArgb(241, 242, 244);
    public Color TextColor = Color.Black;
    public string Caption = "";
    public int Number = 0;
    public bool Selected = false;
    bool hover = false;
    public EFChip() {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.UserPaint, true);
        Cursor = Cursors.Hand;
    }
    protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { hover = false; Invalidate(); base.OnMouseLeave(e); }
    public void SetNumber(int n) { Number = n; Invalidate(); }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.Clear(EFDraw.ParentBack(this));
        EFDraw.Smooth(g);
        Color fill = hover && !Selected ? ControlPaint.Dark(FillColor, 0.02f) : FillColor;
        using (GraphicsPath p = EFDraw.Round(new RectangleF(1, 1, Width - 3, Height - 3), 10)) {
            using (SolidBrush b = new SolidBrush(fill)) g.FillPath(b, p);
            if (Selected) using (Pen pen = new Pen(TextColor, 2f)) g.DrawPath(pen, p);
        }
        if (Selected) {
            using (Font sm = new Font("Segoe UI", 7.5f, FontStyle.Bold))
                TextRenderer.DrawText(g, "SHOWING", sm, new Rectangle(0, 6, Width - 10, 14), TextColor, TextFormatFlags.Right);
        }
        using (Font big = new Font("Segoe UI", 17f, FontStyle.Bold))
        using (Font small = new Font("Segoe UI", 9f))
        {
            TextRenderer.DrawText(g, Number.ToString(), big, new Point(12, 4), TextColor);
            TextRenderer.DrawText(g, Caption, small, new Point(14, Height - 24), TextColor);
        }
    }
}

// Connection indicator: dot + text
public class EFStatusDot : Control {
    public Color DotColor = Color.Gray;
    public EFStatusDot() {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.UserPaint, true);
        Height = 28;
    }
    public void SetState(Color dot, string text, Color textColor) { DotColor = dot; Text = text; ForeColor = textColor; Invalidate(); }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.Clear(EFDraw.ParentBack(this));
        EFDraw.Smooth(g);
        int cy = Height / 2;
        using (SolidBrush halo = new SolidBrush(Color.FromArgb(50, DotColor))) g.FillEllipse(halo, 2, cy - 7, 14, 14);
        using (SolidBrush b = new SolidBrush(DotColor)) g.FillEllipse(b, 5, cy - 4, 8, 8);
        TextRenderer.DrawText(g, Text, Font, new Rectangle(22, 0, Width - 22, Height), ForeColor,
            TextFormatFlags.VerticalCenter | TextFormatFlags.Left | TextFormatFlags.EndEllipsis | TextFormatFlags.SingleLine);
    }
}

// Results list: section headers + rows with dot, item, detail, status pill
public class EFResultList : Panel {
    class Row { public bool Header; public bool Collapsed; public string Status; public string Item; public string Detail; public string Action; }
    List<Row> rows = new List<Row>();
    string filter = null;
    public string Filter {
        get { return filter; }
        set { filter = string.IsNullOrEmpty(value) ? null : value; UpdateSize(); AutoScrollPosition = new Point(0, 0); Invalidate(); }
    }
    List<Row> VisibleRows() {
        List<Row> v = new List<Row>();
        Row head = null;
        bool headAdded = false;
        foreach (Row r in rows) {
            if (r.Header) {
                head = r; headAdded = false;
                if (filter == null) { v.Add(r); headAdded = true; }
                continue;
            }
            if (filter != null && r.Status != filter) continue;
            if (head != null && !headAdded) { v.Add(head); headAdded = true; }
            if (head != null && head.Collapsed) continue;
            v.Add(r);
        }
        return v;
    }
    // Counts of the rows under a section header
    void SectionCounts(Row head, out int total, out int fail, out int warn) {
        total = 0; fail = 0; warn = 0;
        bool inside = false;
        foreach (Row r in rows) {
            if (r.Header) { if (inside) break; inside = (r == head); continue; }
            if (!inside) continue;
            if (filter != null && r.Status != filter) continue;
            total++;
            if (r.Status == "FAIL") fail++;
            if (r.Status == "WARN") warn++;
        }
    }
    public void SetAllCollapsed(bool collapsed) {
        foreach (Row r in rows) if (r.Header) r.Collapsed = collapsed;
        UpdateSize(); AutoScrollPosition = new Point(0, 0); Invalidate();
    }
    public int HeaderCount { get { int n = 0; foreach (Row r in rows) if (r.Header) n++; return n; } }
    const int HeadH = 36, RowH = 34;
    public EFResultList() {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.UserPaint, true);
        AutoScroll = true;
        BackColor = Color.White;
    }
    public int Count { get { return rows.Count; } }
    public void Clear() { rows.Clear(); UpdateSize(); Invalidate(); }
    public void AddHeader(string text) { rows.Add(new Row { Header = true, Item = text }); UpdateSize(); ScrollToEnd(); }
    public void AddRow(string status, string item, string detail) { AddRow(status, item, detail, ""); }
    public void AddRow(string status, string item, string detail, string action) {
        rows.Add(new Row { Header = false, Status = status ?? "", Item = item ?? "", Detail = detail ?? "", Action = action ?? "" });
        UpdateSize(); ScrollToEnd();
    }
    public string LastAction = "";
    public event EventHandler RowAction;
    Row hoverRow = null;
    Row HitTest(int mouseY) {
        int y = 8 + AutoScrollPosition.Y;
        foreach (Row r in VisibleRows()) {
            int h = r.Header ? HeadH : RowH;
            if (mouseY >= y && mouseY < y + h) return r;
            y += h;
        }
        return null;
    }
    protected override void OnMouseMove(MouseEventArgs e) {
        base.OnMouseMove(e);
        Row r = HitTest(e.Y);
        if (r != null && !r.Header && r.Action.Length == 0) r = null;
        if (r != hoverRow) { hoverRow = r; Cursor = r != null ? Cursors.Hand : Cursors.Default; Invalidate(); }
    }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); if (hoverRow != null) { hoverRow = null; Cursor = Cursors.Default; Invalidate(); } }
    protected override void OnMouseClick(MouseEventArgs e) {
        base.OnMouseClick(e);
        Row r = HitTest(e.Y);
        if (r != null && r.Header) {
            r.Collapsed = !r.Collapsed;
            UpdateSize(); Invalidate();
            return;
        }
        if (r != null && r.Action.Length > 0) {
            LastAction = r.Action;
            EventHandler h = RowAction;
            if (h != null) h(this, EventArgs.Empty);
        }
    }
    int TotalHeight() { int h = 8; foreach (Row r in VisibleRows()) h += r.Header ? HeadH : RowH; return h + 8; }
    void UpdateSize() { AutoScrollMinSize = new Size(0, TotalHeight()); }
    void ScrollToEnd() { if (filter == null) AutoScrollPosition = new Point(0, TotalHeight()); Invalidate(); }
    protected override void OnScroll(ScrollEventArgs se) { base.OnScroll(se); Invalidate(); }
    protected override void OnMouseWheel(MouseEventArgs e) { base.OnMouseWheel(e); Invalidate(); }

    static Color Dot(string s) {
        switch (s) {
            case "PASS": return Color.FromArgb(30, 158, 90);
            case "WARN": return Color.FromArgb(224, 138, 0);
            case "FAIL": return Color.FromArgb(217, 54, 54);
            case "FIX": return Color.FromArgb(37, 99, 235);
            case "REC": return Color.FromArgb(204, 0, 0);
            default: return Color.FromArgb(176, 181, 187);
        }
    }
    static string Label(string s) {
        switch (s) {
            case "PASS": return "Pass";
            case "WARN": return "Check";
            case "FAIL": return "Problem";
            case "FIX": return "Done";
            case "REC": return "Suggested";
            default: return "";
        }
    }
    static Color PillBack(string s) {
        switch (s) {
            case "PASS": return Color.FromArgb(231, 246, 238);
            case "WARN": return Color.FromArgb(253, 242, 224);
            case "FAIL": return Color.FromArgb(251, 231, 231);
            case "FIX": return Color.FromArgb(232, 240, 254);
            case "REC": return Color.FromArgb(251, 231, 231);
            default: return Color.Transparent;
        }
    }
    static Color PillText(string s) {
        switch (s) {
            case "PASS": return Color.FromArgb(22, 122, 69);
            case "WARN": return Color.FromArgb(168, 100, 0);
            case "FAIL": return Color.FromArgb(180, 35, 35);
            case "FIX": return Color.FromArgb(29, 78, 196);
            case "REC": return Color.FromArgb(180, 35, 35);
            default: return Color.Gray;
        }
    }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.Clear(BackColor);
        EFDraw.Smooth(g);
        int y = 8 + AutoScrollPosition.Y;
        int w = ClientSize.Width;
        int itemW = Math.Max(160, (int)(w * 0.36));
        using (Font fItem = new Font("Segoe UI", 10f))
        using (Font fHead = new Font("Segoe UI", 8.5f, FontStyle.Bold))
        using (Font fPill = new Font("Segoe UI", 8f, FontStyle.Bold))
        using (Pen sep = new Pen(Color.FromArgb(240, 241, 243)))
        {
            List<Row> vis = VisibleRows();
            if (filter != null && vis.Count == 0) {
                TextRenderer.DrawText(g, "Nothing in this group. Click the highlighted box again to show everything.", fItem,
                    new Rectangle(8, y + 10, w - 16, 30), Color.FromArgb(138, 144, 151), TextFormatFlags.Left);
            }
            foreach (Row r in vis) {
                int h = r.Header ? HeadH : RowH;
                if (y + h < 0) { y += h; continue; }
                if (y > ClientSize.Height) break;
                if (r.Header) {
                    if (r == hoverRow) {
                        using (SolidBrush hb = new SolidBrush(Color.FromArgb(246, 247, 249)))
                        using (GraphicsPath hp = EFDraw.Round(new RectangleF(2, y + 6, w - 4, h - 8), 7)) g.FillPath(hb, hp);
                    }
                    int total, nf, nw;
                    SectionCounts(r, out total, out nf, out nw);
                    string chev = r.Collapsed ? "\u25B8" : "\u25BE";
                    TextRenderer.DrawText(g, chev, fHead, new Rectangle(6, y + 12, 16, 20), Color.FromArgb(138, 144, 151), TextFormatFlags.Left | TextFormatFlags.SingleLine);
                    // counts on the right
                    int rx = w - 10;
                    using (Font fc = new Font("Segoe UI", 8.25f, FontStyle.Bold)) {
                        string[] txt = new string[] { nw > 0 ? nw + " to check" : "", nf > 0 ? nf + " problem" + (nf == 1 ? "" : "s") : "", r.Collapsed ? total + " item" + (total == 1 ? "" : "s") : "" };
                        Color[] col = new Color[] { Color.FromArgb(168, 100, 0), Color.FromArgb(180, 35, 35), Color.FromArgb(138, 144, 151) };
                        for (int k = 0; k < 3; k++) {
                            int idx = 2 - k;
                            if (txt[idx].Length == 0) continue;
                            Size ts = TextRenderer.MeasureText(txt[idx], fc);
                            rx -= ts.Width;
                            TextRenderer.DrawText(g, txt[idx], fc, new Point(rx, y + 13), col[idx]);
                            rx -= 8;
                        }
                    }
                    TextRenderer.DrawText(g, r.Item.ToUpperInvariant(), fHead, new Rectangle(22, y + 12, Math.Max(20, rx - 28), 20),
                        Color.FromArgb(138, 144, 151), TextFormatFlags.Left | TextFormatFlags.EndEllipsis | TextFormatFlags.SingleLine);
                } else {
                    int cy = y + h / 2;
                    bool hasAction = r.Action.Length > 0;
                    if (hasAction && r == hoverRow) {
                        using (SolidBrush hb = new SolidBrush(Color.FromArgb(248, 249, 251))) g.FillRectangle(hb, 2, y + 1, w - 4, h - 2);
                    }
                    bool indent = r.Item.StartsWith("    ");
                    int x0 = indent ? 34 : 8;
                    using (SolidBrush b = new SolidBrush(Dot(r.Status))) g.FillEllipse(b, x0, cy - 4, 8, 8);
                    string label = Label(r.Status);
                    int pillW = 0;
                    if (label.Length > 0) {
                        Size ts = TextRenderer.MeasureText(label, fPill);
                        pillW = ts.Width + 14;
                        RectangleF pr = new RectangleF(w - pillW - 8, cy - 11, pillW, 22);
                        using (GraphicsPath p = EFDraw.Round(pr, 11))
                        using (SolidBrush pb = new SolidBrush(PillBack(r.Status))) g.FillPath(pb, p);
                        TextRenderer.DrawText(g, label, fPill, Rectangle.Round(pr), PillText(r.Status),
                            TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine);
                    }
                    if (hasAction) {
                        using (Font fFix = new Font("Segoe UI", 8.5f, FontStyle.Bold)) {
                            string fixText = "Fix \u203A";
                            Size fs = TextRenderer.MeasureText(fixText, fFix);
                            int fx = w - pillW - 8 - (pillW > 0 ? 10 : 0) - fs.Width - 6;
                            RectangleF fr = new RectangleF(fx - 6, cy - 11, fs.Width + 12, 22);
                            using (GraphicsPath fp = EFDraw.Round(fr, 11)) {
                                using (Pen fpen = new Pen(Color.FromArgb(204, 0, 0), 1f)) g.DrawPath(fpen, fp);
                                if (r == hoverRow) using (SolidBrush fb = new SolidBrush(Color.FromArgb(204, 0, 0))) g.FillPath(fb, fp);
                            }
                            TextRenderer.DrawText(g, fixText, fFix, Rectangle.Round(fr), r == hoverRow ? Color.White : Color.FromArgb(204, 0, 0),
                                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine);
                            pillW += (int)fr.Width + 10;
                        }
                    }
                    TextFormatFlags tf = TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix;
                    string item = r.Item.Trim();
                    if (r.Detail.Length == 0) {
                        TextRenderer.DrawText(g, item, fItem, new Rectangle(x0 + 20, y, w - x0 - 40 - pillW, h), Color.FromArgb(34, 38, 43), tf);
                    } else {
                        TextRenderer.DrawText(g, item, fItem, new Rectangle(x0 + 20, y, itemW - x0 - 20, h), Color.FromArgb(34, 38, 43), tf);
                        TextRenderer.DrawText(g, r.Detail, fItem, new Rectangle(itemW + 12, y, w - itemW - 32 - pillW, h), Color.FromArgb(91, 97, 104), tf);
                    }
                    g.DrawLine(sep, 6, y + h - 1, w - 6, y + h - 1);
                }
                y += h;
            }
        }
    }
}

// Keeps the screen and PC awake during the battery drain test
public static class EFPower {
    [DllImport("kernel32.dll")]
    static extern uint SetThreadExecutionState(uint flags);
    public static void KeepAwake(bool on) { SetThreadExecutionState(on ? 0x80000003u : 0x80000000u); }
}

// Tells Explorer to refresh the desktop and file icons
public static class EFShell {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, string lParam);
    public static void SetCue(TextBox box, string text) { SendMessage(box.Handle, 0x1501, (IntPtr)1, text); }
    [DllImport("shell32.dll")]
    static extern void SHChangeNotify(int eventId, uint flags, IntPtr item1, IntPtr item2);
    public static void Refresh() { SHChangeNotify(0x08000000, 0, IntPtr.Zero, IntPtr.Zero); }
}

// Icon font: Segoe Fluent Icons (Windows 11) or Segoe MDL2 Assets (Windows 10). Null if neither.
public static class EFIcons {
    static string family = null;
    static bool looked = false;
    public static Font Get(float size) {
        if (!looked) {
            looked = true;
            foreach (string name in new string[] { "Segoe Fluent Icons", "Segoe MDL2 Assets" }) {
                using (Font f = new Font(name, 10f)) { if (f.Name == name) { family = name; break; } }
            }
        }
        if (family == null) return null;
        return new Font(family, size);
    }
}

// Left navigation rail: icon + label per item, some pinned to the bottom
public class EFNav : Control {
    class Item { public string Text; public string Glyph; public bool Bottom; }
    List<Item> items = new List<Item>();
    int hover = -1;
    public int SelectedIndex = 0;
    public int ClickedIndex = -1;
    public Color Accent = Color.FromArgb(204, 0, 0);
    public event EventHandler ItemClicked;
    const int ItemH = 64;
    public EFNav() {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.UserPaint, true);
        BackColor = Color.White;
    }
    public void AddItem(string text, string glyph, bool bottom) { items.Add(new Item { Text = text, Glyph = glyph, Bottom = bottom }); Invalidate(); }
    public void SelectItem(int i) { SelectedIndex = i; Invalidate(); }
    Rectangle ItemRect(int i) {
        int top = 0, bottom = 0;
        for (int k = 0; k < items.Count; k++) {
            if (items[k].Bottom) {
                if (k == i) { int below = 0; for (int j = k + 1; j < items.Count; j++) if (items[j].Bottom) below++; return new Rectangle(0, Height - 10 - (below + 1) * ItemH, Width, ItemH); }
                bottom++;
            } else {
                if (k == i) return new Rectangle(0, 10 + top * ItemH, Width, ItemH);
                top++;
            }
        }
        return Rectangle.Empty;
    }
    int HitTest(Point p) { for (int i = 0; i < items.Count; i++) if (ItemRect(i).Contains(p)) return i; return -1; }
    protected override void OnMouseMove(MouseEventArgs e) {
        base.OnMouseMove(e);
        int h = HitTest(e.Location);
        if (h != hover) { hover = h; Cursor = h >= 0 ? Cursors.Hand : Cursors.Default; Invalidate(); }
    }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hover = -1; Invalidate(); }
    protected override void OnMouseClick(MouseEventArgs e) {
        base.OnMouseClick(e);
        int h = HitTest(e.Location);
        if (h < 0) return;
        ClickedIndex = h;
        EventHandler ev = ItemClicked;
        if (ev != null) ev(this, EventArgs.Empty);
    }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.Clear(BackColor);
        EFDraw.Smooth(g);
        using (Pen line = new Pen(Color.FromArgb(230, 232, 235))) g.DrawLine(line, Width - 1, 0, Width - 1, Height);
        Font icon = EFIcons.Get(15f);
        using (Font f = new Font("Segoe UI", 8.75f))
        using (Font fb = new Font("Segoe UI", 8.75f, FontStyle.Bold)) {
            for (int i = 0; i < items.Count; i++) {
                Rectangle r = ItemRect(i);
                bool sel = i == SelectedIndex;
                if (sel || i == hover) {
                    Color fill = sel ? Color.FromArgb(253, 241, 241) : Color.FromArgb(246, 247, 249);
                    using (GraphicsPath p = EFDraw.Round(new RectangleF(8, r.Y + 4, Width - 17, r.Height - 8), 10))
                    using (SolidBrush b = new SolidBrush(fill)) g.FillPath(b, p);
                }
                if (sel) using (SolidBrush ab = new SolidBrush(Accent)) g.FillRectangle(ab, 0, r.Y + 16, 3, r.Height - 32);
                Color c = sel ? Accent : Color.FromArgb(91, 97, 104);
                int textY = r.Y + 22;
                if (icon != null && !string.IsNullOrEmpty(items[i].Glyph)) {
                    TextRenderer.DrawText(g, items[i].Glyph, icon, new Rectangle(0, r.Y + 10, Width, 24), c, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding);
                    textY = r.Y + 36;
                }
                TextRenderer.DrawText(g, items[i].Text, sel ? fb : f, new Rectangle(0, textY, Width, 18), c, TextFormatFlags.HorizontalCenter | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
            }
        }
        if (icon != null) icon.Dispose();
    }
}

// Job steps across the top: Diagnose > Fix > Re-check > Report
public class EFStepBar : Control {
    public string[] Steps = new string[0];
    public string[] Hints = new string[0];
    int[] states = new int[0];   // 0 = to do, 1 = current, 2 = done
    int hover = -1;
    public int ClickedIndex = -1;
    public event EventHandler StepClicked;
    public EFStepBar() {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.UserPaint, true);
        Cursor = Cursors.Hand;
    }
    public void SetStates(int[] s) { states = s; Invalidate(); }
    int State(int i) { return i < states.Length ? states[i] : 0; }
    Rectangle StepRect(int i) {
        int n = Math.Max(1, Steps.Length);
        int w = (Width - 16) / n;
        return new Rectangle(8 + i * w, 6, w, Height - 12);
    }
    int HitTest(Point p) { for (int i = 0; i < Steps.Length; i++) if (StepRect(i).Contains(p)) return i; return -1; }
    protected override void OnMouseMove(MouseEventArgs e) { base.OnMouseMove(e); int h = HitTest(e.Location); if (h != hover) { hover = h; Invalidate(); } }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hover = -1; Invalidate(); }
    protected override void OnMouseClick(MouseEventArgs e) {
        base.OnMouseClick(e);
        int h = HitTest(e.Location);
        if (h < 0) return;
        ClickedIndex = h;
        EventHandler ev = StepClicked;
        if (ev != null) ev(this, EventArgs.Empty);
    }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.Clear(EFDraw.ParentBack(this));
        EFDraw.Smooth(g);
        Color red = Color.FromArgb(204, 0, 0), green = Color.FromArgb(30, 158, 90), gray = Color.FromArgb(176, 181, 187);
        using (Font fNum = new Font("Segoe UI", 9.5f, FontStyle.Bold))
        using (Font fLab = new Font("Segoe UI", 10.5f, FontStyle.Bold))
        using (Font fHint = new Font("Segoe UI", 8.5f)) {
            for (int i = 0; i < Steps.Length; i++) {
                Rectangle r = StepRect(i);
                int st = State(i);
                if (i == hover) {
                    using (GraphicsPath p = EFDraw.Round(new RectangleF(r.X + 2, r.Y, r.Width - 22, r.Height), 9))
                    using (SolidBrush b = new SolidBrush(Color.FromArgb(246, 247, 249))) g.FillPath(b, p);
                }
                int cy = r.Y + r.Height / 2;
                RectangleF circ = new RectangleF(r.X + 12, cy - 13, 26, 26);
                if (st == 2) {
                    using (SolidBrush b = new SolidBrush(green)) g.FillEllipse(b, circ);
                    using (Pen pen = new Pen(Color.White, 2.2f)) {
                        pen.StartCap = LineCap.Round; pen.EndCap = LineCap.Round;
                        g.DrawLines(pen, new PointF[] { new PointF(circ.X + 7.5f, cy + 0.5f), new PointF(circ.X + 11.5f, cy + 4.5f), new PointF(circ.X + 18.5f, cy - 4f) });
                    }
                } else if (st == 1) {
                    using (SolidBrush halo = new SolidBrush(Color.FromArgb(40, red))) g.FillEllipse(halo, circ.X - 3, circ.Y - 3, circ.Width + 6, circ.Height + 6);
                    using (SolidBrush b = new SolidBrush(red)) g.FillEllipse(b, circ);
                    TextRenderer.DrawText(g, (i + 1).ToString(), fNum, Rectangle.Round(circ), Color.White, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
                } else {
                    using (Pen pen = new Pen(gray, 1.5f)) g.DrawEllipse(pen, circ);
                    TextRenderer.DrawText(g, (i + 1).ToString(), fNum, Rectangle.Round(circ), Color.FromArgb(138, 144, 151), TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
                }
                Color lab = st == 0 ? Color.FromArgb(110, 116, 123) : Color.FromArgb(34, 38, 43);
                int tx = r.X + 48, tw = r.Width - 48 - 24;
                string hint = i < Hints.Length ? Hints[i] : "";
                if (hint.Length > 0) {
                    TextRenderer.DrawText(g, Steps[i], fLab, new Rectangle(tx, cy - 19, tw, 20), lab, TextFormatFlags.Left | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
                    TextRenderer.DrawText(g, hint, fHint, new Rectangle(tx, cy + 1, tw, 18), Color.FromArgb(122, 128, 135), TextFormatFlags.Left | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
                } else {
                    TextRenderer.DrawText(g, Steps[i], fLab, new Rectangle(tx, r.Y, tw, r.Height), lab, TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
                }
                if (i < Steps.Length - 1) {
                    using (Pen pen = new Pen(Color.FromArgb(200, 204, 209), 1.6f)) {
                        int ax = r.Right - 14;
                        g.DrawLines(pen, new Point[] { new Point(ax - 4, cy - 6), new Point(ax + 2, cy), new Point(ax - 4, cy + 6) });
                    }
                }
            }
        }
    }
}

// Short CPU benchmark: counts simple integer + floating point work per second
public static class EFBench {
    static long total;
    static int running;
    static double seconds;
    public static bool IsDone { get { return System.Threading.Thread.VolatileRead(ref running) == 0; } }
    public static double OpsPerSecond { get { return seconds > 0 ? System.Threading.Interlocked.Read(ref total) / seconds : 0; } }
    public static void Start(int threads, int ms) {
        total = 0; seconds = ms / 1000.0; running = threads;
        for (int t = 0; t < threads; t++) {
            System.Threading.Thread th = new System.Threading.Thread(delegate () {
                long ops = 0;
                System.Diagnostics.Stopwatch sw = System.Diagnostics.Stopwatch.StartNew();
                uint x = 2463534242u; double f = 1.0001;
                while (sw.ElapsedMilliseconds < ms) {
                    for (int i = 0; i < 4096; i++) {
                        x ^= x << 13; x ^= x >> 17; x ^= x << 5;
                        f = f * 1.0000001 + (x & 1023) * 1e-9;
                        if (f > 2.0) f -= 1.0;
                    }
                    ops += 4096;
                }
                if (f == 12345.678 && x == 7) ops++;
                System.Threading.Interlocked.Add(ref total, ops);
                System.Threading.Interlocked.Decrement(ref running);
            });
            th.IsBackground = true;
            th.Priority = System.Threading.ThreadPriority.AboveNormal;
            th.Start();
        }
    }
}
'@ -ReferencedAssemblies System.Windows.Forms, System.Drawing -ErrorAction Stop
} catch {
    [void][System.Windows.Forms.MessageBox]::Show("The tool's display parts failed to load:`r`n`r`n$($_.Exception.Message)", 'Electronic Fix - PC Checkup')
    exit
}

$script:Version = '10.2'
$script:ScriptPath = $PSCommandPath
if (-not $script:ScriptPath) { $script:ScriptPath = $MyInvocation.MyCommand.Path }
$script:HealthScore = $null
$script:LastRecordTicket = ''

$ShopFooter = '13910 N Florida Ave, Tampa, FL 33613  |  (813) 770-2521  |  TampaElectronicFix.com'
$EFRed = [System.Drawing.Color]::FromArgb(204, 0, 0)
$script:ToolRoot = $PSScriptRoot
if (-not $script:ToolRoot) { $script:ToolRoot = Split-Path -Parent $MyInvocation.MyCommand.Path }
$script:LogoPath = $null
$script:LogoBase64 = $null
$lp = Join-Path $script:ToolRoot 'logo.png'
if (Test-Path -LiteralPath $lp) {
    $script:LogoPath = $lp
    try { $script:LogoBase64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($lp)) } catch {}
}

$script:Report = New-Object System.Collections.ArrayList     # auto test lines
$script:HwResults = New-Object System.Collections.ArrayList  # hardware test results
$script:FixLog = New-Object System.Collections.ArrayList     # fixes performed
$script:Compare = New-Object System.Collections.ArrayList    # before/after rows
$script:Metrics = [ordered]@{}
$script:BatteryReportHtml = $null
$script:CurrentSection = ''
$script:LastHead = ''
$script:Model = ''
$script:Facts = @{}
$script:CustomerName = ''
$script:TicketDevice = ''
$script:IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

$fontHead = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
$fontLine = New-Object System.Drawing.Font('Consolas', 10)

# ================================================================== output helpers
function Split-ResultText([string]$Text) {
    $indent = $Text.StartsWith('    ')
    $core = $Text.Trim()
    $item = $core; $detail = ''
    $i = $core.IndexOf(': ')
    if ($i -gt 0 -and $i -lt 48) { $item = $core.Substring(0, $i); $detail = $core.Substring($i + 2) }
    else {
        $j = $core.IndexOf(' - ')
        if ($j -gt 0 -and $j -lt 60) { $item = $core.Substring(0, $j); $detail = $core.Substring($j + 3) }
    }
    $item = ($item -replace '\s{2,}', ' ').Trim()
    $detail = ($detail -replace '\s{2,}', ' ').Trim()
    if ($indent) { $item = '    ' + $item }
    return @($item, $detail)
}

function Write-Line {
    param([string]$Status, [string]$Text, [string]$Action = '')
    if ($Status -eq 'HEAD') {
        $script:LastHead = $Text
        $out.AddHeader($Text)
    } else {
        $parts = Split-ResultText $Text
        $out.AddRow($Status, $parts[0], $parts[1], $Action)
        switch ($Status) {
            'FAIL' { $script:Cnt.F++ }
            'WARN' { $script:Cnt.W++ }
            'PASS' { $script:Cnt.P++ }
            'FIX'  { $script:Cnt.X++ }
        }
        Update-Chips
    }
    [System.Windows.Forms.Application]::DoEvents()
}

function Write-Result {
    param([string]$Status, [string]$Text, [string]$Action = '')
    if ($Status -eq 'HEAD') { $script:CurrentSection = $Text }
    Write-Line $Status $Text $Action
    [void]$script:Report.Add([pscustomobject]@{ Section = $script:CurrentSection; Status = $Status; Text = $Text; Action = $Action })
}

function Set-Status([string]$msg) {
    $statusLabel.Text = $msg
    [System.Windows.Forms.Application]::DoEvents()
}

# ---- Messages and questions slide in as a side panel in the main window.
# Falls back to a normal message box when another window is open on top.
$script:SidePanel = $null
$script:Ask = New-Object psobject
$script:Ask | Add-Member -MemberType ScriptMethod -Name Show -Value {
    param($Text, $Caption = 'Electronic Fix', $Buttons = 'OK', $Icon = 'None', $DefaultButton = $null)
    return (Show-Ask ([string]$Text) ([string]$Caption) ([string]$Buttons) ([string]$Icon))
}
function Show-Ask([string]$Text, [string]$Caption = 'Electronic Fix', [string]$Buttons = 'OK', [string]$Icon = 'None') {
    if (-not $Buttons) { $Buttons = 'OK' }
    if (-not $Icon) { $Icon = 'None' }
    $fallback = $true
    if ($script:SidePanel -and $form -and $form.Visible -and -not $form.IsDisposed -and -not $script:SidePanel.Visible) {
        $fallback = $false
        foreach ($of in @([System.Windows.Forms.Application]::OpenForms)) { if ($of -ne $form -and $of.Visible) { $fallback = $true; break } }
    }
    if ($fallback) { return [Windows.Forms.MessageBox]::Show($Text, $Caption, $Buttons, $Icon) }
    return (Show-SidePanelAsk $Text $Caption $Buttons $Icon)
}

# ---- Busy state: one task bar shows what is running, with a Cancel button
$script:BusyDepth = 0
$script:BusyName = ''
$script:CancelReq = $false
$script:InCheckup = $false
function Start-Busy([string]$Name) {
    if ($script:BusyDepth -eq 0) {
        $script:CancelReq = $false
        $script:BusyName = $Name
        if ($cancelBtn) { $cancelBtn.Enabled = $true; $cancelBtn.Text = 'Cancel' }
        if ($taskName) { $taskName.Text = "Running: $Name"; & $layoutTask }
    }
    $script:BusyDepth++
}
function End-Busy {
    $script:BusyDepth = [math]::Max(0, $script:BusyDepth - 1)
    if ($script:BusyDepth -eq 0) {
        $script:BusyName = ''
        if ($cancelBtn) { $cancelBtn.Enabled = $false; $cancelBtn.Text = 'Cancel' }
        if ($progress) { $progress.Busy = $false }
        if ($taskName) { $taskName.Text = ''; & $layoutTask }
        if ($form) { $form.Cursor = [System.Windows.Forms.Cursors]::Default }
    }
}
function Test-Cancelled { return [bool]$script:CancelReq }
function Stop-ProcessTree($P) {
    try { Start-Process taskkill.exe -ArgumentList "/T /F /PID $($P.Id)" -WindowStyle Hidden -Wait } catch {}
    try { if (-not $P.HasExited) { $P.Kill() } } catch {}
}

function Set-Metric([string]$Name, $Value, [string]$Better) {
    $script:Metrics[$Name] = [pscustomobject]@{ Name = $Name; Value = $Value; Better = $Better }
}

function Get-FolderSize([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return 0 }
    $s = (Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    if ($s) { return [double]$s }
    return 0
}

function Clear-FolderContents([string]$Path) {
    if (Test-Path -LiteralPath $Path) {
        Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue |
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Get-ReportFolder {
    $folder = Join-Path $script:ToolRoot 'Reports'
    try { New-Item -ItemType Directory -Path $folder -Force -ErrorAction Stop | Out-Null }
    catch {
        $folder = Join-Path ([Environment]::GetFolderPath('Desktop')) 'EF Checkup Reports'
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
    }
    return $folder
}

function Get-TicketKey {
    $tk = ($ticketBox.Text -replace '[^\w\-]', '')
    if ($tk) { return "T$tk" }
    return $env:COMPUTERNAME
}

# ================================================================== AUTO TESTS
function Test-SystemInfo {
    Write-Result HEAD 'System Information'
    $cs   = Get-CimInstance Win32_ComputerSystem
    $os   = Get-CimInstance Win32_OperatingSystem
    $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
    $bios = Get-CimInstance Win32_BIOS
    $script:Model = ("{0} {1}" -f $cs.Manufacturer, $cs.Model).Trim()
    Write-Result INFO ("Computer:  {0}" -f $script:Model)
    Write-Result INFO ("Serial:    {0}" -f $bios.SerialNumber)
    Write-Result INFO ("Windows:   {0} {1} (build {2})" -f $os.Caption, $os.OSArchitecture, $os.BuildNumber)
    Write-Result INFO ("CPU:       {0} ({1} cores / {2} threads)" -f $cpu.Name.Trim(), $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors)
    $ramGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    $script:Facts['RamGB'] = $ramGB
    if ($ramGB -lt 7.5) { Write-Result WARN "RAM:       $ramGB GB (8 GB or more recommended)" }
    else { Write-Result PASS "RAM:       $ramGB GB" }
    foreach ($g in (Get-CimInstance Win32_VideoController)) { Write-Result INFO ("Graphics:  {0}" -f $g.Name) }
    Write-Result INFO ("BIOS:      {0}" -f $bios.SMBIOSBIOSVersion)
}

function Test-Performance {
    Write-Result HEAD 'Performance / Slowness'
    Set-Status 'Sampling CPU usage for 5 seconds...'
    $samples = @()
    for ($i = 0; $i -lt 5; $i++) {
        $samples += (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
        Start-Sleep -Milliseconds 1000
        [System.Windows.Forms.Application]::DoEvents()
    }
    $cpuAvg = [math]::Round(($samples | Measure-Object -Average).Average, 0)
    Set-Metric 'CPU usage (%)' $cpuAvg 'lower'
    if ($cpuAvg -ge 80)     { Write-Result FAIL "CPU usage (5 sec avg): $cpuAvg% - something is hogging the processor" }
    elseif ($cpuAvg -ge 40) { Write-Result WARN "CPU usage (5 sec avg): $cpuAvg%" }
    else                    { Write-Result PASS "CPU usage (5 sec avg): $cpuAvg%" }

    $os = Get-CimInstance Win32_OperatingSystem
    $memPct = [math]::Round((1 - ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize)) * 100, 0)
    Set-Metric 'Memory in use (%)' $memPct 'lower'
    if ($memPct -ge 90)     { Write-Result FAIL "Memory in use: $memPct%" }
    elseif ($memPct -ge 75) { Write-Result WARN "Memory in use: $memPct%" }
    else                    { Write-Result PASS "Memory in use: $memPct%" }

    $cores = (Get-CimInstance Win32_ComputerSystem).NumberOfLogicalProcessors
    $procs = Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne '_Total' -and $_.Name -ne 'Idle' } |
        Sort-Object PercentProcessorTime -Descending | Select-Object -First 5
    foreach ($p in $procs) {
        $pct = [math]::Round($p.PercentProcessorTime / $cores, 1)
        Write-Result INFO ("Top CPU:   {0,-30} {1}%" -f $p.Name, $pct)
    }
    Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 5 | ForEach-Object {
        Write-Result INFO ("Top RAM:   {0,-30} {1} MB" -f $_.ProcessName, [math]::Round($_.WorkingSet64 / 1MB))
    }

    $up = (Get-Date) - $os.LastBootUpTime
    $upText = '{0} days {1} hrs' -f $up.Days, $up.Hours
    if ($up.TotalDays -gt 7) { Write-Result WARN "Uptime: $upText - restart recommended (Fast Startup can hide restarts)" 'restart' }
    else { Write-Result PASS "Uptime: $upText" }

    $startupItems = @(Get-StartupItems)
    $enabledCount = @($startupItems | Where-Object { $_.Enabled }).Count
    Set-Metric 'Startup programs' $enabledCount 'lower'
    if ($enabledCount -gt 12) { Write-Result WARN "Startup programs: $enabledCount turned on - too many slows boot" 'startup' }
    else { Write-Result PASS "Startup programs: $enabledCount turned on" }

    $plan = (powercfg /getactivescheme) -join ' '
    $planName = 'Unknown'
    if ($plan -match '\(([^)]+)\)') { $planName = $matches[1] }
    if ($planName -match 'saver') { Write-Result WARN "Power plan: $planName - limits performance" 'powerplan' }
    else { Write-Result INFO "Power plan: $planName" }

    $md = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-MemoryDiagnostics-Results' } -MaxEvents 1 -ErrorAction SilentlyContinue
    if ($md) {
        $when = $md.TimeCreated.ToString('MMM d, yyyy')
        if ($md.Message -match 'no errors') { Write-Result PASS "Last RAM test ($when): no errors" }
        else { Write-Result FAIL "Last RAM test ($when): errors found - memory may be bad" 'memtest' }
    } else {
        Write-Result INFO 'RAM test: never run on this PC' 'memtest'
    }
}

function Test-Temperature {
    Write-Result HEAD 'Temperatures'
    $found = $false
    $zones = @(Get-CimInstance -Namespace root\wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue)
    $n = 0
    foreach ($z in $zones) {
        $c = [math]::Round(($z.CurrentTemperature / 10) - 273.15)
        if ($c -le 0 -or $c -ge 125) { continue }
        $n++; $found = $true
        if ($c -gt [int]$script:Facts['MaxTemp']) { $script:Facts['MaxTemp'] = $c }
        $msg = "Motherboard/CPU sensor ${n}: $c C"
        if ($c -ge 90)     { Write-Result FAIL "$msg - overheating (clean fans, replace thermal paste)" }
        elseif ($c -ge 80) { Write-Result WARN "$msg - running hot" }
        else               { Write-Result PASS $msg }
    }

    $smi = $null
    $cmd = Get-Command nvidia-smi -ErrorAction SilentlyContinue
    if ($cmd) { $smi = $cmd.Source }
    elseif (Test-Path "$env:SystemRoot\System32\nvidia-smi.exe") { $smi = "$env:SystemRoot\System32\nvidia-smi.exe" }
    if ($smi) {
        $t = & $smi --query-gpu=name,temperature.gpu --format=csv,noheader 2>$null
        foreach ($line in @($t)) {
            $parts = $line -split ','
            if ($parts.Count -ge 2) {
                $found = $true
                $gt = [int]($parts[1].Trim())
                if ($gt -gt [int]$script:Facts['MaxTemp']) { $script:Facts['MaxTemp'] = $gt }
                $msg = "GPU $($parts[0].Trim()): $gt C"
                if ($gt -ge 90) { Write-Result FAIL $msg } elseif ($gt -ge 82) { Write-Result WARN $msg } else { Write-Result PASS $msg }
            }
        }
    }

    foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        try {
            $rc = $d | Get-StorageReliabilityCounter -ErrorAction Stop
            if ($rc.Temperature -gt 0) {
                $found = $true
                $msg = "Drive $($d.FriendlyName): $($rc.Temperature) C"
                if ($rc.Temperature -ge 70) { Write-Result WARN "$msg - hot" } else { Write-Result PASS $msg }
            }
        } catch {}
    }

    $fans = @(Get-CimInstance Win32_Fan -ErrorAction SilentlyContinue)
    foreach ($f in $fans) { if ($f.Status -and $f.Status -ne 'OK') { Write-Result WARN "Fan reports status: $($f.Status)" } }

    if (-not $found) {
        Write-Result INFO 'This PC does not report temperatures to Windows - check with HWMonitor if overheating is suspected'
    }
}

function Test-Drivers {
    Write-Result HEAD 'Drivers / Device Manager'
    $codes = @{
        1 = 'Not configured correctly'; 3 = 'Driver may be corrupted'; 10 = 'Device cannot start'
        12 = 'Not enough resources'; 18 = 'Driver needs reinstall'; 19 = 'Registry problem'
        22 = 'Device is disabled'; 24 = 'Not present or not working'; 28 = 'Driver NOT installed'
        31 = 'Not working properly'; 39 = 'Driver corrupted or missing'; 43 = 'Device reported a problem (Code 43)'
    }
    $bad = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 -and $_.ConfigManagerErrorCode -ne 45 })
    $problems = 0
    if ($bad.Count -eq 0) {
        Write-Result PASS 'All devices have working drivers'
    } else {
        foreach ($d in $bad) {
            $name = 'Unknown device'
            if ($d.Name) { $name = $d.Name }
            $code = [int]$d.ConfigManagerErrorCode
            $desc = "Error code $code"
            if ($codes.ContainsKey($code)) { $desc = $codes[$code] }
            $lvl = 'FAIL'
            if ($code -eq 22) { $lvl = 'WARN' } else { $problems++ }
            $act = 'drivers'; if ($code -eq 22) { $act = '' }
            Write-Result $lvl "$name - $desc" $act
            if ($d.DeviceID) { Write-Result INFO "    Hardware ID: $($d.DeviceID)" }
        }
    }
    $basic = Get-CimInstance Win32_VideoController | Where-Object { $_.Name -match 'Microsoft Basic Display' }
    if ($basic) { $problems++; Write-Result FAIL 'Graphics driver missing (Microsoft Basic Display Adapter in use)' 'drivers' }
    Set-Metric 'Driver problems' $problems 'lower'
    $script:Facts['DriverProblems'] = $problems
}

function Test-Network {
    Write-Result HEAD 'Network & Internet Speed'
    $adapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })
    if ($adapters.Count -eq 0) { Write-Result FAIL 'No network adapter is connected' 'nettrouble'; return }
    foreach ($a in $adapters) {
        Write-Result INFO ("Adapter:   {0} ({1}) - link {2}" -f $a.Name, $a.InterfaceDescription, $a.LinkSpeed)
    }

    $wlan = netsh wlan show interfaces 2>$null
    $ssid = $wlan | Select-String '^\s*SSID\s*:\s*(.+)$' | Select-Object -First 1
    $sig  = $wlan | Select-String '^\s*Signal\s*:\s*(\d+)%' | Select-Object -First 1
    if ($sig) {
        $s = [int]$sig.Matches[0].Groups[1].Value
        $net = ''
        if ($ssid) { $net = " on '" + $ssid.Matches[0].Groups[1].Value.Trim() + "'" }
        if ($s -lt 40)     { Write-Result FAIL "Wi-Fi signal: $s%$net" }
        elseif ($s -lt 65) { Write-Result WARN "Wi-Fi signal: $s%$net" }
        else               { Write-Result PASS "Wi-Fi signal: $s%$net" }
    }

    $proxy = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
    if ($proxy -and $proxy.ProxyEnable -eq 1) { Write-Result WARN "A proxy server is set ($($proxy.ProxyServer)) - often adware or a scam" 'proxy' }

    Set-Status 'Pinging the internet...'
    $ping = New-Object System.Net.NetworkInformation.Ping
    $times = @(); $lost = 0
    for ($i = 0; $i -lt 10; $i++) {
        try {
            $r = $ping.Send('1.1.1.1', 2000)
            if ($r.Status -eq 'Success') { $times += $r.RoundtripTime } else { $lost++ }
        } catch { $lost++ }
        [System.Windows.Forms.Application]::DoEvents()
    }
    if ($times.Count -eq 0) { Write-Result FAIL 'No internet connection (ping to 1.1.1.1 failed)' 'nettrouble'; return }
    $avg = [math]::Round(($times | Measure-Object -Average).Average)
    Set-Metric 'Ping (ms)' $avg 'lower'
    if ($avg -gt 100) { Write-Result WARN "Ping: $avg ms (high)" } else { Write-Result PASS "Ping: $avg ms" }
    $lossPct = $lost * 10
    if ($lossPct -ge 20)    { Write-Result FAIL "Packet loss: $lossPct%" }
    elseif ($lossPct -gt 0) { Write-Result WARN "Packet loss: $lossPct%" }
    else                    { Write-Result PASS 'Packet loss: 0%' }

    try { [void][System.Net.Dns]::GetHostAddresses('www.google.com'); Write-Result PASS 'DNS is resolving names' }
    catch { Write-Result FAIL 'DNS lookup failed - websites will not load' 'dns' }

    Set-Status 'Testing download speed (25 MB)...'
    try {
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent', 'EF-PC-Checkup')
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $data = $wc.DownloadData('https://speed.cloudflare.com/__down?bytes=25000000')
        $sw.Stop()
        $mbps = [math]::Round(($data.Length * 8) / $sw.Elapsed.TotalSeconds / 1e6, 1)
        Set-Metric 'Download speed (Mbps)' $mbps 'higher'
        if ($mbps -lt 10)     { Write-Result FAIL "Download speed: $mbps Mbps" }
        elseif ($mbps -lt 25) { Write-Result WARN "Download speed: $mbps Mbps" }
        else                  { Write-Result PASS "Download speed: $mbps Mbps" }
    } catch { Write-Result WARN "Download test failed: $($_.Exception.Message)" }

    Set-Status 'Testing upload speed (10 MB)...'
    try {
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent', 'EF-PC-Checkup')
        $payload = New-Object byte[] 10000000
        $sw = [Diagnostics.Stopwatch]::StartNew()
        [void]$wc.UploadData('https://speed.cloudflare.com/__up', 'POST', $payload)
        $sw.Stop()
        $upMbps = [math]::Round(($payload.Length * 8) / $sw.Elapsed.TotalSeconds / 1e6, 1)
        if ($upMbps -lt 3) { Write-Result WARN "Upload speed: $upMbps Mbps" } else { Write-Result PASS "Upload speed: $upMbps Mbps" }
    } catch { Write-Result WARN "Upload test failed: $($_.Exception.Message)" }
}

function Test-Storage {
    Write-Result HEAD 'Storage / Hard Drive'
    foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        $size = [math]::Round($d.Size / 1GB)
        $line = "{0} - {1} GB {2} ({3})" -f $d.FriendlyName, $size, $d.MediaType, $d.BusType
        if ("$($d.HealthStatus)" -eq 'Healthy') { Write-Result PASS "$line - Healthy" }
        else { Write-Result FAIL "$line - Health: $($d.HealthStatus)" 'drive'; $script:Facts['DriveFail'] = $true }
        if ("$($d.MediaType)" -eq 'HDD') { $script:Facts['HDD'] = $true; Write-Result WARN '    Spinning hard drive - an SSD upgrade would make this PC much faster' }
        try {
            $rc = $d | Get-StorageReliabilityCounter -ErrorAction Stop
            if ($rc.Wear -gt 0) {
                if ($rc.Wear -ge 80)     { Write-Result FAIL "    SSD wear: $($rc.Wear)% used" }
                elseif ($rc.Wear -ge 50) { Write-Result WARN "    SSD wear: $($rc.Wear)% used" }
                else                     { Write-Result INFO "    SSD wear: $($rc.Wear)% used" }
            }
            if ($rc.ReadErrorsUncorrected -gt 0) { Write-Result WARN "    Uncorrected read errors: $($rc.ReadErrorsUncorrected)" 'drive' }
        } catch {}
    }

    $smart = @(Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction SilentlyContinue)
    if ($smart.Count -gt 0) {
        $failing = @($smart | Where-Object { $_.PredictFailure })
        if ($failing.Count -gt 0) { $script:Facts['DriveFail'] = $true; Write-Result FAIL 'SMART is predicting drive failure - back up data NOW' 'drive' }
        else { Write-Result PASS 'SMART: no drive failure predicted' }
    }

    foreach ($v in @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3')) {
        if (-not $v.Size) { continue }
        $freeGB = [math]::Round($v.FreeSpace / 1GB, 1)
        $pct = [math]::Round($v.FreeSpace / $v.Size * 100)
        if ($v.DeviceID -eq $env:SystemDrive) { Set-Metric "Free space on $($v.DeviceID) (GB)" $freeGB 'higher'; if ($pct -lt 15) { $script:Facts['LowSpace'] = $true } }
        $msg = "Drive $($v.DeviceID) free space: $freeGB GB ($pct%)"
        if ($pct -lt 5)      { Write-Result FAIL $msg 'cleaner' }
        elseif ($pct -lt 15) { Write-Result WARN $msg 'cleaner' }
        else                 { Write-Result PASS $msg }
    }
}

function Test-JunkFiles {
    Write-Result HEAD 'Junk Files'
    Set-Status 'Measuring junk files (can take a minute)...'
    $total = 0
    foreach ($t in $script:CleanTargets) {
        if ($t.Recycle) { continue }
        $b = Get-CleanSize $t
        $total += $b
        if ($b -ge 50MB) { Write-Result INFO ("{0,-42} {1}" -f $t.Name, (Format-Size $b)) }
        [System.Windows.Forms.Application]::DoEvents()
    }
    $gb = [math]::Round($total / 1GB, 2)
    Set-Metric 'Junk files (GB)' $gb 'lower'
    if ($gb -ge 5) { Write-Result WARN "Junk files total: $gb GB" 'cleaner' }
    else           { Write-Result PASS "Junk files total: $gb GB" }

    $bin = Get-FolderSize "$env:SystemDrive\`$Recycle.Bin"
    if ($bin -ge 500MB) { Write-Result INFO "Recycle Bin: $(Format-Size $bin) (customer files - ask before emptying)" }
    if (Test-Path "$env:SystemDrive\Windows.old") {
        Write-Result WARN 'Old Windows install (Windows.old) found - frees space when removed' 'winold'
    }
}

function Test-Bloatware {
    Write-Result HEAD 'Bloatware & Scam Check'
    Set-Status 'Scanning installed programs...'
    $installed = @(Get-InstalledApps)
    $count = 0
    foreach ($app in $installed) {
        $prog = $app.DisplayName
        switch (Get-BloatKind $prog) {
            'remote' { $count++; $script:Facts['Remote'] = $true; Write-Result FAIL "Remote access program: $prog - ask the customer if THEY installed it (scammers use these)" 'bloat' }
            'pup'    { $count++; Write-Result WARN "Unwanted / scareware program: $prog" 'bloat' }
            'trial'  { $count++; Write-Result WARN "Trial or bundled software: $prog - remove if the customer doesn't use it" 'bloat' }
        }
    }
    foreach ($p in @(Get-AppxPackage -ErrorAction SilentlyContinue)) {
        foreach ($pat in $script:AppxBloat) {
            if ($p.Name -like "*$pat*") { $count++; Write-Result WARN "Bundled Store app: $(Get-AppxFriendly $p.Name)" 'bloat'; break }
        }
    }
    Set-Metric 'Unwanted programs' $count 'lower'
    $script:Facts['Unwanted'] = $count
    if ($count -eq 0) { Write-Result PASS "No known bloatware or remote access programs ($($installed.Count) programs scanned)" }
    else { Write-Result INFO 'Remove them with Fixes tab > Remove programs' }

    $hosts = "$env:SystemRoot\System32\drivers\etc\hosts"
    if (Test-Path $hosts) {
        $entries = @(Get-Content $hosts -ErrorAction SilentlyContinue | Where-Object { $_.Trim() -and -not $_.Trim().StartsWith('#') })
        if ($entries.Count -gt 0) { Write-Result WARN "Hosts file has $($entries.Count) custom entries - can be used to hijack websites" 'hosts' }
        else { Write-Result PASS 'Hosts file is clean' }
    }
    Write-BrowserExtensions
}

function Test-Battery {
    Write-Result HEAD 'Battery'
    $bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $bat) { Write-Result INFO 'No battery found (desktop PC)'; return }
    $design = (Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction SilentlyContinue | Select-Object -First 1).DesignedCapacity
    $full   = (Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue | Select-Object -First 1).FullChargedCapacity
    $cycles = (Get-CimInstance -Namespace root\wmi -ClassName BatteryCycleCount -ErrorAction SilentlyContinue | Select-Object -First 1).CycleCount
    if ($design -and $full) {
        $health = [math]::Round($full / $design * 100)
        Set-Metric 'Battery health (%)' $health 'higher'
        $script:Facts['BatteryHealth'] = $health
        $msg = "Battery health: $health% of original capacity ($full / $design mWh)"
        if ($health -lt 60)     { Write-Result FAIL "$msg - replace battery" }
        elseif ($health -lt 80) { Write-Result WARN $msg }
        else                    { Write-Result PASS $msg }
    } else {
        Write-Result INFO 'Could not read battery capacity - see the saved battery report'
    }
    if ($cycles) { Write-Result INFO "Charge cycles: $cycles" }
    Write-Result INFO "Current charge: $($bat.EstimatedChargeRemaining)%"
    try {
        $path = Join-Path $env:TEMP 'ef-battery-report.html'
        powercfg /batteryreport /output "$path" | Out-Null
        if (Test-Path $path) {
            $script:BatteryReportHtml = Get-Content -LiteralPath $path -Raw
            Write-Result INFO 'Full Windows battery report will be saved with the reports'
        }
    } catch {}
}

function Test-WindowsSecurity {
    Write-Result HEAD 'Windows & Security'
    $lic = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($lic -and $lic.LicenseStatus -eq 1) { Write-Result PASS 'Windows is activated' }
    elseif ($lic) { Write-Result WARN 'Windows is NOT activated' 'activation'; $script:Facts['NotActivated'] = $true }
    else { Write-Result INFO 'Could not check activation' }

    $avs = @(Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction SilentlyContinue)
    foreach ($a in $avs) { Write-Result INFO "Antivirus installed: $($a.displayName)" }
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        if ($mp.RealTimeProtectionEnabled) { Write-Result PASS 'Windows Defender real-time protection is ON' }
        elseif ($avs.Count -gt 1) { Write-Result INFO 'Defender is off (another antivirus is handling protection)' }
        else { Write-Result WARN 'Windows Defender real-time protection is OFF' 'protect' }
        if ($mp.RealTimeProtectionEnabled -and $mp.AntivirusSignatureAge -gt 7) { Write-Result WARN "Virus definitions are $($mp.AntivirusSignatureAge) days old" 'defs' }
    } catch {
        if ($avs.Count -eq 0) { Write-Result WARN 'No antivirus detected' 'protect' }
    }

    $fw = @(Get-NetFirewallProfile -ErrorAction SilentlyContinue)
    $off = @($fw | Where-Object { "$($_.Enabled)" -ne 'True' })
    if ($fw.Count -eq 0) { Write-Result INFO 'Could not check firewall' }
    elseif ($off.Count -eq 0) { Write-Result PASS 'Firewall is ON for all networks' }
    else { Write-Result WARN ("Firewall is OFF for: " + (($off | ForEach-Object { $_.Name }) -join ', ')) 'protect' }

    try {
        $hf = Get-HotFix -ErrorAction Stop | Where-Object { $_.InstalledOn } | Sort-Object InstalledOn -Descending | Select-Object -First 1
        if ($hf) {
            $days = ((Get-Date) - $hf.InstalledOn).Days
            if ($days -gt 60) { Write-Result WARN "Last Windows update installed $days days ago" 'updates' }
            else { Write-Result PASS "Last Windows update installed $days days ago" }
        }
    } catch { Write-Result INFO 'Could not check Windows Update history' }

    if ($script:Online) {
        try {
            $req = [System.Net.WebRequest]::Create('https://www.microsoft.com')
            $req.Method = 'HEAD'; $req.Timeout = 5000
            $resp = $req.GetResponse()
            $netTime = [datetime]::Parse($resp.Headers['Date']).ToUniversalTime()
            $resp.Close()
            $off = [math]::Round(([datetime]::UtcNow - $netTime).TotalMinutes)
            if ([math]::Abs($off) -ge 3) { Write-Result WARN "Clock is off by $([math]::Abs($off)) minutes - causes website and sign-in errors" 'time' }
            else { Write-Result PASS 'Clock is correct' }
        } catch {}
    }
    $pending = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
               (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
    if ($pending) { Write-Result WARN 'A restart is pending to finish updates' 'restart' }
}

function Test-Win11Ready {
    Write-Result HEAD 'Windows 11 Readiness'
    $os = Get-CimInstance Win32_OperatingSystem
    if ([int]$os.BuildNumber -ge 22000) { Write-Result PASS "Already running Windows 11 ($($os.Caption))"; return }
    $ready = $true

    try {
        $tpm = Get-CimInstance -Namespace root\cimv2\security\microsofttpm -ClassName Win32_Tpm -ErrorAction Stop | Select-Object -First 1
        if (-not $tpm) { Write-Result FAIL 'TPM: not found (may be turned off in BIOS - look for PTT / fTPM)'; $ready = $false }
        elseif ("$($tpm.SpecVersion)" -match '^2\.0') { Write-Result PASS 'TPM 2.0: yes' }
        else { Write-Result FAIL "TPM: version $($tpm.SpecVersion) - 2.0 required"; $ready = $false }
    } catch { Write-Result WARN 'TPM: could not check (run as Administrator)' }

    try {
        if (Confirm-SecureBootUEFI -ErrorAction Stop) { Write-Result PASS 'Secure Boot: on' }
        else { Write-Result WARN 'Secure Boot: supported but OFF - turn on in BIOS' }
    } catch {
        if ($_.Exception -is [System.PlatformNotSupportedException]) {
            Write-Result FAIL 'Secure Boot: not supported - PC is in Legacy BIOS mode (needs UEFI / MBR2GPT)'; $ready = $false
        } else { Write-Result WARN 'Secure Boot: could not check (run as Administrator)' }
    }

    $ramGB = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
    if ($ramGB -ge 3.8) { Write-Result PASS "RAM: $ramGB GB (4 GB needed)" } else { Write-Result FAIL "RAM: $ramGB GB - 4 GB needed"; $ready = $false }

    $sys = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    $diskGB = [math]::Round($sys.Size / 1GB)
    if ($diskGB -ge 64) { Write-Result PASS "Drive: $diskGB GB (64 GB needed)" } else { Write-Result FAIL "Drive: $diskGB GB - 64 GB needed"; $ready = $false }

    $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
    $verdict = 'unknown'
    if ($cpu -match 'Core\(TM\) Ultra|Core Ultra|Core\(TM\) [3579] ') { $verdict = 'yes' }
    elseif ($cpu -match 'i[3579]-(\d{4,5})') {
        $num = $matches[1]
        if ($num.Length -eq 5) { $gen = [int]$num.Substring(0, 2) } else { $gen = [int]$num.Substring(0, 1) }
        if ($gen -ge 8) { $verdict = 'yes' } else { $verdict = 'no' }
    }
    elseif ($cpu -match 'Ryzen.*?\s(\d)\d{3}') {
        if ([int]$matches[1] -ge 2) { $verdict = 'yes' } else { $verdict = 'no' }
    }
    switch ($verdict) {
        'yes'   { Write-Result PASS "CPU: $cpu - likely supported" }
        'no'    { Write-Result FAIL "CPU: $cpu - too old for Windows 11"; $ready = $false }
        default { Write-Result WARN "CPU: $cpu - check Microsoft's supported CPU list" }
    }

    if ($ready) { Write-Result PASS 'This PC looks ready for a Windows 11 upgrade' }
    else { Write-Result WARN 'Not ready for Windows 11 as-is (see above)' }
}

function Test-BitLocker {
    Write-Result HEAD 'BitLocker / Encryption'
    $drive = $env:SystemDrive
    try {
        $bl = Get-BitLockerVolume -MountPoint $drive -ErrorAction Stop
        $prot = "$($bl.ProtectionStatus)"
        $vol = "$($bl.VolumeStatus)"
        if ($prot -eq 'On') {
            Write-Result WARN "BitLocker is ON for $drive - get the recovery key BEFORE drive, motherboard, BIOS or Windows reset work"
            Write-Result INFO '    Customer can find the key at aka.ms/myrecoverykey (their Microsoft account)'
        } elseif ($vol -eq 'FullyDecrypted') {
            Write-Result PASS "BitLocker is off - $drive is not encrypted"
        } else {
            Write-Result WARN "Drive $drive is $vol but protection is $prot - check before hardware work"
        }
    } catch {
        $m = (manage-bde -status $drive 2>$null) -join ' '
        if ($m -match 'Protection On') { Write-Result WARN "BitLocker is ON for $drive - get the recovery key BEFORE hardware work" }
        elseif ($m -match 'Fully Decrypted') { Write-Result PASS "BitLocker is off - $drive is not encrypted" }
        else { Write-Result INFO 'Could not check BitLocker (run as Administrator)' }
    }
}

function Test-Crashes {
    Write-Result HEAD 'Crash History (last 30 days)'
    $since = (Get-Date).AddDays(-30)
    $bsod  = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $since } -ErrorAction SilentlyContinue)
    $dirty = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41; StartTime = $since } -ErrorAction SilentlyContinue)
    $apps  = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000; StartTime = $since } -ErrorAction SilentlyContinue)

    $script:Facts['BSOD'] = $bsod.Count
    if ($bsod.Count -gt 0) {
        Write-Result FAIL ("Blue screen crashes: {0} (last on {1})" -f $bsod.Count, $bsod[0].TimeCreated.ToString('MMM d h:mm tt')) 'bsod'
        foreach ($b in @((Get-BsodSummary 30).Items)) {
            Write-Result INFO ("    {0} x{1}: likely {2}" -f $b.Name, $b.Count, $b.Cause) $b.Action
        }
    }
    else { Write-Result PASS 'Blue screen crashes: none' }
    if ($dirty.Count -gt 0) { Write-Result WARN ("Unexpected shutdowns / power losses: {0}" -f $dirty.Count) }
    else { Write-Result PASS 'Unexpected shutdowns: none' }
    if ($apps.Count -gt 20) { Write-Result WARN "Program crashes: $($apps.Count)" }
    else { Write-Result INFO "Program crashes: $($apps.Count)" }
    if ($apps.Count -gt 0) {
        $top = $apps | ForEach-Object { if ($_.Properties.Count -gt 0) { $_.Properties[0].Value } } |
            Group-Object | Sort-Object Count -Descending | Select-Object -First 3
        foreach ($t in $top) { Write-Result INFO ("    {0} crashed {1} time(s)" -f $t.Name, $t.Count) }
    }
}

# ================================================================== BEFORE / AFTER
function Save-Snapshot {
    $folder = Join-Path (Get-ReportFolder) 'Snapshots'
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    $path = Join-Path $folder ((Get-TicketKey) + '-checkin.json')
    $obj = [pscustomobject]@{
        Date    = (Get-Date -Format 'MMM d, yyyy h:mm tt')
        Ticket  = $ticketBox.Text.Trim()
        Metrics = @($script:Metrics.Values)
    }
    $obj | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $path -Encoding UTF8
    Write-Result INFO "Check-in snapshot saved - run again in Pickup mode to show before & after"
}

function Compare-Snapshot {
    $path = Join-Path (Join-Path (Get-ReportFolder) 'Snapshots') ((Get-TicketKey) + '-checkin.json')
    Write-Result HEAD 'Before & After'
    if (-not (Test-Path -LiteralPath $path)) {
        Write-Result WARN "No check-in snapshot found for $(Get-TicketKey) - run a Check-in checkup on this computer first"
        return
    }
    $before = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
    Write-Result INFO "Compared with check-in on $($before.Date)"
    foreach ($m in @($before.Metrics)) {
        if (-not $script:Metrics.Contains($m.Name)) { continue }
        $was = [double]$m.Value
        $now = [double]$script:Metrics[$m.Name].Value
        $better = (($m.Better -eq 'lower') -and ($now -lt $was)) -or (($m.Better -eq 'higher') -and ($now -gt $was))
        $text = "{0}: {1} -> {2}" -f $m.Name, $was, $now
        # benchmarks wobble a few percent from run to run - small changes count as the same
        $noisy = ($m.Name -match 'Speed score|Processor score|speed \(MB/s\)|Startup time') -and $was -ne 0 -and ([math]::Abs($now - $was) / [math]::Abs($was)) -lt 0.05
        if ($now -eq $was -or $noisy) { $st = 'INFO'; $word = 'Same' }
        elseif ($better)   { $st = 'PASS'; $word = 'Better' }
        else               { $st = 'WARN'; $word = 'Worse' }
        Write-Result $st "$text ($word)"
        [void]$script:Compare.Add([pscustomobject]@{ Name = $m.Name; Before = $was; After = $now; Result = $word })
    }
}

# ================================================================== HARDWARE TESTS
function Add-HwResult([string]$Name, [string]$Detail) {
    $msg = "Did the $Name test pass?"
    if ($Detail) { $msg += "`r`n`r`n$Detail" }
    $msg += "`r`n`r`nYes = Pass     No = Fail     Cancel = Skip"
    $r = $script:Ask.Show($msg, "Electronic Fix - $Name", 'YesNoCancel', 'Question')
    if ("$r" -eq 'Cancel') { return }
    $status = 'PASS'; $note = ''
    if ("$r" -eq 'No') {
        $status = 'FAIL'
        $note = [Microsoft.VisualBasic.Interaction]::InputBox("What was wrong with the $Name? (optional)", 'Electronic Fix', '')
    }
    $text = $Name
    if ($Detail) { $text += " - $Detail" }
    if ($note) { $text += " - $note" }
    $old = @($script:HwResults | Where-Object { $_.Name -eq $Name })
    foreach ($o in $old) { $script:HwResults.Remove($o) }
    [void]$script:HwResults.Add([pscustomobject]@{ Name = $Name; Status = $status; Text = $text })
    if ($script:LastHead -ne 'Hardware Tests') { Write-Line HEAD 'Hardware Tests' }
    Write-Line $status $text
}

function Show-KeyboardTest {
    $layout = @(
        'Esc:Escape F1:F1 F2:F2 F3:F3 F4:F4 F5:F5 F6:F6 F7:F7 F8:F8 F9:F9 F10:F10 F11:F11 F12:F12 PrtSc:PrintScreen Del:Delete',
        '`:Oemtilde 1:D1 2:D2 3:D3 4:D4 5:D5 6:D6 7:D7 8:D8 9:D9 0:D0 -:OemMinus =:Oemplus Back:Back:2',
        'Tab:Tab:1.5 Q:Q W:W E:E R:R T:T Y:Y U:U I:I O:O P:P [:OemOpenBrackets ]:Oem6 \:Oem5:1.5',
        'Caps:Capital:1.75 A:A S:S D:D F:F G:G H:H J:J K:K L:L `;:Oem1 '':Oem7 Enter:Return:2.25',
        'Shift:LShiftKey:2.25 Z:Z X:X C:C V:V B:B N:N M:M ,:Oemcomma .:OemPeriod /:OemQuestion Shift:RShiftKey:2.75',
        'Ctrl:LControlKey:1.5 Win:LWin:1.25 Alt:LMenu:1.25 Space:Space:5.5 Alt:RMenu:1.25 Ctrl:RControlKey:1.5 Left:Left Up:Up Down:Down Right:Right'
    )
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Keyboard Test - press every key (Fn keys and laptop extras show under "Last key")'
    $f.Size = New-Object System.Drawing.Size(980, 470)
    $f.StartPosition = 'CenterScreen'
    $f.BackColor = [System.Drawing.Color]::White
    $f.KeyPreview = $true

    $state = @{ Labels = @{}; Total = 0; Done = 0 }
    $unit = 56
    $y = 16
    foreach ($row in $layout) {
        $x = 16
        foreach ($entry in ($row -split ' ')) {
            $parts = $entry -split ':'
            $label = $parts[0] -replace '^`', ''
            if ($parts[0] -eq '`') { $label = '`' }
            $keyName = $parts[1]
            $w = 1.0
            if ($parts.Count -ge 3) { $w = [double]$parts[2] }
            $lbl = New-Object System.Windows.Forms.Label
            $lbl.Text = $label
            $lbl.TextAlign = 'MiddleCenter'
            $lbl.BorderStyle = 'FixedSingle'
            $lbl.BackColor = [System.Drawing.Color]::FromArgb(235, 235, 235)
            $lbl.Size = New-Object System.Drawing.Size([int]($w * $unit - 4), 48)
            $lbl.Location = New-Object System.Drawing.Point($x, $y)
            $f.Controls.Add($lbl)
            $code = [int]([System.Windows.Forms.Keys]$keyName)
            $state.Labels[$code] = $lbl
            $state.Total++
            $x += [int]($w * $unit)
        }
        $y += 54
    }

    $info = New-Object System.Windows.Forms.Label
    $info.AutoSize = $true
    $info.Font = New-Object System.Drawing.Font('Segoe UI', 11)
    $info.Location = New-Object System.Drawing.Point(16, ($y + 8))
    $info.Text = "0 of $($state.Total) keys tested.   Last key: -"
    $f.Controls.Add($info)

    $done = New-Object System.Windows.Forms.Button
    $done.Text = 'Done'
    $done.TabStop = $false
    $done.Size = New-Object System.Drawing.Size(100, 34)
    $done.Location = New-Object System.Drawing.Point(840, ($y + 4))
    $done.Add_Click({ $f.Close() })
    $f.Controls.Add($done)

    $sink = New-Object System.Windows.Forms.TextBox
    $sink.Location = New-Object System.Drawing.Point(-200, -200)
    $sink.Size = New-Object System.Drawing.Size(10, 10)
    $sink.Add_PreviewKeyDown({ $_.IsInputKey = $true })
    $f.Controls.Add($sink)

    $mark = {
        param($code)
        if ($state.Labels.ContainsKey($code)) {
            $l = $state.Labels[$code]
            if ($l.Tag -ne 'done') {
                $l.Tag = 'done'
                $l.BackColor = [System.Drawing.Color]::FromArgb(0, 150, 60)
                $l.ForeColor = [System.Drawing.Color]::White
                $state.Done++
            }
        }
    }
    $handler = {
        param($sender, $e)
        $code = [int]$e.KeyCode
        $sideKeys = @{ 16 = @(160, 161); 17 = @(162, 163); 18 = @(164, 165) }
        if ($sideKeys.ContainsKey($code) -and $script:HasKeyState) {
            foreach ($vk in $sideKeys[$code]) {
                if (([EFKeys]::GetAsyncKeyState($vk) -band 0x8000) -ne 0) { & $mark $vk }
            }
        } else {
            & $mark $code
        }
        $info.Text = "$($state.Done) of $($state.Total) keys tested.   Last key: $($e.KeyCode)"
        $e.Handled = $true
        $e.SuppressKeyPress = $true
    }
    $f.Add_KeyDown($handler)
    $f.Add_KeyUp({ param($s, $e) if ($e.KeyCode -eq 'PrintScreen') { & $handler $s $e } else { $e.Handled = $true } })
    $f.Add_Shown({ $sink.Focus() })
    [void]$f.ShowDialog()

    $missing = @()
    foreach ($k in $state.Labels.Keys) { if ($state.Labels[$k].Tag -ne 'done') { $missing += $state.Labels[$k].Text } }
    $detail = "$($state.Done) of $($state.Total) keys worked"
    if ($missing.Count -gt 0 -and $missing.Count -le 15) { $detail += " (not pressed: " + ($missing -join ' ') + ")" }
    Add-HwResult 'Keyboard' $detail
}

function Show-ScreenTest {
    $colors = @(
        [System.Drawing.Color]::FromArgb(255, 0, 0), [System.Drawing.Color]::FromArgb(0, 255, 0),
        [System.Drawing.Color]::FromArgb(0, 0, 255), [System.Drawing.Color]::White,
        [System.Drawing.Color]::Black, [System.Drawing.Color]::FromArgb(128, 128, 128)
    )
    $state = @{ i = 0 }
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'
    $f.WindowState = 'Maximized'
    $f.TopMost = $true
    $f.BackColor = $colors[0]
    $f.KeyPreview = $true
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = '  Look for dead pixels, lines, spots or uneven backlight.   Click or press Space for the next colour.   Esc = finish.  '
    $lbl.AutoSize = $true
    $lbl.Font = New-Object System.Drawing.Font('Segoe UI', 14)
    $lbl.BackColor = [System.Drawing.Color]::Black
    $lbl.ForeColor = [System.Drawing.Color]::White
    $lbl.Location = New-Object System.Drawing.Point(30, 30)
    $f.Controls.Add($lbl)
    $next = {
        $lbl.Visible = $false
        $state.i++
        if ($state.i -ge $colors.Count) { $f.Close() } else { $f.BackColor = $colors[$state.i] }
    }
    $f.Add_Click($next)
    $lbl.Add_Click($next)
    $f.Add_KeyDown({ param($s, $e) if ($e.KeyCode -eq 'Escape') { $f.Close() } else { & $next } })
    $f.Add_Shown({ [System.Windows.Forms.Cursor]::Hide() })
    $f.Add_FormClosed({ [System.Windows.Forms.Cursor]::Show() })
    [void]$f.ShowDialog()
    Add-HwResult 'Screen' ''
}

function Show-CameraTest {
    $cams = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.PNPClass -eq 'Camera' -or $_.PNPClass -eq 'Image' })
    $detail = 'No camera detected by Windows'
    if ($cams.Count -gt 0) { $detail = 'Camera: ' + (($cams | ForEach-Object { $_.Name }) -join ', ') }
    try { Start-Process 'microsoft.windows.camera:' -ErrorAction Stop } catch {}
    [void]$script:Ask.Show("The Windows Camera app is opening.`r`n`r`nCheck the picture is clear, then close the Camera app and click OK.`r`n`r`n$detail", 'Webcam Test')
    Add-HwResult 'Webcam' $detail
}

function Show-MicTest {
    $mics = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.PNPClass -eq 'AudioEndpoint' -and $_.Name -match 'Microphone|Mic|Input' })
    $detail = ''
    if ($mics.Count -gt 0) { $detail = 'Mic: ' + (($mics | ForEach-Object { $_.Name }) -join ', ') }
    try { Start-Process 'ms-settings:sound' -ErrorAction Stop } catch {}
    [void]$script:Ask.Show("Sound settings are opening.`r`n`r`nUnder Input, pick the microphone and talk - the volume bar should move (or use 'Test your microphone').`r`n`r`nClick OK when done.", 'Microphone Test')
    Add-HwResult 'Microphone' $detail
}

function New-ToneWav([int]$Mask, [int]$Freq) {
    $rate = 44100
    $n = $rate
    $dataLen = $n * 4
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes('RIFF'))
    $bw.Write([int](36 + $dataLen))
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes('WAVEfmt '))
    $bw.Write([int]16); $bw.Write([int16]1); $bw.Write([int16]2)
    $bw.Write([int]$rate); $bw.Write([int]($rate * 4)); $bw.Write([int16]4); $bw.Write([int16]16)
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes('data'))
    $bw.Write([int]$dataLen)
    $samples = New-Object int16[] ($n * 2)
    $step = 2 * [math]::PI * $Freq / $rate
    for ($i = 0; $i -lt $n; $i++) {
        $amp = [math]::Min(1.0, [math]::Min($i / 2000.0, ($n - $i) / 2000.0))
        $v = [int16]([math]::Sin($step * $i) * 14000 * $amp)
        if ($Mask -band 1) { $samples[2 * $i] = $v }
        if ($Mask -band 2) { $samples[2 * $i + 1] = $v }
    }
    $bytes = New-Object byte[] ($dataLen)
    [System.Buffer]::BlockCopy($samples, 0, $bytes, 0, $dataLen)
    $bw.Write($bytes)
    $bw.Flush()
    return ,$ms.ToArray()
}

function Show-SpeakerTest {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Speaker Test'
    $f.Size = New-Object System.Drawing.Size(420, 260)
    $f.StartPosition = 'CenterScreen'
    $f.BackColor = [System.Drawing.Color]::White
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = 'Turn the volume up. Each button plays a 1-second tone. Listen for crackling or a dead side.'
    $lbl.Size = New-Object System.Drawing.Size(380, 44)
    $lbl.Location = New-Object System.Drawing.Point(16, 12)
    $f.Controls.Add($lbl)
    $cache = @{}
    $play = {
        param($mask, $freq)
        Set-Status 'Playing tone...'
        if (-not $cache.ContainsKey($mask)) { $cache[$mask] = New-ToneWav $mask $freq }
        $bytes = $cache[$mask]
        $stream = New-Object System.IO.MemoryStream(, $bytes)
        $sp = New-Object System.Media.SoundPlayer($stream)
        $sp.PlaySync()
        $sp.Dispose()
        Set-Status 'Ready.'
    }
    $bL = New-Object System.Windows.Forms.Button; $bL.Text = 'LEFT'; $bL.Size = New-Object System.Drawing.Size(110, 50); $bL.Location = New-Object System.Drawing.Point(16, 70)
    $bR = New-Object System.Windows.Forms.Button; $bR.Text = 'RIGHT'; $bR.Size = New-Object System.Drawing.Size(110, 50); $bR.Location = New-Object System.Drawing.Point(146, 70)
    $bB = New-Object System.Windows.Forms.Button; $bB.Text = 'BOTH'; $bB.Size = New-Object System.Drawing.Size(110, 50); $bB.Location = New-Object System.Drawing.Point(276, 70)
    $bL.Add_Click({ & $play 1 440 })
    $bR.Add_Click({ & $play 2 660 })
    $bB.Add_Click({ & $play 3 523 })
    $bD = New-Object System.Windows.Forms.Button; $bD.Text = 'Done'; $bD.Size = New-Object System.Drawing.Size(100, 34); $bD.Location = New-Object System.Drawing.Point(286, 160)
    $bD.Add_Click({ $f.Close() })
    $f.Controls.AddRange(@($bL, $bR, $bB, $bD))
    [void]$f.ShowDialog()
    Add-HwResult 'Speakers' ''
}

function Get-UsbDeviceIds {
    @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue |
        Where-Object { $_.PNPDeviceID -like 'USB\VID*' -and $_.PNPDeviceID -notlike '*&MI_*' })
}

function Show-UsbTest {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'USB Port Test'
    $f.Size = New-Object System.Drawing.Size(560, 440)
    $f.StartPosition = 'CenterScreen'
    $f.BackColor = [System.Drawing.Color]::White
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = "Plug a flash drive (or mouse) into each USB port, one at a time.`r`nWait for it to appear below, unplug it, then move to the next port."
    $lbl.Size = New-Object System.Drawing.Size(520, 44)
    $lbl.Location = New-Object System.Drawing.Point(16, 12)
    $f.Controls.Add($lbl)
    $list = New-Object System.Windows.Forms.ListBox
    $list.Font = New-Object System.Drawing.Font('Segoe UI', 11)
    $list.Size = New-Object System.Drawing.Size(510, 260)
    $list.Location = New-Object System.Drawing.Point(16, 64)
    $f.Controls.Add($list)
    $bD = New-Object System.Windows.Forms.Button; $bD.Text = 'Done'; $bD.Size = New-Object System.Drawing.Size(100, 34); $bD.Location = New-Object System.Drawing.Point(426, 340)
    $bD.Add_Click({ $f.Close() })
    $f.Controls.Add($bD)

    $state = @{ Known = @{}; Count = 0 }
    foreach ($d in (Get-UsbDeviceIds)) { $state.Known[$d.PNPDeviceID] = $true }
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 2000
    $timer.Add_Tick({
        $now = Get-UsbDeviceIds
        $ids = @{}
        foreach ($d in $now) {
            $ids[$d.PNPDeviceID] = $true
            if (-not $state.Known.ContainsKey($d.PNPDeviceID)) {
                $state.Known[$d.PNPDeviceID] = $true
                $state.Count++
                [void]$list.Items.Add(("Port {0}: WORKING - {1}" -f $state.Count, $d.Name))
                $list.TopIndex = $list.Items.Count - 1
            }
        }
        foreach ($k in @($state.Known.Keys)) { if (-not $ids.ContainsKey($k)) { $state.Known.Remove($k) } }
    })
    $timer.Start()
    [void]$f.ShowDialog()
    $timer.Stop()
    $timer.Dispose()
    Add-HwResult 'USB ports' "$($state.Count) port(s) detected a device"
}

function Show-TouchTest {
    $touch = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.Name -match 'touch screen' })
    $detail = 'No touchscreen (touchpad / mouse only)'
    if ($touch.Count -gt 0) { $detail = 'Touchscreen detected' }

    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Touchpad / Touchscreen Test'
    $f.WindowState = 'Maximized'
    $f.BackColor = [System.Drawing.Color]::White
    $top = New-Object System.Windows.Forms.Panel
    $top.Dock = 'Top'; $top.Height = 46; $top.BackColor = [System.Drawing.Color]::FromArgb(245, 245, 245)
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = 'Move the pointer over the whole screen (gray line). Click-and-drag or drag a finger to draw (red). Look for dead spots or jumpy lines.'
    $lbl.AutoSize = $true; $lbl.Location = New-Object System.Drawing.Point(12, 14)
    $top.Controls.Add($lbl)
    $bClear = New-Object System.Windows.Forms.Button; $bClear.Text = 'Clear'; $bClear.Size = New-Object System.Drawing.Size(80, 30); $bClear.Anchor = 'Top,Right'
    $bDone = New-Object System.Windows.Forms.Button; $bDone.Text = 'Done'; $bDone.Size = New-Object System.Drawing.Size(80, 30); $bDone.Anchor = 'Top,Right'
    $top.Controls.AddRange(@($bClear, $bDone))

    $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $bmp = New-Object System.Drawing.Bitmap($scr.Width, $scr.Height)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $gridPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(230, 230, 230), 1)
    $movePen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(150, 150, 150), 2)
    $drawPen = New-Object System.Drawing.Pen($EFRed, 5)
    $drawPen.StartCap = 'Round'; $drawPen.EndCap = 'Round'
    $reset = {
        $g.Clear([System.Drawing.Color]::White)
        for ($x = 0; $x -lt $scr.Width; $x += 80) { $g.DrawLine($gridPen, $x, 0, $x, $scr.Height) }
        for ($y = 0; $y -lt $scr.Height; $y += 80) { $g.DrawLine($gridPen, 0, $y, $scr.Width, $y) }
    }
    & $reset

    $pb = New-Object System.Windows.Forms.PictureBox
    $pb.Dock = 'Fill'
    $pb.Image = $bmp
    $state = @{ Down = $false; Last = $null }
    $pb.Add_MouseDown({ param($s, $e) $state.Down = $true; $state.Last = $e.Location })
    $pb.Add_MouseUp({ param($s, $e) $state.Down = $false })
    $pb.Add_MouseMove({
        param($s, $e)
        if ($state.Last -ne $null) {
            if ($state.Down) { $g.DrawLine($drawPen, $state.Last, $e.Location) } else { $g.DrawLine($movePen, $state.Last, $e.Location) }
            $pb.Invalidate()
        }
        $state.Last = $e.Location
    })
    $bClear.Add_Click({ & $reset; $state.Last = $null; $pb.Invalidate() })
    $bDone.Add_Click({ $f.Close() })
    $f.Controls.Add($pb)
    $f.Controls.Add($top)
    $pb.BringToFront()
    $f.Add_Shown({
        $bDone.Location = New-Object System.Drawing.Point(($top.Width - 96), 8)
        $bClear.Location = New-Object System.Drawing.Point(($top.Width - 186), 8)
    })
    [void]$f.ShowDialog()
    $g.Dispose(); $bmp.Dispose()
    Add-HwResult 'Touchpad / touchscreen' $detail
}

# ================================================================== SHARED DATA FOR TOOLS
$script:RemoteList = 'AnyDesk','TeamViewer','UltraViewer','ScreenConnect','ConnectWise Control','LogMeIn','Splashtop',
    'RustDesk','Supremo','AeroAdmin','Ammyy','GoTo Resolve','Zoho Assist','RemotePC','RealVNC',
    'TightVNC','UltraVNC','SimpleHelp','HopToDesk','Getscreen'
$script:PupList = 'Reimage','Restoro','Fortect','MyCleanPC','PC Optimizer','PC Cleaner','Advanced SystemCare','Driver Support',
    'DriverFix','Driver Booster','Driver Easy','Driver Updater','SpeedUp','PC Accelerate','Segurazo','SAntivirus',
    'Web Companion','WebCompanion','Wave Browser','WaveBrowser','OneLaunch','Shift Browser','ByteFence',
    'Ask Toolbar','PC App Store','Outbyte','Auslogics','Total System Care','Systweak','Advanced PC Cleanup',
    'Search Protect','Mapsgalaxy','PC HelpSoft','Smart Driver','SlimCleaner','Registry Cleaner'
$script:TrialList = 'McAfee','Norton','WildTangent','Avast','AVG Antivirus','AVG Internet','ExpressVPN','Booking.com'
$script:AppxBloat = 'king.com','CandyCrush','WildTangent','Disney','TikTok','Facebook','Instagram','Twitter',
    'Spotify','AmazonVideo','PrimeVideo','Booking','Clipchamp','BingNews','MicrosoftSolitaireCollection',
    'McAfee','Norton','ExpressVPN','Hulu','LinkedIn'
$script:AppxAutoTick = 'king.com','CandyCrush','WildTangent'

function Get-AppxFriendly([string]$Name) {
    $n = ($Name -split '\.')[-1]
    $n = [regex]::Replace($n, '(?<=[a-z])(?=[A-Z])', ' ')
    if ($Name -like '*king.com*') { $n = "$n (King)" }
    return $n
}

function Get-BloatKind([string]$Name) {
    foreach ($p in $script:RemoteList) { if ($Name -like "*$p*") { return 'remote' } }
    foreach ($p in $script:PupList)    { if ($Name -like "*$p*") { return 'pup' } }
    foreach ($p in $script:TrialList)  { if ($Name -like "*$p*") { return 'trial' } }
    return $null
}

function Get-InstalledApps {
    $paths = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
             'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
             'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $seen = @{}
    foreach ($a in @(Get-ItemProperty $paths -ErrorAction SilentlyContinue)) {
        if (-not $a.DisplayName -or -not $a.UninstallString) { continue }
        if ($a.SystemComponent -eq 1 -or $a.ParentKeyName) { continue }
        if ($seen.ContainsKey($a.DisplayName)) { continue }
        $seen[$a.DisplayName] = $true
        $a
    }
}

function Format-Size([double]$Bytes) {
    if ($Bytes -ge 1GB) { return ('{0:N2} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N0} MB' -f ($Bytes / 1MB)) }
    return '0 MB'
}

function Get-BrowserCachePaths([string]$Root) {
    $result = @()
    if (-not (Test-Path -LiteralPath $Root)) { return $result }
    foreach ($p in @(Get-ChildItem -LiteralPath $Root -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' })) {
        foreach ($sub in 'Cache\Cache_Data', 'Code Cache', 'GPUCache') { $result += (Join-Path $p.FullName $sub) }
    }
    return $result
}

$script:CleanTargets = @(
    @{ Name = 'Your temp files';                         On = $true;  Paths = { $env:TEMP } }
    @{ Name = 'Windows temp files';                      On = $true;  Paths = { "$env:SystemRoot\Temp" } }
    @{ Name = 'Windows Update download cache';           On = $true;  Paths = { "$env:SystemRoot\SoftwareDistribution\Download" }; Svc = 'wuauserv' }
    @{ Name = 'Delivery Optimization cache';             On = $true;  Paths = { "$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache" }; Svc = 'DoSvc' }
    @{ Name = 'Chrome cache (keeps passwords, history)'; On = $true;  Paths = { Get-BrowserCachePaths "$env:LOCALAPPDATA\Google\Chrome\User Data" } }
    @{ Name = 'Edge cache (keeps passwords, history)';   On = $true;  Paths = { Get-BrowserCachePaths "$env:LOCALAPPDATA\Microsoft\Edge\User Data" } }
    @{ Name = 'Firefox cache (keeps passwords, history)'; On = $true; Paths = { @(Get-ChildItem "$env:LOCALAPPDATA\Mozilla\Firefox\Profiles" -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'cache2' }) } }
    @{ Name = 'Windows error reports';                   On = $true;  Paths = { "$env:ProgramData\Microsoft\Windows\WER\ReportArchive"; "$env:ProgramData\Microsoft\Windows\WER\ReportQueue" } }
    @{ Name = 'Crash dump files (keep if diagnosing BSODs)'; On = $false; Paths = { "$env:SystemRoot\Minidump" }; Files = { "$env:SystemRoot\MEMORY.DMP" } }
    @{ Name = 'Recycle Bin (customer files - ask first!)'; On = $false; Recycle = $true }
)

function Get-CleanSize($T) {
    if ($T.Recycle) { return (Get-FolderSize "$env:SystemDrive\`$Recycle.Bin") }
    $sum = 0
    foreach ($p in @(& $T.Paths)) { if ($p) { $sum += Get-FolderSize $p } }
    if ($T.Files) { foreach ($f in @(& $T.Files)) { if ($f -and (Test-Path -LiteralPath $f)) { $sum += (Get-Item -LiteralPath $f -Force).Length } } }
    return $sum
}

function Invoke-CleanTarget($T) {
    if ($T.Recycle) { Clear-RecycleBin -Force -ErrorAction SilentlyContinue; return }
    if ($T.Svc) { Stop-Service $T.Svc -Force -ErrorAction SilentlyContinue }
    foreach ($p in @(& $T.Paths)) { if ($p) { Clear-FolderContents $p } }
    if ($T.Files) { foreach ($f in @(& $T.Files)) { if ($f) { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue } } }
    if ($T.Svc) { Start-Service $T.Svc -ErrorAction SilentlyContinue }
}

# ================================================================== CHECKLIST WINDOW (shared by the tools)
function Show-Checklist {
    param([string]$Title, [string]$Intro, [object[]]$Items, [string[]]$Columns, [string]$ApplyText = 'Apply')
    $f = New-Object System.Windows.Forms.Form
    $f.Text = "Electronic Fix - $Title"
    $f.Size = New-Object System.Drawing.Size(820, 600)
    $f.StartPosition = 'CenterScreen'
    $f.BackColor = [System.Drawing.Color]::White
    $f.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

    $lv = New-Object System.Windows.Forms.ListView
    $lv.Dock = 'Fill'
    $lv.View = 'Details'
    $lv.CheckBoxes = $true
    $lv.FullRowSelect = $true
    $lv.GridLines = $true
    [void]$lv.Columns.Add($Columns[0], 340)
    [void]$lv.Columns.Add($Columns[1], 440)
    foreach ($it in $Items) {
        $li = New-Object System.Windows.Forms.ListViewItem([string]$it.Text)
        [void]$li.SubItems.Add([string]$it.Detail)
        $li.Checked = [bool]$it.Checked
        if ($it.Highlight) { $li.ForeColor = $EFRed }
        [void]$lv.Items.Add($li)
    }
    $f.Controls.Add($lv)

    $bottom = New-Object System.Windows.Forms.Panel
    $bottom.Dock = 'Bottom'
    $bottom.Height = 54
    $f.Controls.Add($bottom)
    $top = New-Object System.Windows.Forms.Label
    $top.Dock = 'Top'
    $top.Height = 62
    $top.Padding = New-Object System.Windows.Forms.Padding(10, 8, 10, 4)
    $top.Text = $Intro
    $f.Controls.Add($top)
    $lv.BringToFront()

    $state = @{ OK = $false }
    $bAll = New-Object System.Windows.Forms.Button; $bAll.Text = 'Tick all'; $bAll.Size = New-Object System.Drawing.Size(90, 34); $bAll.Location = New-Object System.Drawing.Point(10, 10)
    $bNone = New-Object System.Windows.Forms.Button; $bNone.Text = 'Untick all'; $bNone.Size = New-Object System.Drawing.Size(90, 34); $bNone.Location = New-Object System.Drawing.Point(106, 10)
    $bApply = New-Object System.Windows.Forms.Button; $bApply.Text = $ApplyText; $bApply.Size = New-Object System.Drawing.Size(170, 34); $bApply.Location = New-Object System.Drawing.Point(520, 10)
    $bApply.BackColor = $EFRed; $bApply.ForeColor = [System.Drawing.Color]::White; $bApply.FlatStyle = 'Flat'
    $bCancel = New-Object System.Windows.Forms.Button; $bCancel.Text = 'Cancel'; $bCancel.Size = New-Object System.Drawing.Size(90, 34); $bCancel.Location = New-Object System.Drawing.Point(698, 10)
    $bAll.Add_Click({ foreach ($i in $lv.Items) { $i.Checked = $true } })
    $bNone.Add_Click({ foreach ($i in $lv.Items) { $i.Checked = $false } })
    $bApply.Add_Click({ $state.OK = $true; $f.Close() })
    $bCancel.Add_Click({ $f.Close() })
    $bottom.Controls.AddRange(@($bAll, $bNone, $bApply, $bCancel))

    [void]$f.ShowDialog()
    if (-not $state.OK) { return $null }
    $res = New-Object bool[] ($lv.Items.Count)
    for ($i = 0; $i -lt $lv.Items.Count; $i++) { $res[$i] = $lv.Items[$i].Checked }
    return ,$res
}

function Add-FixEntry([string]$Status, [string]$Text, [string]$Action = '') {
    [void]$script:FixLog.Add([pscustomobject]@{ Status = $Status; Text = $Text; Action = $Action })
    if ($script:LastHead -ne 'Work Performed') { Write-Line HEAD 'Work Performed' }
    Write-Line $Status $Text $Action
    if ($Status -eq 'FIX' -and $script:StepDone) { $script:StepDone[1] = $true; Update-Steps }
}

function Join-Short([string[]]$Names, [int]$Max = 8) {
    if ($Names.Count -le $Max) { return ($Names -join ', ') }
    return (($Names[0..($Max - 1)] -join ', ') + " and $($Names.Count - $Max) more")
}

# ================================================================== STARTUP APPS
function Test-StartupEnabled([string]$ApprovedKey, [string]$Name) {
    $v = (Get-ItemProperty -LiteralPath $ApprovedKey -Name $Name -ErrorAction SilentlyContinue).$Name
    if ($v -is [byte[]] -and $v.Length -gt 0) { return (($v[0] -band 1) -eq 0) }
    return $true
}

function Get-StartupItems {
    $list = New-Object System.Collections.ArrayList
    $sa = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'
    $regSources = @(
        @{ Run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run';             Approved = "HKCU:\$sa\Run";   Where = 'This user' }
        @{ Run = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run';             Approved = "HKLM:\$sa\Run";   Where = 'All users' }
        @{ Run = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Approved = "HKLM:\$sa\Run32"; Where = 'All users (32-bit)' }
    )
    foreach ($s in $regSources) {
        $key = Get-Item -LiteralPath $s.Run -ErrorAction SilentlyContinue
        if (-not $key) { continue }
        foreach ($name in $key.GetValueNames()) {
            if (-not $name) { continue }
            [void]$list.Add([pscustomobject]@{
                Name = $name; Command = [string]$key.GetValue($name); Where = $s.Where
                Approved = $s.Approved; Enabled = (Test-StartupEnabled $s.Approved $name)
            })
        }
    }
    $folders = @(
        @{ Path = [Environment]::GetFolderPath('Startup');       Approved = "HKCU:\$sa\StartupFolder"; Where = 'Startup folder (this user)' }
        @{ Path = [Environment]::GetFolderPath('CommonStartup'); Approved = "HKLM:\$sa\StartupFolder"; Where = 'Startup folder (all users)' }
    )
    foreach ($s in $folders) {
        if (-not $s.Path -or -not (Test-Path -LiteralPath $s.Path)) { continue }
        foreach ($file in @(Get-ChildItem -LiteralPath $s.Path -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' })) {
            [void]$list.Add([pscustomobject]@{
                Name = $file.Name; Command = $file.FullName; Where = $s.Where
                Approved = $s.Approved; Enabled = (Test-StartupEnabled $s.Approved $file.Name)
            })
        }
    }
    return $list
}

function Set-StartupEnabled($Item, [bool]$Enabled) {
    if (-not (Test-Path -LiteralPath $Item.Approved)) { New-Item -Path $Item.Approved -Force | Out-Null }
    $bytes = New-Object byte[] 12
    if ($Enabled) { $bytes[0] = 2 }
    else {
        $bytes[0] = 3
        [BitConverter]::GetBytes([DateTime]::Now.ToFileTime()).CopyTo($bytes, 4)
    }
    New-ItemProperty -LiteralPath $Item.Approved -Name $Item.Name -Value $bytes -PropertyType Binary -Force | Out-Null
}

function Show-StartupManager {
    $all = @(Get-StartupItems)
    if ($all.Count -eq 0) { [void]$script:Ask.Show('No startup programs found.', 'Startup apps'); return }
    $keep = 'SecurityHealth|Windows Defender|Realtek|RtkAud|Waves|Dolby|Synaptics|SynTP|ETD|ELAN|igfx|Logitech|Bluetooth'
    $items = foreach ($s in $all) {
        $cmd = $s.Command
        if ($cmd.Length -gt 70) { $cmd = $cmd.Substring(0, 67) + '...' }
        $isKeep = ($s.Name -match $keep) -or ($s.Command -match $keep)
        $detail = "$($s.Where) - $cmd"
        if ($isKeep) { $detail = "KEEP (system / driver) - $detail" }
        [pscustomobject]@{ Text = $s.Name; Detail = $detail; Checked = $s.Enabled; Highlight = $isKeep }
    }
    $sel = Show-Checklist -Title 'Startup apps' -Columns 'Program', 'Where / command' -ApplyText 'Apply changes' -Items @($items) `
        -Intro "Ticked = starts with Windows. Untick anything the customer doesn't need at startup. Leave red KEEP items on.`r`nThis is the same switch Task Manager uses - nothing is deleted, and you can turn items back on here."
    if ($null -eq $sel) { return }
    $off = @(); $on = @()
    for ($i = 0; $i -lt $all.Count; $i++) {
        if ($sel[$i] -ne $all[$i].Enabled) {
            Set-StartupEnabled $all[$i] $sel[$i]
            if ($sel[$i]) { $on += $all[$i].Name } else { $off += $all[$i].Name }
        }
    }
    if ($off.Count -eq 0 -and $on.Count -eq 0) { Set-Status 'Startup apps: no changes.'; return }
    $parts = @()
    if ($off.Count -gt 0) { $parts += "disabled $($off.Count): $(Join-Short $off)" }
    if ($on.Count -gt 0)  { $parts += "re-enabled $($on.Count): $(Join-Short $on)" }
    Add-FixEntry FIX ("Startup apps - " + ($parts -join '; '))
    Set-Status 'Startup changes take effect at the next restart.'
}

# ================================================================== ADS, TIPS AND POP-UPS
function New-TweakSet([string]$Key, [string]$Value, $Off, $On) { @{ Key = $Key; Value = $Value; Off = $Off; On = $On } }

function Get-Tweaks {
    $cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    $adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    @(
        [pscustomobject]@{ Name = 'Tips, tricks and suggestions'; Detail = 'Stops "Get tips and suggestions" pop-ups'
            Sets = @((New-TweakSet $cdm 'SubscribedContent-338389Enabled' 0 1), (New-TweakSet $cdm 'SoftLandingEnabled' 0 1)) }
        [pscustomobject]@{ Name = 'Apps installing themselves (Candy Crush etc.)'; Detail = 'Stops promoted apps from auto-installing'
            Sets = @((New-TweakSet $cdm 'SilentInstalledAppsEnabled' 0 1), (New-TweakSet $cdm 'SystemPaneSuggestionsEnabled' 0 1),
                     (New-TweakSet $cdm 'SubscribedContent-338388Enabled' 0 1), (New-TweakSet $cdm 'PreInstalledAppsEnabled' 0 1),
                     (New-TweakSet $cdm 'OemPreInstalledAppsEnabled' 0 1)) }
        [pscustomobject]@{ Name = 'Ads in the Settings app'; Detail = 'Suggested content in Settings'
            Sets = @((New-TweakSet $cdm 'SubscribedContent-338393Enabled' 0 1), (New-TweakSet $cdm 'SubscribedContent-353694Enabled' 0 1),
                     (New-TweakSet $cdm 'SubscribedContent-353696Enabled' 0 1)) }
        [pscustomobject]@{ Name = '"Finish setting up your device" screens'; Detail = 'Nag screens after updates'
            Sets = @((New-TweakSet $cdm 'SubscribedContent-310093Enabled' 0 1),
                     (New-TweakSet 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' 'ScoobeSystemSettingEnabled' 0 1)) }
        [pscustomobject]@{ Name = 'Lock screen ads and fun facts'; Detail = 'Text and ads on the lock screen'
            Sets = @((New-TweakSet $cdm 'RotatingLockScreenOverlayEnabled' 0 1), (New-TweakSet $cdm 'SubscribedContent-338387Enabled' 0 1)) }
        [pscustomobject]@{ Name = 'Start menu recommendations and promotions'; Detail = 'Windows 11 Start menu ads'
            Sets = @((New-TweakSet $adv 'Start_IrisRecommendations' 0 1), (New-TweakSet $adv 'Start_AccountNotifications' 0 1)) }
        [pscustomobject]@{ Name = 'OneDrive and Microsoft 365 ads in File Explorer'; Detail = 'Sync provider notifications'
            Sets = @((New-TweakSet $adv 'ShowSyncProviderNotifications' 0 1)) }
        [pscustomobject]@{ Name = 'Bing web results in Start search'; Detail = 'Start search shows only the PC'
            Sets = @((New-TweakSet 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1 $null)) }
        [pscustomobject]@{ Name = 'News and weather widget on the taskbar'; Detail = 'Windows 10 news / Windows 11 widgets'
            Sets = @((New-TweakSet 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Feeds' 'ShellFeedsTaskbarViewMode' 2 0), (New-TweakSet $adv 'TaskbarDa' 0 1)) }
        [pscustomobject]@{ Name = 'Copilot button on the taskbar'; Detail = 'Hides the Copilot taskbar button'
            Sets = @((New-TweakSet $adv 'ShowCopilotButton' 0 1)) }
        [pscustomobject]@{ Name = 'Personalized ads (advertising ID)'; Detail = 'Apps cannot track for ads'
            Sets = @((New-TweakSet 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0 1)) }
        [pscustomobject]@{ Name = 'Xbox Game Bar recording'; Detail = 'Leave on for gamers who record clips'
            Sets = @((New-TweakSet 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0 1), (New-TweakSet 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0 1)) }
        [pscustomobject]@{ Name = 'ALL app notification banners'; Detail = 'Only if the customer wants total quiet'
            Sets = @((New-TweakSet 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications' 'ToastEnabled' 0 1)) }
    )
}

function Get-TweakBlocked($T) {
    foreach ($s in $T.Sets) {
        $cur = (Get-ItemProperty -LiteralPath $s.Key -Name $s.Value -ErrorAction SilentlyContinue).($s.Value)
        if ($null -eq $cur -or [string]$cur -ne [string]$s.Off) { return $false }
    }
    return $true
}

function Set-Tweak($T, [bool]$Block) {
    $failed = 0
    foreach ($s in $T.Sets) {
        try {
            $val = $s.On
            if ($Block) { $val = $s.Off }
            if ($null -eq $val) {
                Remove-ItemProperty -LiteralPath $s.Key -Name $s.Value -ErrorAction SilentlyContinue
            } else {
                if (-not (Test-Path -LiteralPath $s.Key)) { New-Item -Path $s.Key -Force | Out-Null }
                New-ItemProperty -LiteralPath $s.Key -Name $s.Value -Value ([int]$val) -PropertyType DWord -Force -ErrorAction Stop | Out-Null
            }
        } catch { $failed++ }
    }
    return $failed
}

function Show-Tweaks {
    $all = @(Get-Tweaks)
    $state = @()
    foreach ($t in $all) { $state += (Get-TweakBlocked $t) }
    $items = for ($i = 0; $i -lt $all.Count; $i++) {
        [pscustomobject]@{ Text = $all[$i].Name; Detail = $all[$i].Detail; Checked = $state[$i] }
    }
    $sel = Show-Checklist -Title 'Ads, tips and pop-ups' -Columns 'Turn OFF', 'What it does' -ApplyText 'Apply changes' -Items @($items) `
        -Intro "Ticked = turned OFF (blocked). Untick a line to turn it back on.`r`nChanges apply to the Windows account that is signed in right now."
    if ($null -eq $sel) { return }
    $blocked = @(); $restored = @(); $problems = 0
    for ($i = 0; $i -lt $all.Count; $i++) {
        if ($sel[$i] -ne $state[$i]) {
            $problems += (Set-Tweak $all[$i] $sel[$i])
            if ($sel[$i]) { $blocked += $all[$i].Name } else { $restored += $all[$i].Name }
        }
    }
    if ($blocked.Count -eq 0 -and $restored.Count -eq 0) { Set-Status 'Ads and pop-ups: no changes.'; return }
    $parts = @()
    if ($blocked.Count -gt 0)  { $parts += "turned off: $(Join-Short $blocked 20)" }
    if ($restored.Count -gt 0) { $parts += "turned back on: $(Join-Short $restored 20)" }
    Add-FixEntry FIX ("Ads, tips and pop-ups - " + ($parts -join '; '))
    if ($problems -gt 0) { Add-FixEntry WARN "$problems setting(s) were blocked by Windows (some Windows 11 builds lock the widgets switch)" }
    $r = $script:Ask.Show('Restart Windows Explorer now so the taskbar and Start menu changes show? (The taskbar will blink for a second.)', 'Ads, tips and pop-ups', 'YesNo')
    if ("$r" -eq 'Yes') {
        Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
        if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
    }
}

# ================================================================== CLEANER
function Show-Cleaner {
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    $sizes = @()
    foreach ($t in $script:CleanTargets) {
        Set-Status "Measuring: $($t.Name)..."
        $sizes += (Get-CleanSize $t)
    }
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    Set-Status 'Ready.'
    $items = for ($i = 0; $i -lt $script:CleanTargets.Count; $i++) {
        $t = $script:CleanTargets[$i]
        [pscustomobject]@{ Text = $t.Name; Detail = (Format-Size $sizes[$i]); Checked = $t.On; Highlight = ($t.Recycle -eq $true) }
    }
    $sel = Show-Checklist -Title 'Cleaner' -Columns 'What to clean', 'Size' -ApplyText 'Clean selected' -Items @($items) `
        -Intro "Close all web browsers first. Passwords, bookmarks, history and the customer's documents are NOT touched.`r`nFiles that are in use are skipped automatically."
    if ($null -eq $sel) { return }
    $before = 0; $after = 0; $names = @()
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    for ($i = 0; $i -lt $script:CleanTargets.Count; $i++) {
        if (-not $sel[$i]) { continue }
        $t = $script:CleanTargets[$i]
        Set-Status "Cleaning: $($t.Name)..."
        $before += $sizes[$i]
        Invoke-CleanTarget $t
        $after += (Get-CleanSize $t)
        $names += ($t.Name -replace '\s*\(.*\)$', '')
    }
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    if ($names.Count -eq 0) { Set-Status 'Cleaner: nothing selected.'; return }
    $freed = [math]::Max([double]0, [double]($before - $after))
    Add-FixEntry FIX ("Cleaner - freed $(Format-Size $freed) (" + (Join-Short $names 12) + ')')
    Set-Status "Freed $(Format-Size $freed)."
}

# ================================================================== REMOVE PROGRAMS
function Show-Uninstaller {
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    Set-Status 'Loading installed programs...'
    $list = New-Object System.Collections.ArrayList
    foreach ($a in @(Get-InstalledApps)) {
        $kind = Get-BloatKind $a.DisplayName
        $why = ''
        switch ($kind) {
            'remote' { $why = 'REMOTE ACCESS - scam risk, ask customer' }
            'pup'    { $why = 'Unwanted / scareware' }
            'trial'  { $why = 'Trial / bundled' }
        }
        $pub = [string]$a.Publisher
        $detail = $why
        if ($pub) { if ($detail) { $detail += " - $pub" } else { $detail = $pub } }
        [void]$list.Add([pscustomobject]@{
            Text = $a.DisplayName; Detail = $detail; Checked = ($kind -eq 'pup'); Highlight = ($null -ne $kind)
            Flag = ($null -ne $kind); Kind = 'win32'; App = $a
        })
    }
    foreach ($p in @(Get-AppxPackage -ErrorAction SilentlyContinue)) {
        foreach ($pat in $script:AppxBloat) {
            if ($p.Name -like "*$pat*") {
                $tick = $false
                foreach ($t in $script:AppxAutoTick) { if ($p.Name -like "*$t*") { $tick = $true } }
                [void]$list.Add([pscustomobject]@{
                    Text = (Get-AppxFriendly $p.Name); Detail = 'Bundled Store app'; Checked = $tick; Highlight = $true
                    Flag = $true; Kind = 'appx'; App = $p
                })
                break
            }
        }
    }
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    Set-Status 'Ready.'
    $sorted = @($list | Sort-Object @{ Expression = { -not $_.Flag } }, Text)
    $sel = Show-Checklist -Title 'Remove programs' -Columns 'Program', 'Why / publisher' -ApplyText 'Uninstall selected' -Items $sorted `
        -Intro "Red = flagged as bloatware, trialware or remote access. Tick what to remove.`r`nRemote access programs are NOT ticked automatically - always ask the customer first."
    if ($null -eq $sel) { return }
    $chosen = @()
    for ($i = 0; $i -lt $sorted.Count; $i++) { if ($sel[$i]) { $chosen += $sorted[$i] } }
    if ($chosen.Count -eq 0) { Set-Status 'Remove programs: nothing selected.'; return }
    $r = $script:Ask.Show("Uninstall $($chosen.Count) program(s)?`r`n`r`nEach program's own uninstaller opens one at a time - click through it, then click OK here.", 'Remove programs', 'YesNo', 'Warning')
    if ("$r" -ne 'Yes') { return }

    $removed = @(); $left = @()
    foreach ($c in $chosen) {
        Set-Status "Uninstalling: $($c.Text)..."
        if ($c.Kind -eq 'appx') {
            try { Remove-AppxPackage -Package $c.App.PackageFullName -ErrorAction Stop; $removed += $c.Text }
            catch { $left += $c.Text }
            continue
        }
        $cmd = [string]$c.App.UninstallString
        if ($cmd -match '(?i)msiexec') { $cmd = $cmd -replace '(?i)/I\{', '/X{' }
        try { Start-Process cmd.exe -ArgumentList "/c `"$cmd`"" -WindowStyle Hidden -ErrorAction Stop }
        catch { $left += $c.Text; continue }
        [void]$script:Ask.Show("Finish the uninstall window for:`r`n`r`n$($c.Text)`r`n`r`nthen click OK.", 'Remove programs')
        $still = @(Get-InstalledApps | Where-Object { $_.DisplayName -eq $c.Text })
        if ($still.Count -eq 0) { $removed += $c.Text } else { $left += $c.Text }
    }
    if ($removed.Count -gt 0) { Add-FixEntry FIX ("Removed programs - $($removed.Count): " + (Join-Short $removed 15)) }
    if ($left.Count -gt 0) { Add-FixEntry WARN ("Still installed (uninstall cancelled or failed): " + (Join-Short $left 15)) }
    Set-Status 'Ready.'
}

# ================================================================== SETTINGS
$script:SettingsPath = Join-Path $script:ToolRoot 'settings.json'
function Read-Settings {
    $s = $null
    if (Test-Path -LiteralPath $script:SettingsPath) {
        try { $s = Get-Content -LiteralPath $script:SettingsPath -Raw | ConvertFrom-Json } catch {}
    }
    if (-not $s) {
        $s = [pscustomobject]@{ ShowRecommendationsOnCustomerReport = $true; Prices = [pscustomobject]@{}; Apps = @(); FullServiceStartupDisable = @() }
    }
    $script:Settings = $s
}
function Save-Settings {
    try { $script:Settings | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $script:SettingsPath -Encoding UTF8 } catch {}
}
function Get-Price([string]$Item) {
    if ($script:Settings.Prices) {
        $p = $script:Settings.Prices.PSObject.Properties[$Item]
        if ($p -and $p.Value) { return [string]$p.Value }
    }
    return ''
}
Read-Settings

function Invoke-Hidden([string]$Exe, [string]$Arguments) {
    $tmp = [System.IO.Path]::GetTempFileName()
    $p = Start-Process -FilePath $Exe -ArgumentList $Arguments -WindowStyle Hidden -PassThru -RedirectStandardOutput $tmp
    $null = $p.Handle
    while (-not $p.HasExited) {
        Start-Sleep -Milliseconds 300; [System.Windows.Forms.Application]::DoEvents()
        if ($script:CancelReq) { Stop-ProcessTree $p; Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue; throw 'Cancelled by the technician' }
    }
    $o = ''
    try { $o = Get-Content -LiteralPath $tmp -Raw -ErrorAction Stop } catch {}
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    return [pscustomobject]@{ Output = [string]$o; ExitCode = $p.ExitCode }
}

function Start-HiddenPowerShell([string]$Code, [switch]$Visible) {
    $enc = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($Code))
    if ($Visible) { return (Start-Process powershell.exe -ArgumentList "-NoProfile -NoExit -ExecutionPolicy Bypass -EncodedCommand $enc" -PassThru) }
    return (Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $enc" -WindowStyle Hidden -PassThru)
}

function Wait-Process2($P, [string]$Label) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $moving = ($progress -and -not $script:InCheckup)
    if ($moving) { $progress.Busy = $true }
    try {
        while (-not $P.HasExited) {
            Start-Sleep -Milliseconds 400
            Set-Status ("{0} {1:mm\:ss}" -f $Label, $sw.Elapsed)
            if ($script:CancelReq) { Stop-ProcessTree $P; throw 'Cancelled by the technician' }
        }
    } finally { if ($moving) { $progress.Busy = $false } }
}

function Get-CpuTemp {
    $max = $null
    foreach ($z in @(Get-CimInstance -Namespace root\wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue)) {
        $c = [math]::Round(($z.CurrentTemperature / 10) - 273.15)
        if ($c -gt 0 -and $c -lt 125) { if ($null -eq $max -or $c -gt $max) { $max = $c } }
    }
    return $max
}

# ================================================================== DISK SPEED TEST (auto test)
function Test-DiskSpeed {
    Write-Result HEAD 'Disk Speed'
    $letter = $env:SystemDrive.TrimEnd(':')
    $winsat = Join-Path $env:SystemRoot 'System32\winsat.exe'
    $read = $null
    if (Test-Path $winsat) {
        $tests = [ordered]@{ 'Sequential read' = '-seq -read'; 'Sequential write' = '-seq -write'; 'Random 4K read' = '-ran -read' }
        foreach ($k in $tests.Keys) {
            Set-Status "Disk speed: $k..."
            $r = Invoke-Hidden $winsat "disk -drive $letter $($tests[$k])"
            if ($r.Output -match '([\d\.]+)\s+MB/s') {
                $mbs = [math]::Round([double]$matches[1])
                if ($k -eq 'Sequential read') { $read = $mbs }
                Write-Result INFO ("{0,-18} {1} MB/s" -f $k, $mbs)
            }
        }
    }
    if ($null -eq $read) {
        Set-Status 'Disk speed: write test...'
        $file = Join-Path $env:TEMP 'ef-speedtest.bin'
        try {
            $buf = New-Object byte[] (4MB)
            (New-Object Random).NextBytes($buf)
            $fs = New-Object System.IO.FileStream($file, 'Create', 'Write', 'None', 4MB, [System.IO.FileOptions]::WriteThrough)
            $sw = [Diagnostics.Stopwatch]::StartNew()
            for ($i = 0; $i -lt 128; $i++) { $fs.Write($buf, 0, $buf.Length); if ($i % 8 -eq 0) { [System.Windows.Forms.Application]::DoEvents() } }
            $fs.Flush(); $fs.Close(); $sw.Stop()
            $w = [math]::Round(512 / $sw.Elapsed.TotalSeconds)
            Write-Result INFO "Sequential write   $w MB/s (winsat not available)"
            $read = $w
        } catch { Write-Result WARN "Disk speed test failed: $($_.Exception.Message)" }
        Remove-Item $file -Force -ErrorAction SilentlyContinue
    }
    if ($null -ne $read) {
        Set-Metric 'Disk read speed (MB/s)' $read 'higher'
        $script:Facts['SeqRead'] = $read
        if ($read -lt 200) { Write-Result WARN "Drive speed: $read MB/s - slow (a new SSD reads about 500 to 3,500 MB/s)" }
        else { Write-Result PASS "Drive speed: $read MB/s" }
    }
}

# ================================================================== REFURB READY CHECK (auto test)
function Test-RefurbReady {
    Write-Result HEAD 'Refurb Ready Check'
    $bad = 0
    $profiles = @(Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue | Where-Object { -not $_.Special -and $_.LocalPath -like "$env:SystemDrive\Users\*" -and (Split-Path $_.LocalPath -Leaf) -notlike 'defaultuser*' -and (Split-Path $_.LocalPath -Leaf) -notlike 'WsiAccount*' })
    $names = ($profiles | ForEach-Object { Split-Path $_.LocalPath -Leaf }) -join ', '
    if ($profiles.Count -gt 1) { Write-Result FAIL "User accounts on this PC: $($profiles.Count) ($names) - remove the old owner's accounts"; $bad++ }
    else { Write-Result PASS "One user account ($names)" }

    foreach ($pf in $profiles) {
        $big = @()
        foreach ($sub in 'Desktop', 'Documents', 'Pictures', 'Videos', 'Downloads') {
            $sz = Get-FolderSize (Join-Path $pf.LocalPath $sub)
            if ($sz -ge 100MB) { $big += "$sub $(Format-Size $sz)" }
        }
        if ($big.Count -gt 0) { Write-Result FAIL ("Personal files left in $(Split-Path $pf.LocalPath -Leaf): " + ($big -join ', ')); $bad++ }
    }

    $ids = @(Get-ChildItem 'HKCU:\Software\Microsoft\IdentityCRL\StoredIdentities' -ErrorAction SilentlyContinue)
    if ($ids.Count -gt 0) { Write-Result FAIL ("Microsoft account signed in: " + (($ids | ForEach-Object { $_.PSChildName }) -join ', ')); $bad++ }
    else { Write-Result PASS 'No Microsoft account signed in' }

    $lic = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($lic -and $lic.LicenseStatus -eq 1) { Write-Result PASS 'Windows activated' } else { Write-Result FAIL 'Windows not activated'; $bad++ }

    try {
        $bl = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop
        if ("$($bl.ProtectionStatus)" -eq 'On') { Write-Result FAIL 'BitLocker is ON - turn it off before selling'; $bad++ } else { Write-Result PASS 'BitLocker off' }
    } catch {}

    if ($script:Facts['DriverProblems'] -gt 0) { Write-Result FAIL 'Driver problems found (see Drivers)'; $bad++ }
    if ($script:Facts['DriveFail']) { Write-Result FAIL 'Drive health problem (see Storage)'; $bad++ }
    if ($null -ne $script:Facts['BatteryHealth'] -and $script:Facts['BatteryHealth'] -lt 70) { Write-Result FAIL "Battery at $($script:Facts['BatteryHealth'])% - replace or disclose"; $bad++ }

    foreach ($t in 'Keyboard', 'Screen', 'Speakers', 'USB ports', 'Webcam') {
        $h = $script:HwResults | Where-Object { $_.Name -eq $t } | Select-Object -First 1
        if (-not $h) { Write-Result FAIL "Hardware test not done: $t (Hardware tab)"; $bad++ }
        elseif ($h.Status -ne 'PASS') { Write-Result FAIL "Hardware test failed: $t"; $bad++ }
    }
    if ($bad -eq 0) { Write-Result PASS 'READY TO SELL' }
    else { Write-Result FAIL "NOT READY - fix $bad item(s) above" }
}

# ================================================================== UPGRADE SUGGESTIONS
function Get-Suggestions {
    $f = $script:Facts
    $list = New-Object System.Collections.ArrayList
    $add = { param($item, $why) [void]$list.Add([pscustomobject]@{ Item = $item; Why = $why; Price = (Get-Price $item) }) }
    if ($f['DriveFail']) { & $add 'Hard drive replacement + data recovery' 'Drive health problem - back up data now' }
    if ($f['HDD']) {
        $why = 'Spinning hard drive - an SSD makes the whole computer much faster'
        if ($f['SeqRead']) { $why += " (now $($f['SeqRead']) MB/s)" }
        & $add 'SSD upgrade with data transfer' $why
    } elseif ($f['LowSpace']) { & $add 'Larger SSD upgrade' 'Drive is almost full' }
    if ($f['RamGB'] -and $f['RamGB'] -lt 7.5) { & $add 'RAM upgrade to 16 GB' "Only $($f['RamGB']) GB of memory" }
    if ($null -ne $f['BatteryHealth'] -and $f['BatteryHealth'] -lt 80) { & $add 'Battery replacement' "Battery holds $($f['BatteryHealth'])% of its original charge" }
    if ($f['MaxTemp'] -and $f['MaxTemp'] -ge 85) { & $add 'Internal cleaning + thermal paste' "Running hot ($($f['MaxTemp']) C)" }
    if ($f['Remote'] -or $f['Unwanted'] -ge 3 -or $f['Persistence'] -gt 0) { & $add 'Virus and malware removal' 'Unwanted or risky programs found' }
    if ($f['NotActivated']) { & $add 'Windows license / activation' 'Windows is not activated' }
    if ($f['DriverProblems'] -gt 0) { & $add 'Driver installation' "$($f['DriverProblems']) device(s) missing drivers" }
    if ($f['GpuCrash'] -ge 3) { & $add 'Graphics card / GPU repair' 'Display driver crashes or GPU reset under load' }
    if ($f['BSOD'] -gt 0) { & $add 'Hardware diagnostic (crashes)' "$($f['BSOD']) blue screen crash(es) in 30 days" }
    $hwMap = @{ 'Keyboard' = 'Keyboard replacement'; 'Screen' = 'Screen replacement'; 'Speakers' = 'Speaker replacement'
                'USB ports' = 'USB port repair'; 'Webcam' = 'Webcam repair'; 'Touchpad / touchscreen' = 'Touchpad / touchscreen repair'; 'GPU stress test' = 'Graphics card / GPU repair' }
    foreach ($h in $script:HwResults) {
        if ($h.Status -eq 'FAIL' -and $hwMap.ContainsKey($h.Name)) { & $add $hwMap[$h.Name] "$($h.Name) test failed" }
    }
    return $list
}

function Write-Suggestions {
    $sug = @(Get-Suggestions)
    if ($sug.Count -eq 0) { return }
    Write-Line HEAD 'Recommended Repairs / Upgrades'
    foreach ($s in $sug) {
        $price = ''
        if ($s.Price) { $price = " - $($s.Price)" }
        $d = $s.Why
        if ($s.Price) { $d = "$($s.Price) - $($s.Why)" }
        Write-Line REC ("{0}: {1}" -f $s.Item, $d)
    }
}

# ================================================================== REPAIRDESK
function Get-TextSummary {
    $nl = "`r`n"
    $t = "Electronic Fix PC Checkup - $(Get-Date -Format 'MMM d, yyyy h:mm tt')$nl"
    if ($script:Model) { $t += "Computer: $($script:Model)$nl" }
    if ($null -ne $script:HealthScore) { $t += "PC Health Score: $($script:HealthScore)/100 ($(Get-HealthWord $script:HealthScore))$nl" }
    $fails = @($script:Report | Where-Object { $_.Status -eq 'FAIL' -and $_.Section -ne 'Before & After' -and $_.Section -ne 'Summary' })
    $warns = @($script:Report | Where-Object { $_.Status -eq 'WARN' -and $_.Section -ne 'Before & After' -and $_.Section -ne 'Summary' })
    $t += "Result: $($fails.Count) problem(s), $($warns.Count) warning(s)$nl"
    foreach ($r in ($fails + $warns | Select-Object -First 15)) { $t += " - $($r.Text.Trim())$nl" }
    $hwFail = @($script:HwResults | Where-Object { $_.Status -ne 'PASS' })
    $hwPass = @($script:HwResults | Where-Object { $_.Status -eq 'PASS' })
    if ($hwPass.Count -gt 0) { $t += "Hardware passed: " + (($hwPass | ForEach-Object { $_.Name }) -join ', ') + $nl }
    foreach ($h in $hwFail) { $t += " - FAILED: $($h.Text)$nl" }
    $fx = @($script:FixLog | Where-Object { $_.Status -eq 'FIX' })
    if ($fx.Count -gt 0) { $t += "Work performed:$nl"; foreach ($x in $fx) { $t += " - $($x.Text)$nl" } }
    foreach ($wn in @(Get-SpeedHighlights)) { $t += "$wn$nl" }
    if ($script:Compare.Count -gt 0) {
        $t += "Before/after:$nl"
        foreach ($c in $script:Compare) { if ($c.Result -ne 'Same') { $t += " - $($c.Name): $($c.Before) -> $($c.After)$nl" } }
    }
    $sug = @(Get-Suggestions)
    if ($sug.Count -gt 0) {
        $t += "Recommended:$nl"
        foreach ($s in $sug) { $p = ''; if ($s.Price) { $p = " ($($s.Price))" }; $t += " - $($s.Item)$p - $($s.Why)$nl" }
    }
    return $t
}

# ================================================================== STRESS TEST (hardware tab)
function Show-StressTest {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Electronic Fix - Stress Test'
    $f.Size = New-Object System.Drawing.Size(560, 470)
    $f.StartPosition = 'CenterScreen'
    $f.BackColor = [System.Drawing.Color]::White
    $f.Font = New-Object System.Drawing.Font('Segoe UI', 10)
    $intro = New-Object System.Windows.Forms.Label
    $intro.Text = "Runs every CPU core at 100% and watches temperature and speed.`r`nIf the PC shuts off or freezes, that confirms the overheating / power problem."
    $intro.Size = New-Object System.Drawing.Size(520, 44); $intro.Location = New-Object System.Drawing.Point(14, 10)
    $lblDur = New-Object System.Windows.Forms.Label; $lblDur.Text = 'Minutes:'; $lblDur.AutoSize = $true; $lblDur.Location = New-Object System.Drawing.Point(14, 66)
    $dur = New-Object System.Windows.Forms.ComboBox; $dur.DropDownStyle = 'DropDownList'; [void]$dur.Items.AddRange(@('5', '10', '15', '30')); $dur.SelectedIndex = 1
    $dur.Location = New-Object System.Drawing.Point(84, 62); $dur.Width = 60
    $bStart = New-Object System.Windows.Forms.Button; $bStart.Text = 'START'; $bStart.Size = New-Object System.Drawing.Size(110, 34); $bStart.Location = New-Object System.Drawing.Point(170, 58)
    $bStart.BackColor = $EFRed; $bStart.ForeColor = [System.Drawing.Color]::White; $bStart.FlatStyle = 'Flat'
    $bStop = New-Object System.Windows.Forms.Button; $bStop.Text = 'STOP'; $bStop.Size = New-Object System.Drawing.Size(110, 34); $bStop.Location = New-Object System.Drawing.Point(290, 58); $bStop.Enabled = $false
    $big = New-Object System.Windows.Forms.Label
    $big.Font = New-Object System.Drawing.Font('Segoe UI', 15)
    $big.Size = New-Object System.Drawing.Size(520, 100); $big.Location = New-Object System.Drawing.Point(14, 104)
    $big.Text = "CPU temp: -`r`nCPU speed: -`r`nTime left: -"
    $log = New-Object System.Windows.Forms.ListBox; $log.Size = New-Object System.Drawing.Size(516, 190); $log.Location = New-Object System.Drawing.Point(14, 214)
    $f.Controls.AddRange(@($intro, $lblDur, $dur, $bStart, $bStop, $big, $log))

    $state = @{ Pids = @(); End = $null; Start = $null; MaxTemp = $null; MinPerf = $null; Samples = 0; Running = $false; Minutes = 0 }
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 3000
    $stopAll = {
        $timer.Stop()
        foreach ($id in $state.Pids) { Stop-Process -Id $id -Force -ErrorAction SilentlyContinue }
        $state.Pids = @()
        $state.Running = $false
        $bStart.Enabled = $true; $bStop.Enabled = $false
    }
    $timer.Add_Tick({
        $perf = $null
        $pi = Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" -ErrorAction SilentlyContinue
        if ($pi) { $perf = [int]$pi.PercentProcessorPerformance }
        $temp = Get-CpuTemp
        $state.Samples++
        if ($null -ne $temp -and ($null -eq $state.MaxTemp -or $temp -gt $state.MaxTemp)) { $state.MaxTemp = $temp }
        if ($null -ne $perf -and $state.Samples -gt 2 -and ($null -eq $state.MinPerf -or $perf -lt $state.MinPerf)) { $state.MinPerf = $perf }
        $left = $state.End - (Get-Date)
        if ($left.TotalSeconds -lt 0) { $left = New-TimeSpan }
        $tTxt = 'not reported by this PC'; if ($null -ne $temp) { $tTxt = "$temp C" }
        $pTxt = '-'; if ($null -ne $perf) { $pTxt = "$perf% of base speed" }
        $big.Text = "CPU temp: $tTxt`r`nCPU speed: $pTxt`r`nTime left: " + ('{0:mm\:ss}' -f $left)
        [void]$log.Items.Add(("{0:HH:mm:ss}  temp {1}  speed {2}" -f (Get-Date), $tTxt, $pTxt))
        $log.TopIndex = $log.Items.Count - 1
        if ((Get-Date) -ge $state.End) { & $stopAll; [void]$log.Items.Add('Finished.') }
    })
    $bStart.Add_Click({
        $state.Minutes = [int]$dur.SelectedItem
        $n = (Get-CimInstance Win32_ComputerSystem).NumberOfLogicalProcessors
        $code = "`$e = (Get-Date).AddMinutes($($state.Minutes + 1)); while ((Get-Date) -lt `$e) { for (`$i = 0; `$i -lt 200000; `$i++) { `$x = [math]::Sqrt(`$i) } }"
        $state.Pids = @()
        for ($i = 0; $i -lt $n; $i++) { $p = Start-HiddenPowerShell $code; $state.Pids += $p.Id }
        $state.Start = Get-Date
        $state.End = (Get-Date).AddMinutes($state.Minutes)
        $state.Running = $true; $state.Samples = 0; $state.MaxTemp = $null; $state.MinPerf = $null
        $bStart.Enabled = $false; $bStop.Enabled = $true
        [void]$log.Items.Add("Started $n workers for $($state.Minutes) minutes.")
        $timer.Start()
    })
    $bStop.Add_Click({ & $stopAll; [void]$log.Items.Add('Stopped early.') })
    $f.Add_FormClosing({ if ($state.Running) { & $stopAll } })
    [void]$f.ShowDialog()
    $timer.Dispose()
    if ($state.Samples -lt 3) { return }
    $ran = [math]::Round(((Get-Date) - $state.Start).TotalMinutes, 1)
    if ($ran -gt $state.Minutes) { $ran = $state.Minutes }
    $detail = "$ran min at 100%"
    if ($null -ne $state.MaxTemp) { $detail += ", max CPU temp $($state.MaxTemp) C"; $script:Facts['MaxTemp'] = $state.MaxTemp }
    if ($null -ne $state.MinPerf) {
        $detail += ", lowest speed $($state.MinPerf)% of base"
        if ($state.MinPerf -lt 60) { $detail += ' (THROTTLING)' }
    }
    Add-HwResult 'Stress test' $detail
}

# ================================================================== BACKUP / RESTORE
function Get-UserProfiles {
    @(Get-ChildItem "$env:SystemDrive\Users" -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notin @('Public', 'Default', 'Default User', 'All Users', 'defaultuser0') })
}

function Get-BackupItems([string]$Prof) {
    $items = @()
    foreach ($n in 'Desktop', 'Documents', 'Pictures', 'Videos', 'Music', 'Downloads', 'OneDrive') {
        $p = Join-Path $Prof $n
        if (Test-Path -LiteralPath $p) { $items += [pscustomobject]@{ Name = $n; Kind = 'folder'; Path = $p; On = ($n -ne 'OneDrive') } }
    }
    $items += [pscustomobject]@{ Name = 'Browser bookmarks (Chrome, Edge, Firefox)'; Kind = 'bookmarks'; Path = $Prof; On = $true }
    $items += [pscustomobject]@{ Name = 'Outlook data files (.pst)'; Kind = 'pst'; Path = (Join-Path $Prof 'AppData\Local\Microsoft\Outlook'); On = $true }
    $items += [pscustomobject]@{ Name = 'Wi-Fi networks and passwords'; Kind = 'wifi'; Path = ''; On = $true }
    $items += [pscustomobject]@{ Name = 'Windows key, program list and printers'; Kind = 'info'; Path = ''; On = $true }
    $items += [pscustomobject]@{ Name = 'Drivers (for reinstalling Windows)'; Kind = 'drivers'; Path = ''; On = $false }
    return $items
}

function Show-Backup {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Electronic Fix - Back up customer data'
    $f.Size = New-Object System.Drawing.Size(760, 600)
    $f.StartPosition = 'CenterScreen'
    $f.BackColor = [System.Drawing.Color]::White
    $f.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

    $l1 = New-Object System.Windows.Forms.Label; $l1.Text = 'Copy from user:'; $l1.AutoSize = $true; $l1.Location = New-Object System.Drawing.Point(12, 14)
    $cbUser = New-Object System.Windows.Forms.ComboBox; $cbUser.DropDownStyle = 'DropDownList'; $cbUser.Location = New-Object System.Drawing.Point(120, 10); $cbUser.Width = 220
    $profiles = Get-UserProfiles
    foreach ($p in $profiles) { [void]$cbUser.Items.Add($p.Name) }
    $l2 = New-Object System.Windows.Forms.Label; $l2.Text = 'Save to:'; $l2.AutoSize = $true; $l2.Location = New-Object System.Drawing.Point(12, 48)
    $cbDest = New-Object System.Windows.Forms.ComboBox; $cbDest.DropDownStyle = 'DropDownList'; $cbDest.Location = New-Object System.Drawing.Point(120, 44); $cbDest.Width = 440
    $bBrowse = New-Object System.Windows.Forms.Button; $bBrowse.Text = 'Browse...'; $bBrowse.Location = New-Object System.Drawing.Point(570, 42); $bBrowse.Size = New-Object System.Drawing.Size(90, 28)
    foreach ($d in @(Get-CimInstance Win32_LogicalDisk -ErrorAction SilentlyContinue | Where-Object { ($_.DriveType -eq 2 -or $_.DriveType -eq 3) -and $_.DeviceID -ne $env:SystemDrive -and $_.Size })) {
        $label = '{0}\  {1}  ({2} free)' -f $d.DeviceID, $d.VolumeName, (Format-Size $d.FreeSpace)
        [void]$cbDest.Items.Add($label)
    }
    $bBrowse.Add_Click({
        $fb = New-Object System.Windows.Forms.FolderBrowserDialog
        $fb.Description = 'Pick where to save the backup'
        if ($fb.ShowDialog() -eq 'OK') { $i = $cbDest.Items.Add($fb.SelectedPath); $cbDest.SelectedIndex = $i }
    })

    $lv = New-Object System.Windows.Forms.ListView
    $lv.View = 'Details'; $lv.CheckBoxes = $true; $lv.FullRowSelect = $true; $lv.GridLines = $true
    $lv.Location = New-Object System.Drawing.Point(12, 82); $lv.Size = New-Object System.Drawing.Size(720, 360)
    [void]$lv.Columns.Add('What to back up', 420); [void]$lv.Columns.Add('Size', 260)
    $status = New-Object System.Windows.Forms.Label; $status.Location = New-Object System.Drawing.Point(12, 450); $status.Size = New-Object System.Drawing.Size(720, 40)
    $status.Text = 'Wi-Fi passwords and the Windows key are saved as plain text - give the drive back to the customer or delete the backup after the job.'
    $bGo = New-Object System.Windows.Forms.Button; $bGo.Text = 'START BACKUP'; $bGo.Size = New-Object System.Drawing.Size(170, 38); $bGo.Location = New-Object System.Drawing.Point(462, 500)
    $bGo.BackColor = $EFRed; $bGo.ForeColor = [System.Drawing.Color]::White; $bGo.FlatStyle = 'Flat'
    $bClose = New-Object System.Windows.Forms.Button; $bClose.Text = 'Close'; $bClose.Size = New-Object System.Drawing.Size(90, 38); $bClose.Location = New-Object System.Drawing.Point(642, 500)
    $f.Controls.AddRange(@($l1, $cbUser, $l2, $cbDest, $bBrowse, $lv, $status, $bGo, $bClose))

    $state = @{ Items = @() }
    $load = {
        $lv.Items.Clear()
        $prof = Join-Path "$env:SystemDrive\Users" ([string]$cbUser.SelectedItem)
        $state.Items = @(Get-BackupItems $prof)
        $f.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
        foreach ($it in $state.Items) {
            $status.Text = "Measuring $($it.Name)..."
            [System.Windows.Forms.Application]::DoEvents()
            $size = ''
            if ($it.Kind -eq 'folder' -or $it.Kind -eq 'pst') { $size = Format-Size (Get-FolderSize $it.Path) }
            $li = New-Object System.Windows.Forms.ListViewItem([string]$it.Name)
            [void]$li.SubItems.Add($size)
            $li.Checked = $it.On
            [void]$lv.Items.Add($li)
        }
        $f.Cursor = [System.Windows.Forms.Cursors]::Default
        $status.Text = 'Tick what to copy, pick where to save it, then START BACKUP.'
    }
    $cbUser.Add_SelectedIndexChanged($load)
    $bClose.Add_Click({ $f.Close() })
    $bGo.Add_Click({
        if ($cbDest.SelectedIndex -lt 0) { [void]$script:Ask.Show('Pick where to save the backup.', 'Backup'); return }
        $destRoot = ([string]$cbDest.SelectedItem -split '  ')[0]
        $user = [string]$cbUser.SelectedItem
        $prof = Join-Path "$env:SystemDrive\Users" $user
        $dst = Join-Path $destRoot ("EF Backup - {0} - {1} - {2}" -f (Get-TicketKey), $user, (Get-Date -Format 'yyyy-MM-dd'))
        New-Item -ItemType Directory -Path $dst -Force | Out-Null
        $logFile = Join-Path $dst 'backup-log.txt'
        $done = @(); $errors = 0
        $bGo.Enabled = $false; $bClose.Enabled = $false
        for ($i = 0; $i -lt $state.Items.Count; $i++) {
            if (-not $lv.Items[$i].Checked) { continue }
            $it = $state.Items[$i]
            $status.Text = "Copying: $($it.Name)..."
            [System.Windows.Forms.Application]::DoEvents()
            switch ($it.Kind) {
                'folder' {
                    $r = Invoke-Hidden 'robocopy.exe' ("`"{0}`" `"{1}`" /E /R:1 /W:1 /XJ /MT:8 /NP /NFL /NDL /LOG+:`"{2}`"" -f $it.Path, (Join-Path $dst $it.Name), $logFile)
                    if ($r.ExitCode -ge 8) { $errors++ }
                }
                'pst' {
                    if (Test-Path -LiteralPath $it.Path) {
                        $r = Invoke-Hidden 'robocopy.exe' ("`"{0}`" `"{1}`" *.pst /R:1 /W:1 /NP /LOG+:`"{2}`"" -f $it.Path, (Join-Path $dst 'Outlook'), $logFile)
                        if ($r.ExitCode -ge 8) { $errors++ }
                    }
                }
                'bookmarks' {
                    $bm = Join-Path $dst 'Bookmarks'
                    New-Item -ItemType Directory -Path $bm -Force | Out-Null
                    foreach ($b in @(@{ N = 'Chrome'; R = 'AppData\Local\Google\Chrome\User Data' }, @{ N = 'Edge'; R = 'AppData\Local\Microsoft\Edge\User Data' })) {
                        $root = Join-Path $prof $b.R
                        foreach ($pd in @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' })) {
                            $src = Join-Path $pd.FullName 'Bookmarks'
                            if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src (Join-Path $bm ("{0}-{1}-Bookmarks" -f $b.N, $pd.Name)) -Force -ErrorAction SilentlyContinue }
                        }
                    }
                    foreach ($fp in @(Get-ChildItem (Join-Path $prof 'AppData\Roaming\Mozilla\Firefox\Profiles') -Directory -ErrorAction SilentlyContinue)) {
                        $src = Join-Path $fp.FullName 'places.sqlite'
                        if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src (Join-Path $bm ("Firefox-{0}-places.sqlite" -f $fp.Name)) -Force -ErrorAction SilentlyContinue }
                    }
                }
                'wifi' {
                    $wf = Join-Path $dst 'WiFi'
                    New-Item -ItemType Directory -Path $wf -Force | Out-Null
                    [void](Invoke-Hidden 'netsh.exe' ("wlan export profile key=clear folder=`"{0}`"" -f $wf))
                }
                'info' {
                    $key = (Get-CimInstance SoftwareLicensingService -ErrorAction SilentlyContinue).OA3xOriginalProductKey
                    $os = Get-CimInstance Win32_OperatingSystem
                    $cs = Get-CimInstance Win32_ComputerSystem
                    $lines = @("Electronic Fix - Windows info for $env:COMPUTERNAME ($(Get-Date -Format 'MMM d, yyyy'))", '',
                        "Computer: $($cs.Manufacturer) $($cs.Model)", "Windows: $($os.Caption) (build $($os.BuildNumber))")
                    if ($key) { $lines += "Windows product key (from BIOS): $key" } else { $lines += 'Windows product key: not stored in BIOS (digital license or retail key)' }
                    $lines += '', 'PRINTERS'
                    foreach ($pr in @(Get-Printer -ErrorAction SilentlyContinue)) { $lines += " - $($pr.Name)  [$($pr.DriverName)]" }
                    $lines += '', 'INSTALLED PROGRAMS'
                    foreach ($a in @(Get-InstalledApps | Sort-Object DisplayName)) { $lines += " - $($a.DisplayName) $($a.DisplayVersion)" }
                    Set-Content -LiteralPath (Join-Path $dst 'Windows info and programs.txt') -Value $lines -Encoding UTF8
                }
                'drivers' {
                    $dd = Join-Path $dst 'Drivers'
                    New-Item -ItemType Directory -Path $dd -Force | Out-Null
                    [void](Invoke-Hidden 'pnputil.exe' ("/export-driver * `"{0}`"" -f $dd))
                }
            }
            $done += $it.Name
        }
        Set-Content -LiteralPath (Join-Path $dst 'READ ME.txt') -Value @(
            'Backup made by Electronic Fix PC Checkup.',
            'To put it back: run the tool on the new/reset PC, signed in as the customer, then Fixes > Restore from backup and pick this folder.',
            'This folder contains Wi-Fi passwords and the Windows key - keep it private.') -Encoding UTF8
        $total = Format-Size (Get-FolderSize $dst)
        $msg = "Data backup - $total copied to $dst (" + (Join-Short $done 12) + ')'
        Add-FixEntry FIX $msg
        if ($errors -gt 0) { Add-FixEntry WARN "Backup: $errors folder(s) had files that could not be copied - see backup-log.txt" }
        $status.Text = "Done: $total saved to $dst"
        $bGo.Enabled = $true; $bClose.Enabled = $true
    })
    $f.Add_Shown({
        $me = [Environment]::UserName
        $idx = $cbUser.Items.IndexOf($me)
        if ($idx -lt 0 -and $cbUser.Items.Count -gt 0) { $idx = 0 }
        if ($idx -ge 0) { $cbUser.SelectedIndex = $idx }
        if ($cbDest.Items.Count -gt 0) { $cbDest.SelectedIndex = 0 }
    })
    [void]$f.ShowDialog()
}

function Show-Restore {
    $fb = New-Object System.Windows.Forms.FolderBrowserDialog
    $fb.Description = 'Pick the "EF Backup - ..." folder to restore from'
    if ($fb.ShowDialog() -ne 'OK') { return }
    $src = $fb.SelectedPath
    $map = [ordered]@{
        'Desktop'   = [Environment]::GetFolderPath('Desktop')
        'Documents' = [Environment]::GetFolderPath('MyDocuments')
        'Pictures'  = [Environment]::GetFolderPath('MyPictures')
        'Videos'    = [Environment]::GetFolderPath('MyVideos')
        'Music'     = [Environment]::GetFolderPath('MyMusic')
        'Downloads' = (Join-Path $env:USERPROFILE 'Downloads')
        'OneDrive'  = (Join-Path $env:USERPROFILE 'OneDrive')
        'Outlook'   = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Outlook Files')
    }
    $parts = @()
    foreach ($k in $map.Keys) {
        $p = Join-Path $src $k
        if (Test-Path -LiteralPath $p) { $parts += [pscustomobject]@{ Text = "$k  ->  $($map[$k])"; Detail = (Format-Size (Get-FolderSize $p)); Checked = $true; Kind = 'folder'; From = $p; To = $map[$k]; Name = $k } }
    }
    if (Test-Path -LiteralPath (Join-Path $src 'WiFi')) { $parts += [pscustomobject]@{ Text = 'Wi-Fi networks and passwords'; Detail = ''; Checked = $true; Kind = 'wifi'; From = (Join-Path $src 'WiFi'); Name = 'Wi-Fi' } }
    if (Test-Path -LiteralPath (Join-Path $src 'Drivers')) { $parts += [pscustomobject]@{ Text = 'Drivers (only on the SAME computer model)'; Detail = ''; Checked = $false; Kind = 'drivers'; From = (Join-Path $src 'Drivers'); Name = 'drivers' } }
    if (Test-Path -LiteralPath (Join-Path $src 'Bookmarks')) { $parts += [pscustomobject]@{ Text = 'Chrome / Edge bookmarks (close browsers; replaces current bookmarks)'; Detail = ''; Checked = $false; Kind = 'bookmarks'; From = (Join-Path $src 'Bookmarks'); Name = 'bookmarks' } }
    if ($parts.Count -eq 0) { [void]$script:Ask.Show('That folder does not look like an Electronic Fix backup.', 'Restore'); return }
    $sel = Show-Checklist -Title 'Restore from backup' -Columns 'Restore', 'Size' -ApplyText 'Restore selected' -Items $parts `
        -Intro "Restores into the Windows account that is signed in now ($env:USERNAME). Existing newer files are not overwritten.`r`nFirefox bookmarks: copy the places.sqlite file by hand if needed."
    if ($null -eq $sel) { return }
    $done = @()
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    for ($i = 0; $i -lt $parts.Count; $i++) {
        if (-not $sel[$i]) { continue }
        $pt = $parts[$i]
        Set-Status "Restoring: $($pt.Name)..."
        switch ($pt.Kind) {
            'folder' { [void](Invoke-Hidden 'robocopy.exe' ("`"{0}`" `"{1}`" /E /XO /R:1 /W:1 /XJ /MT:8 /NP /NFL /NDL" -f $pt.From, $pt.To)) }
            'wifi' { foreach ($x in @(Get-ChildItem -LiteralPath $pt.From -Filter *.xml -ErrorAction SilentlyContinue)) { [void](Invoke-Hidden 'netsh.exe' ("wlan add profile filename=`"{0}`" user=all" -f $x.FullName)) } }
            'drivers' { [void](Invoke-Hidden 'pnputil.exe' ("/add-driver `"{0}\*.inf`" /subdirs /install" -f $pt.From)) }
            'bookmarks' {
                foreach ($b in @(Get-ChildItem -LiteralPath $pt.From -File -ErrorAction SilentlyContinue)) {
                    if ($b.Name -match '^(Chrome|Edge)-(.+)-Bookmarks$') {
                        $root = 'Google\Chrome'; if ($matches[1] -eq 'Edge') { $root = 'Microsoft\Edge' }
                        $target = Join-Path $env:LOCALAPPDATA "$root\User Data\$($matches[2])"
                        if (Test-Path -LiteralPath $target) { Copy-Item -LiteralPath $b.FullName (Join-Path $target 'Bookmarks') -Force -ErrorAction SilentlyContinue }
                    }
                }
            }
        }
        $done += $pt.Name
    }
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    if ($done.Count -gt 0) { Add-FixEntry FIX ("Restored from backup - " + (Join-Short $done 12)) }
    Set-Status 'Restore finished.'
}

# ================================================================== MALWARE SCAN + BROWSERS
function Get-ExtName([string]$Dir, [string]$Name) {
    if ($Name -notlike '__MSG_*') { return $Name }
    $key = $Name -replace '^__MSG_', '' -replace '__$', ''
    foreach ($loc in 'en', 'en_US', 'en_GB') {
        $mf = Join-Path $Dir "_locales\$loc\messages.json"
        if (Test-Path -LiteralPath $mf) {
            try {
                $m = Get-Content -LiteralPath $mf -Raw | ConvertFrom-Json
                foreach ($p in $m.PSObject.Properties) { if ($p.Name -ieq $key) { return [string]$p.Value.message } }
            } catch {}
        }
    }
    return $key
}

function Get-BrowserExtensions {
    $out = @()
    foreach ($b in @(@{ N = 'Chrome'; R = "$env:LOCALAPPDATA\Google\Chrome\User Data" }, @{ N = 'Edge'; R = "$env:LOCALAPPDATA\Microsoft\Edge\User Data" })) {
        foreach ($pd in @(Get-ChildItem -LiteralPath $b.R -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' })) {
            foreach ($ext in @(Get-ChildItem (Join-Path $pd.FullName 'Extensions') -Directory -ErrorAction SilentlyContinue)) {
                $ver = Get-ChildItem -LiteralPath $ext.FullName -Directory -ErrorAction SilentlyContinue | Select-Object -Last 1
                if (-not $ver) { continue }
                $mf = Join-Path $ver.FullName 'manifest.json'
                if (-not (Test-Path -LiteralPath $mf)) { continue }
                try {
                    $m = Get-Content -LiteralPath $mf -Raw | ConvertFrom-Json
                    $n = Get-ExtName $ver.FullName ([string]$m.name)
                    if ($n) { $out += [pscustomobject]@{ Browser = $b.N; Name = $n; Id = $ext.Name; Dir = $ext.FullName } }
                } catch {}
            }
        }
    }
    foreach ($fp in @(Get-ChildItem "$env:APPDATA\Mozilla\Firefox\Profiles" -Directory -ErrorAction SilentlyContinue)) {
        $ej = Join-Path $fp.FullName 'extensions.json'
        if (Test-Path -LiteralPath $ej) {
            try {
                $j = Get-Content -LiteralPath $ej -Raw | ConvertFrom-Json
                foreach ($a in @($j.addons)) { if ($a.location -eq 'app-profile' -and $a.defaultLocale.name) { $out += [pscustomobject]@{ Browser = 'Firefox'; Name = [string]$a.defaultLocale.name; Id = [string]$a.id; Dir = [string]$a.path } } }
            } catch {}
        }
    }
    return ($out | Sort-Object Browser, Name -Unique)
}

function Write-BrowserExtensions {
    $exts = @(Get-BrowserExtensions)
    if ($exts.Count -eq 0) { return }
    $bad = 'coupon|search|pdf converter|converter|weather|shopping|deals|savings|package track|recipe|manuals|maps.*directions|tv stream|speed ?test|safe ?brows|new tab'
    $builtin = 'Chrome Web Store Payments|Google Docs Offline|Edge relevant text changes|Microsoft Clipboard Extension|Google Translate|Slides|Docs|Sheets'
    foreach ($e in $exts) {
        if ($e.Name -match $builtin) { continue }
        if ($e.Name -match $bad) { Write-Result WARN "$($e.Browser) extension: $($e.Name) - often adware" 'extensions' }
        else { Write-Result INFO "$($e.Browser) extension: $($e.Name)" }
    }
}

function Show-MalwareScan { Select-Page 'Malware' }

function Test-DefenderActive {
    try { $mp = Get-MpComputerStatus -ErrorAction Stop } catch { $mp = $null }
    return [bool]($mp -and $mp.AntivirusEnabled)
}

function Invoke-DefenderQuickScan {
    if (-not (Test-DefenderActive)) {
        $r0 = $script:Ask.Show("Microsoft Defender is not the active antivirus on this PC.`r`n`r`nRun Microsoft Safety Scanner instead (works alongside any antivirus)?", 'Malware scan', 'YesNo')
        if ("$r0" -eq 'Yes') { Invoke-SafetyScanner }
        return
    }
    $start = Get-Date
    Set-Status 'Updating virus definitions...'
    try { Update-MpSignature -ErrorAction SilentlyContinue } catch {}
    $p = Start-HiddenPowerShell 'Start-MpScan -ScanType QuickScan'
    Wait-Process2 $p 'Quick scan running...'
    $threats = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { $_.InitialDetectionTime -ge $start.AddMinutes(-1) })
    if ($threats.Count -eq 0) { Add-FixEntry FIX 'Malware scan (Defender quick scan) - no threats found' }
    else {
        $names = @()
        foreach ($t in $threats) {
            $info = Get-MpThreat -ThreatID $t.ThreatID -ErrorAction SilentlyContinue
            if ($info) { $names += $info.ThreatName } else { $names += "Threat $($t.ThreatID)" }
        }
        try { Remove-MpThreat -ErrorAction SilentlyContinue } catch {}
        Add-FixEntry FIX ("Malware scan (Defender quick scan) - $($threats.Count) threat(s) found and removed: " + (Join-Short ($names | Select-Object -Unique) 8))
    }
    Set-Status 'Quick scan finished.'

}

function Start-DefenderFullScan {
    if (-not (Test-DefenderActive)) { [void]$script:Ask.Show('Microsoft Defender is not the active antivirus on this PC.', 'Malware scan'); return }
    [void](Start-HiddenPowerShell "Write-Host 'Electronic Fix - Microsoft Defender FULL scan. Leave this window open.' -ForegroundColor Red; Update-MpSignature; Start-MpScan -ScanType FullScan; Write-Host 'Finished. Threats found:'; Get-MpThreat | Format-Table ThreatName, IsActive -AutoSize" -Visible)
    Add-FixEntry FIX 'Malware scan - Defender full scan started in a separate window'
}

function Start-DefenderOfflineScan {
    if (-not (Test-DefenderActive)) { [void]$script:Ask.Show('Microsoft Defender is not the active antivirus on this PC.', 'Malware scan'); return }
    $r = $script:Ask.Show("The PC will restart within a minute and scan for about 15 minutes before Windows loads.`r`n`r`nSave the reports first! Continue?", 'Offline scan', 'YesNo', 'Warning')
    if ("$r" -eq 'Yes') { Add-FixEntry FIX 'Malware scan - Defender offline scan scheduled (PC restarts)'; Start-MpWDOScan }
}

# RKill is BleepingComputer's software. Its terms forbid bundling it with or having it
# downloaded automatically by any application, so this tool only opens the official page.
function Open-RKillPage {
    $msg = "RKill stops malware that is running right now, so scanners like Defender, Safety Scanner or AdwCleaner can do their job. Run it first, then scan straight away without restarting.`r`n`r`n" +
        "It is made by BleepingComputer, not Electronic Fix, and is used under BleepingComputer's own terms. " +
        "This tool only opens the official download page - download it and run it yourself.`r`n`r`n" +
        "Open the official RKill page now?"
    $r = $script:Ask.Show($msg, 'RKill', 'YesNo', 'Information')
    if ("$r" -ne 'Yes') { return }
    Start-Process 'https://www.bleepingcomputer.com/download/rkill/'
    Add-FixEntry INFO 'RKill - official download page opened (run separately by the tech)'
}

# AdwCleaner is Malwarebytes' software under its own license. This tool does NOT
# download, bundle, launch, script or read AdwCleaner - it only opens the official page.
function Open-AdwCleanerPage {
    $msg = "Malwarebytes AdwCleaner removes adware, junk toolbars and browser hijackers.`r`n`r`n" +
        "It is made by Malwarebytes, not Electronic Fix, and is used under Malwarebytes' own license agreement. " +
        "This tool only opens the official download page - download it and run it yourself, then review what it finds before cleaning.`r`n`r`n" +
        "Open the official Malwarebytes AdwCleaner page now?"
    $r = $script:Ask.Show($msg, 'Malwarebytes AdwCleaner', 'YesNo', 'Information')
    if ("$r" -ne 'Yes') { return }
    Start-Process 'https://www.malwarebytes.com/adwcleaner'
    Add-FixEntry INFO 'Malwarebytes AdwCleaner - official download page opened (run separately by the tech)'
}

function Invoke-BrowserReset {
    $chrome = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe", "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    $edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    $opened = @()
    if ($chrome) { Start-Process $chrome 'chrome://settings/resetProfileSettings'; $opened += 'Chrome' }
    if ($edge) { Start-Process $edge 'edge://settings/resetProfileSettings'; $opened += 'Edge' }
    if ($opened.Count -eq 0) { [void]$script:Ask.Show('Chrome and Edge were not found.', 'Reset browsers'); return }
    [void]$script:Ask.Show("The reset page is open in: $($opened -join ', ').`r`n`r`nClick 'Reset settings' in each. This removes hijacked home pages, search engines and extensions but keeps bookmarks, history and passwords.`r`n`r`nClick OK here when done.", 'Reset browsers')
    $r = $script:Ask.Show('Did you reset them?', 'Reset browsers', 'YesNo')
    if ("$r" -eq 'Yes') { Add-FixEntry FIX ("Browser settings reset - " + ($opened -join ', ') + ' (home page, search engine and extensions)') }
}

# ================================================================== APPS (winget)
function Get-Winget {
    $c = Get-Command winget.exe -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $p = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path $p) { return $p }
    $pkg = Get-ChildItem "$env:ProgramFiles\WindowsApps\Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe\winget.exe" -ErrorAction SilentlyContinue | Select-Object -Last 1
    if ($pkg) { return $pkg.FullName }
    return $null
}

# Direct-from-publisher installers, used when winget fails (e.g. Chrome hash mismatch, Discord per-user installs)
$script:FallbackInstallers = @{
    'Google.Chrome'   = @{ Url = 'https://dl.google.com/chrome/install/latest/chrome_installer.exe'; Args = '/silent /install'; Match = 'Google Chrome' }
    'Discord.Discord' = @{ Url = 'https://discord.com/api/download?platform=win'; Args = '-s'; Match = 'Discord' }
    'Spotify.Spotify' = @{ Url = 'https://download.scdn.co/SpotifySetup.exe'; Args = '/silent'; Match = 'Spotify' }
    'Zoom.Zoom'       = @{ Url = 'https://zoom.us/client/latest/ZoomInstallerFull.exe?archType=x64'; Args = '/silent'; Match = 'Zoom' }
}

function Get-WingetReason([string]$Text) {
    $clean = ($Text -replace '[^\x20-\x7E\r\n]', '')
    $lines = @($clean -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '[A-Za-z]{4}' -and $_ -notmatch '^(Found|This application|Microsoft is not|Downloading|Successfully verified|Starting package)' })
    if ($lines.Count -eq 0) { return 'unknown error' }
    $r = $lines[-1]
    if ($r.Length -gt 90) { $r = $r.Substring(0, 87) + '...' }
    return $r
}

function Test-AppInstalled([string]$Match) {
    if (-not $Match) { return $false }
    return (@(Get-InstalledApps | Where-Object { $_.DisplayName -like "*$Match*" }).Count -gt 0)
}

function Install-OneApp($App, [string]$Wg) {
    $log = Join-Path (Get-ReportFolder) 'app-install-log.txt'
    $fb = $null
    if ($script:FallbackInstallers.ContainsKey([string]$App.Id)) { $fb = $script:FallbackInstallers[[string]$App.Id] }
    $match = [string]$App.Name
    if ($fb) { $match = $fb.Match }
    $base = "install --id $($App.Id) -e --silent --accept-package-agreements --accept-source-agreements"
    $reason = ''
    foreach ($extra in @('', ' --scope user', ' --source winget')) {
        if ($extra) { Set-Status "Retrying $($App.Name) ($($extra.Trim()))..." } else { Set-Status "Installing $($App.Name)..." }
        $r = Invoke-Hidden $Wg ($base + $extra)
        Add-Content -LiteralPath $log -Value ("==== {0}  {1}{2}  exit {3}`r`n{4}" -f (Get-Date), $App.Name, $extra, $r.ExitCode, $r.Output) -ErrorAction SilentlyContinue
        if ($r.ExitCode -eq 0 -or $r.Output -match 'already installed') { return [pscustomobject]@{ Ok = $true; How = '' } }
        $reason = Get-WingetReason $r.Output
        if (Test-AppInstalled $match) { return [pscustomobject]@{ Ok = $true; How = '' } }
    }
    $url = [string]$App.Url
    $args2 = [string]$App.Args
    if (-not $url -and $fb) { $url = $fb.Url; $args2 = $fb.Args }
    if ($url) {
        $file = Join-Path $env:TEMP ('ef-' + (([string]$App.Id) -replace '[^\w]', '') + '.exe')
        try {
            Set-Status "Downloading $($App.Name) from the publisher..."
            $wc = New-Object System.Net.WebClient
            $wc.Headers.Add('User-Agent', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)')
            $wc.DownloadFile($url, $file)
            $p = Start-Process -FilePath $file -ArgumentList $args2 -PassThru
            $null = $p.Handle
            Wait-Process2 $p "Installing $($App.Name) (direct download)..."
            Start-Sleep -Seconds 3
            if ($p.ExitCode -eq 0 -or (Test-AppInstalled $match)) { return [pscustomobject]@{ Ok = $true; How = ' (direct download)' } }
            $reason = "publisher installer exit code $($p.ExitCode)"
        } catch { $reason = "download failed: $($_.Exception.Message)" }
        finally { Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue }
    }
    if (Test-AppInstalled $match) { return [pscustomobject]@{ Ok = $true; How = '' } }
    return [pscustomobject]@{ Ok = $false; Reason = $reason }
}

function Show-AppInstaller {
    $wg = Get-Winget
    if (-not (Assert-Online 'download and install apps')) { return }
    if (-not $wg) { [void]$script:Ask.Show("Windows' app installer (winget) isn't on this PC.`r`nUpdate 'App Installer' from the Microsoft Store, then try again.", 'Install apps'); return }
    $apps = @($script:Settings.Apps)
    if ($apps.Count -eq 0) { [void]$script:Ask.Show('No apps listed in settings.json.', 'Install apps'); return }
    $items = foreach ($a in $apps) { [pscustomobject]@{ Text = $a.Name; Detail = $a.Id; Checked = [bool]$a.Default } }
    $sel = Show-Checklist -Title 'Install apps' -Columns 'App', 'Package' -ApplyText 'Install selected' -Items @($items) `
        -Intro "Installs the latest version of each app using Windows' built-in installer. If that fails, it retries for this user,`r`nthen downloads straight from the publisher (Chrome, Discord, Spotify, Zoom). Edit the list in settings.json."
    if ($null -eq $sel) { return }
    $ok = @(); $bad = @()
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    Set-Status 'Refreshing the app catalogue...'
    [void](Invoke-Hidden $wg 'source update')
    $count = @($sel | Where-Object { $_ }).Count
    $n = 0
    $progress.Maximum = [math]::Max(1, $count); $progress.Value = 0
    for ($i = 0; $i -lt $apps.Count; $i++) {
        if (-not $sel[$i]) { continue }
        $n++
        Set-Status "Installing $n of ${count}: $($apps[$i].Name)..."
        $res = Install-OneApp $apps[$i] $wg
        $progress.Value = $n
        if ($res.Ok) { $ok += ($apps[$i].Name + $res.How) } else { $bad += "$($apps[$i].Name) ($($res.Reason))" }
    }
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    if ($ok.Count -gt 0) { Add-FixEntry FIX ("Installed apps - " + ($ok -join ', ')) }
    foreach ($b in $bad) { Add-FixEntry WARN "Could not install: $b" }
    if ($bad.Count -gt 0) {
        $r = $script:Ask.Show("Installed: $($ok.Count)    Failed: $($bad.Count)`r`n`r`n" + ($bad -join "`r`n") + "`r`n`r`nOpen the install log to see why?", 'Install apps', 'YesNo', 'Warning')
        if ("$r" -eq 'Yes') { Start-Process notepad.exe -ArgumentList ('"' + (Join-Path (Get-ReportFolder) 'app-install-log.txt') + '"') }
    }
    Set-Status "Install apps finished: $($ok.Count) installed, $($bad.Count) failed."
}

function Invoke-UpdateEverything {
    if (-not (Assert-Online 'download updates')) { return }
    $r = $script:Ask.Show("Update all installed programs and start Windows Update?`r`n`r`nProgram updates run in their own window (can take 10+ minutes). Windows Update settings will open - install everything there and restart when asked.", 'Update everything', 'YesNo')
    if ("$r" -ne 'Yes') { return }
    $wg = Get-Winget
    $parts = @()
    if ($wg) {
        Start-Process -FilePath $wg -ArgumentList 'upgrade --all --silent --accept-package-agreements --accept-source-agreements --include-unknown'
        $parts += 'program updates started'
    }
    try { Start-Process "$env:SystemRoot\System32\UsoClient.exe" 'StartInteractiveScan' -WindowStyle Hidden -ErrorAction Stop } catch {}
    Start-Process 'ms-settings:windowsupdate'
    $parts += 'Windows Update check started'
    Add-FixEntry FIX ("Update everything - " + ($parts -join '; '))
}

# ================================================================== FULL SERVICE
function Invoke-FullService([switch]$NoAsk) {
    $msg = "Run the Electronic Fix full service?`r`n`r`n" +
           "1. Create a restore point`r`n2. Cleaner (default items - browsers should be closed)`r`n3. Turn off ads, tips and pop-ups (not notifications or Game Bar)`r`n" +
           "4. Turn off common startup apps (Spotify, Steam, Discord, Teams...)`r`n5. Power plan to Balanced if on Power saver`r`n6. Flush DNS`r`n7. Add Electronic Fix support info and desktop shortcut`r`n8. Run the full checkup`r`n`r`n" +
           "Takes about 5-10 minutes."
    if (-not $NoAsk) {
        $r = $script:Ask.Show($msg, 'Full service', 'YesNo', 'Question')
        if ("$r" -ne 'Yes') { return }
    }
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor

    & $FixRestorePoint

    Set-Status 'Full service: cleaning...'
    $before = 0; $after = 0; $names = @()
    foreach ($t in $script:CleanTargets) {
        if (-not $t.On) { continue }
        $before += Get-CleanSize $t
        Invoke-CleanTarget $t
        $after += Get-CleanSize $t
        $names += ($t.Name -replace '\s*\(.*\)$', '')
    }
    Add-FixEntry FIX ("Cleaner - freed $(Format-Size ([math]::Max([double]0, [double]($before - $after)))) (" + (Join-Short $names 12) + ')')

    Set-Status 'Full service: ads and pop-ups...'
    $blocked = @()
    foreach ($t in @(Get-Tweaks)) {
        if ($t.Name -like 'ALL app notification*' -or $t.Name -like 'Xbox Game Bar*') { continue }
        if (-not (Get-TweakBlocked $t)) { [void](Set-Tweak $t $true); $blocked += $t.Name }
    }
    if ($blocked.Count -gt 0) { Add-FixEntry FIX ("Ads, tips and pop-ups - turned off: " + (Join-Short $blocked 20)) }

    Set-Status 'Full service: startup apps...'
    $off = @()
    $patterns = @($script:Settings.FullServiceStartupDisable)
    foreach ($s in @(Get-StartupItems)) {
        if (-not $s.Enabled) { continue }
        foreach ($pat in $patterns) {
            if ($pat -and ($s.Name -like "*$pat*" -or $s.Command -like "*$pat*")) { Set-StartupEnabled $s $false; $off += $s.Name; break }
        }
    }
    if ($off.Count -gt 0) { Add-FixEntry FIX ("Startup apps - disabled $($off.Count): " + (Join-Short $off)) }

    $plan = (powercfg /getactivescheme) -join ' '
    if ($plan -match 'saver') { & $FixPower }
    & $FixDns
    if ($script:Settings.FullServiceAddSupportInfo -ne $false) {
        $added = @()
        if (-not (Test-SupportInfo)) { try { Set-SupportInfo $true; $added += 'support info in Settings > About' } catch {} }
        if (-not (Test-SupportShortcut)) { try { Set-SupportShortcut $true; $added += 'desktop shortcut' } catch {} }
        if ($added.Count -gt 0) { Add-FixEntry FIX ("Electronic Fix in Windows - added " + ($added -join ' and ')) }
    }
    $form.Cursor = [System.Windows.Forms.Cursors]::Default

    foreach ($b in $boxes) { if ($b.Tag -ne 'Test-RefurbReady') { $b.Checked = ($b.Tag -ne 'Test-DiskSpeed') } }
    Invoke-Checkup
    Set-Status 'Full service done. Restart the PC to finish startup changes, then SAVE REPORTS.'
}

# ================================================================== GPU
function Get-GpuVram([string]$Name) {
    $base = 'HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    foreach ($k in @(Get-ChildItem $base -ErrorAction SilentlyContinue)) {
        $p = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
        if (-not $p -or $p.DriverDesc -ne $Name) { continue }
        $q = $p.'HardwareInformation.qwMemorySize'
        if ($q) { return [double]$q }
        $m = $p.'HardwareInformation.MemorySize'
        if ($m -is [byte[]] -and $m.Length -ge 4) { return [double][BitConverter]::ToUInt32($m, 0) }
        if ($m) { return [double]$m }
    }
    return $null
}

function Get-GpuLoad {
    $e = @(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '*engtype_3D*' })
    if ($e.Count -eq 0) { return $null }
    $max = 0
    foreach ($g in ($e | Group-Object { [regex]::Match($_.Name, 'luid_0x[0-9a-fA-F]+_0x[0-9a-fA-F]+').Value })) {
        $sum = ($g.Group | Measure-Object -Property UtilizationPercentage -Sum).Sum
        if ($sum -gt $max) { $max = $sum }
    }
    return [int][math]::Min([double]100, [double]$max)
}

function Get-NvidiaSmi {
    $cmd = Get-Command nvidia-smi -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    if (Test-Path "$env:SystemRoot\System32\nvidia-smi.exe") { return "$env:SystemRoot\System32\nvidia-smi.exe" }
    return $null
}

function Get-GpuTemp {
    $smi = Get-NvidiaSmi
    if (-not $smi) { return $null }
    $t = & $smi --query-gpu=temperature.gpu --format=csv,noheader 2>$null | Select-Object -First 1
    if ($t -match '^\s*(\d+)') { return [int]$matches[1] }
    return $null
}

function Test-Gpu {
    Write-Result HEAD 'Graphics Card (GPU)'
    foreach ($g in @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)) {
        $vram = Get-GpuVram $g.Name
        $vtxt = ''
        if ($vram -and $vram -gt 0) { $vtxt = " ($(Format-Size $vram) video memory)" }
        Write-Result INFO "GPU: $($g.Name)$vtxt"
        if ($g.Name -match 'Microsoft Basic Display|Microsoft Basic Render') { Write-Result FAIL 'Graphics driver: NOT installed (Basic Display Adapter)'; continue }
        if ($g.DriverDate) {
            $age = ((Get-Date) - [datetime]$g.DriverDate).Days
            $dtxt = "Driver $($g.DriverVersion) from $(([datetime]$g.DriverDate).ToString('MMM yyyy'))"
            if ($age -gt 730) { Write-Result WARN "Graphics driver: $dtxt - over 2 years old, update recommended" 'drivers' }
            elseif ($age -gt 365) { Write-Result INFO "Graphics driver: $dtxt" }
            else { Write-Result PASS "Graphics driver: $dtxt" }
        }
        if ($g.CurrentHorizontalResolution) {
            Write-Result INFO ("Display: {0} x {1} at {2} Hz" -f $g.CurrentHorizontalResolution, $g.CurrentVerticalResolution, $g.CurrentRefreshRate)
        }
        if ($g.Status -and $g.Status -ne 'OK') { Write-Result FAIL "Windows reports the GPU status as: $($g.Status)" }
    }
    $since = (Get-Date).AddDays(-30)
    $tdr = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 4101; StartTime = $since } -ErrorAction SilentlyContinue)
    $script:Facts['GpuCrash'] = $tdr.Count
    if ($tdr.Count -ge 3) { Write-Result FAIL "Display driver crashes: $($tdr.Count) in 30 days (screen went black and came back) - possible GPU fault" 'drivers' }
    elseif ($tdr.Count -gt 0) { Write-Result WARN "Display driver crashes: $($tdr.Count) in 30 days (last $($tdr[0].TimeCreated.ToString('MMM d')))" 'drivers' }
    else { Write-Result PASS 'Display driver crashes: none in 30 days' }
    $bs = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $since } -ErrorAction SilentlyContinue |
        Where-Object { $_.Message -match '0x0000011[679]|0x0000010e|0x00000113' })
    if ($bs.Count -gt 0) { $script:Facts['GpuCrash'] = [int]$script:Facts['GpuCrash'] + 3; Write-Result FAIL "Graphics-related blue screens: $($bs.Count) in 30 days" 'drivers' }
    $smi = Get-NvidiaSmi
    if ($smi) {
        $t = Get-GpuTemp
        if ($null -ne $t) {
            if ($t -ge 85) { Write-Result WARN "GPU temperature (idle): $t C - hot" } else { Write-Result PASS "GPU temperature (idle): $t C" }
        }
    }
}

$script:GpuStressHtml = @'
<!DOCTYPE html><html><head><meta charset="utf-8"><title>Electronic Fix GPU Stress Test</title>
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden;font-family:Segoe UI,Arial,sans-serif}
canvas{width:100%;height:100%;display:block}
#hud{position:fixed;left:16px;top:16px;background:rgba(0,0,0,.6);color:#fff;padding:12px 16px;border-radius:10px;font-size:15px;line-height:1.5}
#hud b{color:#ff4d4d}#warn{position:fixed;inset:0;display:none;align-items:center;justify-content:center;background:#b00000;color:#fff;font-size:42px;font-weight:bold;text-align:center}</style></head>
<body><canvas id="c"></canvas>
<div id="hud"><b>ELECTRONIC FIX</b> GPU stress test<br><span id="info">Starting...</span><br>Watch for lines, flashing blocks, freezes or a black screen.<br>Press Alt+F4 (or Stop in the monitor window) to end.</div>
<div id="warn"></div>
<script>
var c=document.getElementById('c'),info=document.getElementById('info'),warn=document.getElementById('warn');
function fail(msg){warn.style.display='flex';warn.innerHTML=msg;}
var gl=c.getContext('webgl',{antialias:false,powerPreference:'high-performance'});
if(!gl){fail('WebGL is not available<br>The graphics driver may be missing or broken');}
else{
var renderer='unknown';var dbg=gl.getExtension('WEBGL_debug_renderer_info');if(dbg){renderer=gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL);}
var software=/SwiftShader|Basic Render|llvmpipe|Software/i.test(renderer);
c.addEventListener('webglcontextlost',function(e){e.preventDefault();fail('GPU STOPPED RESPONDING<br><span style="font-size:24px">The graphics driver crashed and reset during the test</span>');},false);
var vs='attribute vec2 p;void main(){gl_Position=vec4(p,0.0,1.0);}';
var fs=['precision highp float;uniform vec2 r;uniform float t;',
'float map(vec3 p){vec3 z=p;float dr=1.0;float rr=0.0;for(int i=0;i<8;i++){rr=length(z);if(rr>2.0)break;',
'float th=acos(clamp(z.z/rr,-1.0,1.0))*8.0+t*0.4;float ph=atan(z.y,z.x)*8.0;dr=pow(rr,7.0)*8.0*dr+1.0;',
'z=pow(rr,8.0)*vec3(sin(th)*cos(ph),sin(ph)*sin(th),cos(th))+p;}return 0.5*log(rr)*rr/dr;}',
'void main(){vec2 uv=(gl_FragCoord.xy-0.5*r)/r.y;float a=t*0.25;mat2 m=mat2(cos(a),-sin(a),sin(a),cos(a));',
'vec3 ro=vec3(0.0,0.0,-3.1);ro.xz=m*ro.xz;vec3 rd=normalize(vec3(uv,1.8));rd.xz=m*rd.xz;float d=0.0;float s=1.0;float st=0.0;',
'for(int i=0;i<180;i++){s=map(ro+rd*d);if(s<0.0008||d>7.0)break;d+=s;st+=1.0;}',
'vec3 col=vec3(0.04,0.04,0.07)+0.06*vec3(uv.y+0.5)+vec3(0.5,0.05,0.05)*pow(st/180.0,1.5);',
'if(d<7.0){vec3 q=ro+rd*d;vec2 e=vec2(0.0008,0.0);vec3 n=normalize(vec3(map(q+e.xyy)-map(q-e.xyy),map(q+e.yxy)-map(q-e.yxy),map(q+e.yyx)-map(q-e.yyx)));',
'float l=clamp(dot(n,normalize(vec3(0.6,0.8,-0.5))),0.0,1.0);float ao=clamp(1.0-st/120.0,0.2,1.0);col=mix(vec3(0.85,0.08,0.08),vec3(1.0,0.95,0.9),l*l)*(0.45+0.55*l)*ao;}',
'gl_FragColor=vec4(col,1.0);}'].join('\n');
function sh(type,src){var s=gl.createShader(type);gl.shaderSource(s,src);gl.compileShader(s);return s;}
var pr=gl.createProgram();gl.attachShader(pr,sh(gl.VERTEX_SHADER,vs));gl.attachShader(pr,sh(gl.FRAGMENT_SHADER,fs));gl.linkProgram(pr);gl.useProgram(pr);
var b=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,b);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),gl.STATIC_DRAW);
var loc=gl.getAttribLocation(pr,'p');gl.enableVertexAttribArray(loc);gl.vertexAttribPointer(loc,2,gl.FLOAT,false,0,0);
var ur=gl.getUniformLocation(pr,'r'),ut=gl.getUniformLocation(pr,'t');
var scale=0.5,last=performance.now(),start=last,frames=0,fps=0,acc=0;
function size(){var dpr=window.devicePixelRatio||1;c.width=Math.max(64,Math.floor(innerWidth*dpr*scale));c.height=Math.max(64,Math.floor(innerHeight*dpr*scale));gl.viewport(0,0,c.width,c.height);}
size();window.addEventListener('resize',size);
function frame(now){var dt=now-last;last=now;frames++;acc+=dt;
if(acc>1000){fps=Math.round(frames*1000/acc);frames=0;acc=0;
if(fps<12&&scale>0.25){scale*=0.85;size();}else if(fps>40&&scale<1.0){scale=Math.min(1.0,scale*1.1);size();}
var sec=Math.floor((now-start)/1000);
info.innerHTML='GPU: '+renderer+'<br>'+fps+' frames/sec &middot; '+c.width+' x '+c.height+' &middot; '+Math.floor(sec/60)+'m '+(sec%60)+'s'+(software?'<br><b>WARNING: running in SOFTWARE mode - GPU driver not used</b>':'');}
gl.uniform2f(ur,c.width,c.height);gl.uniform1f(ut,(now-start)/1000);gl.drawArrays(gl.TRIANGLE_STRIP,0,4);requestAnimationFrame(frame);}
requestAnimationFrame(frame);}
</script></body></html>
'@

# Edge/Chrome hand the window to another process and the first one exits, so the test
# window is found by its own profile folder instead of the process that was started.
function Get-GpuTestProcs {
    @(Get-CimInstance Win32_Process -Filter "Name='msedge.exe' OR Name='chrome.exe'" -ErrorAction SilentlyContinue |
      Where-Object { $_.CommandLine -like '*ef-gpu-profile*' })
}
function Stop-GpuTestBrowser {
    foreach ($p in (Get-GpuTestProcs)) { try { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue } catch {} }
}

function Show-GpuStressTest {
    $browser = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
                 "$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe") |
               Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $browser) { [void]$script:Ask.Show('Microsoft Edge or Chrome is needed to run the GPU stress test.', 'GPU stress test'); return }
    $html = Join-Path $env:TEMP 'ef-gpu-stress.html'
    Set-Content -LiteralPath $html -Value $script:GpuStressHtml -Encoding UTF8
    $profileDir = Join-Path $env:TEMP 'ef-gpu-profile'

    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'GPU stress test - monitor'
    $f.Size = New-Object System.Drawing.Size(430, 400)
    $f.StartPosition = 'Manual'
    $wa2 = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $f.Location = New-Object System.Drawing.Point(($wa2.Right - 450), ($wa2.Bottom - 420))
    $f.TopMost = $true
    $f.BackColor = [System.Drawing.Color]::White
    $f.Font = New-Object System.Drawing.Font('Segoe UI', 10)
    $lblDur = New-Object System.Windows.Forms.Label; $lblDur.Text = 'Minutes:'; $lblDur.AutoSize = $true; $lblDur.Location = New-Object System.Drawing.Point(14, 18)
    $dur = New-Object System.Windows.Forms.ComboBox; $dur.DropDownStyle = 'DropDownList'; [void]$dur.Items.AddRange(@('3', '5', '10', '15', '30')); $dur.SelectedIndex = 2
    $dur.Location = New-Object System.Drawing.Point(84, 14); $dur.Width = 56
    $bStart = New-EFButton 'Start' $null; $bStart.SetPrimary($EFRed); $bStart.SetBounds(156, 10, 110, 34)
    $bStop = New-EFButton 'Stop' $null; $bStop.SetBounds(276, 10, 110, 34); $bStop.Enabled = $false
    $big = New-Object System.Windows.Forms.Label
    $big.Font = New-Object System.Drawing.Font('Segoe UI', 13)
    $big.Size = New-Object System.Drawing.Size(390, 120); $big.Location = New-Object System.Drawing.Point(14, 56)
    $big.Text = "GPU load: -`r`nGPU temp: -`r`nDriver crashes: 0`r`nTime left: -"
    $log = New-Object System.Windows.Forms.ListBox; $log.Size = New-Object System.Drawing.Size(388, 160); $log.Location = New-Object System.Drawing.Point(14, 184)
    $f.Controls.AddRange(@($lblDur, $dur, $bStart, $bStop, $big, $log))

    $state = @{ Start = $null; End = $null; MaxLoad = $null; MaxTemp = $null; Tdr = 0; Samples = 0; Running = $false; Missing = 0 }
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 3000
    $stopAll = {
        $timer.Stop()
        Stop-GpuTestBrowser
        $state.Running = $false
        $bStart.Enabled = $true; $bStop.Enabled = $false
    }
    $timer.Add_Tick({
        $load = Get-GpuLoad
        $temp = Get-GpuTemp
        $state.Samples++
        if ($null -ne $load -and $state.Samples -gt 1 -and ($null -eq $state.MaxLoad -or $load -gt $state.MaxLoad)) { $state.MaxLoad = $load }
        if ($null -ne $temp -and ($null -eq $state.MaxTemp -or $temp -gt $state.MaxTemp)) { $state.MaxTemp = $temp }
        $state.Tdr = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 4101; StartTime = $state.Start } -ErrorAction SilentlyContinue).Count
        $left = $state.End - (Get-Date); if ($left.TotalSeconds -lt 0) { $left = New-TimeSpan }
        $lTxt = 'not reported'; if ($null -ne $load) { $lTxt = "$load%" }
        $tTxt = 'not reported (NVIDIA only)'; if ($null -ne $temp) { $tTxt = "$temp C" }
        $big.Text = "GPU load: $lTxt`r`nGPU temp: $tTxt`r`nDriver crashes: $($state.Tdr)`r`nTime left: " + ('{0:mm\:ss}' -f $left)
        [void]$log.Items.Add(("{0:HH:mm:ss}  load {1}  temp {2}  crashes {3}" -f (Get-Date), $lTxt, $tTxt, $state.Tdr))
        $log.TopIndex = $log.Items.Count - 1
        if ($state.Tdr -gt 0) { $big.ForeColor = $EFRed }
        if ($state.Samples -gt 3) {
            if ((Get-GpuTestProcs).Count -gt 0) { $state.Missing = 0 } else { $state.Missing++ }
            if ($state.Missing -ge 2) { [void]$log.Items.Add('Test window was closed.'); & $stopAll; return }
        }
        if ((Get-Date) -ge $state.End) { & $stopAll; [void]$log.Items.Add('Finished.') }
    })
    $bStart.Add_Click({
        $mins = [int]$dur.SelectedItem
        $argsList = "--kiosk `"file:///$($html -replace '\\', '/')`" --edge-kiosk-type=fullscreen --start-fullscreen --no-first-run --disable-gpu-vsync --disable-frame-rate-limit --user-data-dir=`"$profileDir`""
        Stop-GpuTestBrowser
        Start-Process -FilePath $browser -ArgumentList $argsList
        $state.Start = Get-Date
        $state.End = (Get-Date).AddMinutes($mins)
        $state.Running = $true; $state.Samples = 0; $state.Missing = 0; $state.MaxLoad = $null; $state.MaxTemp = $null; $state.Tdr = 0
        $big.ForeColor = [System.Drawing.Color]::Black
        $bStart.Enabled = $false; $bStop.Enabled = $true
        [void]$log.Items.Add("Started for $mins minutes.")
        $timer.Start()
        $f.Activate()
    })
    $bStop.Add_Click({ & $stopAll; [void]$log.Items.Add('Stopped.') })
    $f.Add_FormClosing({ if ($state.Running) { & $stopAll } })
    [void]$f.ShowDialog()
    $timer.Dispose()
    Stop-GpuTestBrowser
    if ($state.Samples -lt 3) { return }
    $ran = [math]::Round(((Get-Date) - $state.Start).TotalMinutes, 1)
    $detail = "$ran min"
    if ($null -ne $state.MaxLoad) { $detail += ", max GPU load $($state.MaxLoad)%" }
    if ($null -ne $state.MaxTemp) { $detail += ", max GPU temp $($state.MaxTemp) C" }
    $detail += ", driver crashes $($state.Tdr)"
    if ($state.Tdr -gt 0) { $detail += ' (GPU RESET DURING TEST)'; $script:Facts['GpuCrash'] = [int]$script:Facts['GpuCrash'] + 3 }
    Add-HwResult 'GPU stress test' $detail
}

# ================================================================== SETTINGS DEFAULTS (v6)
function Add-SettingDefault([string]$Name, $Value) {
    if (-not $script:Settings.PSObject.Properties[$Name]) {
        $script:Settings | Add-Member -NotePropertyName $Name -NotePropertyValue $Value
        return $true
    }
    return $false
}
$changedSettings = $false
foreach ($d in @(@('ShopName', 'Electronic Fix'), @('ShopPhone', '(813) 770-2521'), @('ShopWebsite', 'https://TampaElectronicFix.com'),
                 @('ShopHours', ''), @('UpdateUrl', ''), @('FullServiceAddSupportInfo', $true), @('WarrantyDays', 90))) {
    if (Add-SettingDefault $d[0] $d[1]) { $changedSettings = $true }
}
if ($changedSettings -and (Test-Path -LiteralPath $script:SettingsPath)) { Save-Settings }

# ================================================================== PC HEALTH SCORE
function Get-HealthScore {
    $skip = @('Before & After', 'Summary', 'Refurb Ready Check', 'Recommended Repairs / Upgrades', 'Hardware Tests', 'Work Performed')
    $score = 100.0
    foreach ($r in $script:Report) {
        if ($skip -contains $r.Section -or $r.Section -like 'Checkup -*') { continue }
        if ($r.Status -eq 'FAIL') { $score -= 9 }
        elseif ($r.Status -eq 'WARN') { $score -= 3 }
    }
    foreach ($h in $script:HwResults) { if ($h.Status -eq 'FAIL') { $score -= 8 } }
    return [int][math]::Max([double]5, [math]::Min([double]100, [math]::Round($score)))
}

function Get-HealthWord([int]$Score) {
    if ($Score -ge 85) { return 'Excellent' }
    if ($Score -ge 70) { return 'Good' }
    if ($Score -ge 50) { return 'Fair' }
    return 'Poor'
}

# ================================================================== ELECTRONIC FIX IN WINDOWS
$script:OemKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
$script:EfKey = 'HKLM:\SOFTWARE\ElectronicFix'
$script:EfData = Join-Path $env:ProgramData 'ElectronicFix'
$script:ShortcutPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Electronic Fix Support.url'
$script:ShortcutPathsOld = @((Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) 'Electronic Fix Support.url'))

function Get-ShopInfo {
    $s = $script:Settings
    $name = [string]$s.ShopName; if (-not $name) { $name = 'Electronic Fix' }
    $phone = [string]$s.ShopPhone
    $web = [string]$s.ShopWebsite
    if ($web -and $web -notmatch '^https?://') { $web = 'https://' + $web }
    return [pscustomobject]@{ Name = $name; Phone = $phone; Web = $web; Hours = [string]$s.ShopHours }
}

function Confirm-RegKey([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }
}

function Test-SupportInfo {
    $cur = Get-ItemProperty -LiteralPath $script:OemKey -ErrorAction SilentlyContinue
    return ($cur -and $cur.Manufacturer -eq (Get-ShopInfo).Name)
}

function Save-BrandFiles {
    if (-not $script:LogoPath) { return }
    if (-not (Test-Path -LiteralPath $script:EfData)) { New-Item -ItemType Directory -Path $script:EfData -Force | Out-Null }
    $src = [System.Drawing.Image]::FromFile($script:LogoPath)
    try {
        $bmp = New-Object System.Drawing.Bitmap(120, 120)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.Clear([System.Drawing.Color]::White)
        $g.InterpolationMode = 'HighQualityBicubic'
        $w = 116; $h = [int]($src.Height * $w / $src.Width)
        $g.DrawImage($src, 2, [int]((120 - $h) / 2), $w, $h)
        $g.Dispose()
        $bmp.Save((Join-Path $script:EfData 'oemlogo.bmp'), [System.Drawing.Imaging.ImageFormat]::Bmp)

        $ico = New-Object System.Drawing.Bitmap(64, 64)
        $g = [System.Drawing.Graphics]::FromImage($ico)
        $g.SmoothingMode = 'AntiAlias'
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.FillEllipse((New-Object System.Drawing.SolidBrush($EFRed)), 2, 2, 60, 60)
        $f = New-Object System.Drawing.Font('Segoe UI', 22, [System.Drawing.FontStyle]::Bold)
        $sf = New-Object System.Drawing.StringFormat
        $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
        $g.DrawString('EF', $f, [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF(0, 2, 64, 62)), $sf)
        $g.Dispose()
        $icon = [System.Drawing.Icon]::FromHandle($ico.GetHicon())
        $fs = [System.IO.File]::Create((Join-Path $script:EfData 'ef.ico'))
        $icon.Save($fs); $fs.Close()
        $bmp.Dispose(); $ico.Dispose()
    } finally { $src.Dispose() }
}

function Set-SupportInfo([bool]$On) {
    $names = 'Manufacturer', 'SupportPhone', 'SupportURL', 'SupportHours', 'Logo'
    $bk = "$($script:EfKey)\OEMBackup"
    if ($On) {
        Confirm-RegKey $script:OemKey
        if (-not (Test-Path -LiteralPath $bk)) {
            Confirm-RegKey $bk
            $cur = Get-ItemProperty -LiteralPath $script:OemKey -ErrorAction SilentlyContinue
            foreach ($n in $names) { if ($cur -and $cur.$n) { New-ItemProperty -LiteralPath $bk -Name $n -Value ([string]$cur.$n) -PropertyType String -Force | Out-Null } }
        }
        $i = Get-ShopInfo
        try { Save-BrandFiles } catch {}
        New-ItemProperty -LiteralPath $script:OemKey -Name 'Manufacturer' -Value $i.Name -PropertyType String -Force | Out-Null
        if ($i.Phone) { New-ItemProperty -LiteralPath $script:OemKey -Name 'SupportPhone' -Value $i.Phone -PropertyType String -Force | Out-Null }
        if ($i.Web) { New-ItemProperty -LiteralPath $script:OemKey -Name 'SupportURL' -Value $i.Web -PropertyType String -Force | Out-Null }
        if ($i.Hours) { New-ItemProperty -LiteralPath $script:OemKey -Name 'SupportHours' -Value $i.Hours -PropertyType String -Force | Out-Null }
        $logo = Join-Path $script:EfData 'oemlogo.bmp'
        if (Test-Path -LiteralPath $logo) { New-ItemProperty -LiteralPath $script:OemKey -Name 'Logo' -Value $logo -PropertyType String -Force | Out-Null }
    } else {
        foreach ($n in $names) { Remove-ItemProperty -LiteralPath $script:OemKey -Name $n -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $bk) {
            $old = Get-ItemProperty -LiteralPath $bk -ErrorAction SilentlyContinue
            foreach ($n in $names) { if ($old -and $old.$n) { New-ItemProperty -LiteralPath $script:OemKey -Name $n -Value ([string]$old.$n) -PropertyType String -Force | Out-Null } }
            Remove-Item -LiteralPath $bk -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Test-SupportShortcut {
    foreach ($p in @($script:ShortcutPath) + $script:ShortcutPathsOld) { if (Test-Path -LiteralPath $p) { return $true } }
    return $false
}

function Set-SupportShortcut([bool]$On) {
    if ($On) {
        try { Save-BrandFiles } catch {}
        $i = Get-ShopInfo
        $lines = @('[InternetShortcut]', "URL=$($i.Web)")
        $ico = Join-Path $script:EfData 'ef.ico'
        if (Test-Path -LiteralPath $ico) { $lines += "IconFile=$ico"; $lines += 'IconIndex=0' }
        Set-Content -LiteralPath $script:ShortcutPath -Value $lines -Encoding ASCII -ErrorAction Stop
    } else {
        foreach ($p in @($script:ShortcutPath) + $script:ShortcutPathsOld) { Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue }
    }
    try { [EFShell]::Refresh() } catch {}
}

function Get-SupportInfoCheck {
    $cur = Get-ItemProperty -LiteralPath $script:OemKey -ErrorAction SilentlyContinue
    $lines = @()
    foreach ($n in 'Manufacturer', 'SupportPhone', 'SupportURL', 'SupportHours') {
        $v = ''; if ($cur) { $v = [string]$cur.$n }
        if ($v) { $lines += "   $n = $v" }
    }
    return $lines
}

function Show-SupportInfoTool {
    if (-not $script:IsAdmin) {
        [void]$script:Ask.Show("This needs Administrator rights.`r`n`r`nClose the tool and start it with Run-Checkup.bat (click Yes on the Windows prompt).", 'Electronic Fix in Windows', 'OK', 'Warning')
        return
    }
    $i = Get-ShopInfo
    $hasInfo = Test-SupportInfo
    $hasLink = Test-SupportShortcut
    $detail = (@($i.Name, $i.Phone, $i.Web) | Where-Object { $_ }) -join ' - '
    $s0 = 'not added yet'; if ($hasInfo) { $s0 = 'already added - Apply writes it again' }
    $s1 = 'not added yet'; if ($hasLink) { $s1 = 'already added - Apply creates it again' }
    $items = @(
        [pscustomobject]@{ Text = 'Support info in Settings > System > About'; Detail = "$detail  ($s0)"; Checked = $true }
        [pscustomobject]@{ Text = 'Desktop shortcut "Electronic Fix Support"'; Detail = "Opens $($i.Web)  ($s1)"; Checked = $true }
    )
    $sel = Show-Checklist -Title 'Electronic Fix in Windows' -Columns 'Add to this PC', 'Shows' -ApplyText 'Apply' -Items $items `
        -Intro "Ticked = add it (or write it again). Unticked = remove it (the computer maker's original support info is put back).`r`nChange the name, phone, website or hours in Settings (ShopName, ShopPhone, ShopWebsite, ShopHours)."
    if ($null -eq $sel) { return }
    $done = @(); $errs = @()
    try {
        if ($sel[0]) { Set-SupportInfo $true; $done += 'support info added to Settings > About' }
        elseif ($hasInfo) { Set-SupportInfo $false; $done += 'support info removed' }
    } catch { $errs += "Support info: $($_.Exception.Message)" }
    try {
        if ($sel[1]) { Set-SupportShortcut $true; $done += 'desktop shortcut added' }
        elseif ($hasLink) { Set-SupportShortcut $false; $done += 'desktop shortcut removed' }
    } catch { $errs += "Shortcut: $($_.Exception.Message)" }

    $msg = ''
    if ($sel[0]) {
        $check = @(Get-SupportInfoCheck)
        if ((Test-SupportInfo) -and $check.Count -gt 0) { $msg += "Support info is saved in Windows:`r`n" + ($check -join "`r`n") + "`r`n`r`n" }
        else { $msg += "Support info could NOT be saved.`r`n`r`n" }
    }
    if ($sel[1]) {
        if (Test-Path -LiteralPath $script:ShortcutPath) { $msg += "Desktop shortcut created:`r`n   $($script:ShortcutPath)`r`n`r`n" }
        else { $msg += "Desktop shortcut could NOT be created.`r`n`r`n" }
    }
    foreach ($e in $errs) { $msg += "Error - $e`r`n" }
    if ($done.Count -gt 0 -and $errs.Count -eq 0) { Add-FixEntry FIX ("Electronic Fix in Windows - " + ($done -join ', ')) }
    foreach ($e in $errs) { Add-FixEntry WARN "Electronic Fix in Windows - $e" }
    if ($sel[0]) {
        $msg += "If Settings is already open, close it first - it only reads this when it opens.`r`n`r`nOpen Settings > System > About now?"
        $r = $script:Ask.Show($msg, 'Electronic Fix in Windows', 'YesNo')
        if ("$r" -eq 'Yes') {
            Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 800
            Start-Process 'ms-settings:about'
        }
    } elseif ($msg) {
        [void]$script:Ask.Show($msg, 'Electronic Fix in Windows')
    }
}

function Save-ServiceRecord {
    try {
        Confirm-RegKey $script:EfKey
        $visits = 0
        $cur = Get-ItemProperty -LiteralPath $script:EfKey -ErrorAction SilentlyContinue
        if ($cur -and $cur.Visits) { $visits = [int]$cur.Visits }
        $tk = $ticketBox.Text.Trim()
        New-ItemProperty -LiteralPath $script:EfKey -Name 'LastService' -Value (Get-Date -Format 'MMM d, yyyy') -PropertyType String -Force | Out-Null
        New-ItemProperty -LiteralPath $script:EfKey -Name 'LastTicket' -Value $tk -PropertyType String -Force | Out-Null
        if ($null -ne $script:HealthScore) { New-ItemProperty -LiteralPath $script:EfKey -Name 'LastHealthScore' -Value ([string]$script:HealthScore) -PropertyType String -Force | Out-Null }
        if ($script:LastRecordTicket -ne "$tk|$(Get-Date -Format 'yyyyMMdd')") {
            New-ItemProperty -LiteralPath $script:EfKey -Name 'Visits' -Value ([string]($visits + 1)) -PropertyType String -Force | Out-Null
            $script:LastRecordTicket = "$tk|$(Get-Date -Format 'yyyyMMdd')"
        }
    } catch {}
}

function Get-ServiceRecord {
    $cur = Get-ItemProperty -LiteralPath $script:EfKey -ErrorAction SilentlyContinue
    if (-not $cur -or -not $cur.LastService) { return $null }
    $t = "Last visit $($cur.LastService)"
    if ($cur.LastTicket) { $t += ", ticket $($cur.LastTicket)" }
    if ($cur.LastHealthScore) { $t += ", health score $($cur.LastHealthScore)/100" }
    if ($cur.Visits -and [int]$cur.Visits -gt 1) { $t += " ($($cur.Visits) visits)" }
    return $t
}

# ================================================================== AUTO-UPDATE
function Get-UpdateText([string]$Src, [string]$Name) {
    if ($Src -match '^https?://') {
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent', 'EF-PC-Checkup')
        $wc.Headers.Add('Cache-Control', 'no-cache')
        $sep = '?'; if ($Src -match '\?') { $sep = '&' }
        return $wc.DownloadString($Src.TrimEnd('/') + '/' + $Name + $sep + 't=' + [DateTime]::Now.Ticks)
    }
    return (Get-Content -LiteralPath (Join-Path $Src $Name) -Raw -ErrorAction Stop)
}

function Get-UpdateBytes([string]$Src, [string]$Name) {
    if ($Src -match '^https?://') {
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent', 'EF-PC-Checkup')
        return $wc.DownloadData($Src.TrimEnd('/') + '/' + $Name + '?t=' + [DateTime]::Now.Ticks)
    }
    return [System.IO.File]::ReadAllBytes((Join-Path $Src $Name))
}

function Invoke-ToolUpdateCheck([bool]$Manual) {
    $src = ([string]$script:Settings.UpdateUrl).Trim()
    if (-not $src) {
        if ($Manual) { [void]$script:Ask.Show("No update location is set yet.`r`n`r`nAdd it as UpdateUrl in Settings (a web address or a shared folder).", 'Tool updates') }
        return
    }
    if ($src -match '^https?://' -and -not $script:Online) {
        if ($Manual) { [void](Assert-Online 'check for tool updates') }
        return
    }
    try { $remote = (Get-UpdateText $src 'version.txt').Trim() }
    catch {
        if ($Manual) { [void]$script:Ask.Show("Could not reach the update location:`r`n$src`r`n`r`n$($_.Exception.Message)", 'Tool updates') }
        return
    }
    $rv = $null
    try { $rv = [version]$remote } catch {}
    if (-not $rv) { if ($Manual) { [void]$script:Ask.Show("version.txt at the update location doesn't contain a version number.", 'Tool updates') }; return }
    if ($rv -le [version]$script:Version) {
        if ($Manual) { [void]$script:Ask.Show("You have the latest version (v$($script:Version)).", 'Tool updates') }
        return
    }
    $r = $script:Ask.Show("A new version of PC Checkup is available: v$remote (this copy is v$($script:Version)).`r`n`r`nUpdate now? The tool will restart. Your settings are kept.", 'Tool update available', 'YesNo', 'Information')
    if ("$r" -ne 'Yes') { return }
    try {
        Set-Status "Downloading v$remote..."
        $bytes = Get-UpdateBytes $src 'EF-PC-Checkup.ps1'
        $text = [System.Text.Encoding]::UTF8.GetString($bytes)
        if ($text -notmatch 'Electronic Fix - PC Checkup') { throw 'The downloaded file is not the PC Checkup tool.' }
        $errs = $null
        [void][System.Management.Automation.PSParser]::Tokenize($text, [ref]$errs)
        if ($errs -and $errs.Count -gt 0) { throw "The downloaded file is damaged ($($errs.Count) errors) - update cancelled." }

        $extra = @()
        try { $extra = @((Get-UpdateText $src 'files.txt') -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notmatch '[\\/:]' -and $_ -ne 'settings.json' }) } catch {}

        $target = $script:ScriptPath
        Copy-Item -LiteralPath $target -Destination ($target + '.bak') -Force
        [System.IO.File]::WriteAllBytes($target, $bytes)
        foreach ($name in $extra) {
            try { [System.IO.File]::WriteAllBytes((Join-Path $script:ToolRoot $name), (Get-UpdateBytes $src $name)) } catch {}
        }
        Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$target`""
        $form.Close()
    } catch {
        [void]$script:Ask.Show("Update failed: $($_.Exception.Message)`r`n`r`nThe current version is unchanged.", 'Tool update')
        Set-Status 'Ready.'
    }
}

# ================================================================== BACKGROUND JOBS (keep the window responsive)
function Invoke-PsJob([string]$Code, [string]$Label) {
    $tmp = [System.IO.Path]::GetTempFileName()
    $wrapped = "& { $Code } *>&1 | Out-File -LiteralPath '$tmp' -Encoding utf8 -Width 400"
    $p = Start-HiddenPowerShell $wrapped
    Wait-Process2 $p $Label
    $o = ''
    try { $o = Get-Content -LiteralPath $tmp -Raw -ErrorAction Stop } catch {}
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    return [string]$o
}

function Confirm-Fix([string]$Text) {
    $r = $script:Ask.Show($Text, 'Electronic Fix - Fix', 'YesNo', 'Question')
    return ("$r" -eq 'Yes')
}

# ================================================================== SMALL FIXES
function Repair-Proxy {
    $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
    Set-ItemProperty -LiteralPath $k -Name ProxyEnable -Value 0 -ErrorAction SilentlyContinue
    Remove-ItemProperty -LiteralPath $k -Name ProxyServer -ErrorAction SilentlyContinue
    Remove-ItemProperty -LiteralPath $k -Name AutoConfigURL -ErrorAction SilentlyContinue
    netsh winhttp reset proxy | Out-Null
    return 'Proxy server removed'
}

function Repair-Hosts {
    $h = "$env:SystemRoot\System32\drivers\etc\hosts"
    if (Test-Path -LiteralPath $h) { Copy-Item -LiteralPath $h -Destination "$h.ef-backup" -Force }
    $default = @('# Copyright (c) 1993-2009 Microsoft Corp.', '#', '# This is a sample HOSTS file used by Microsoft TCP/IP for Windows.', '#',
                 '# localhost name resolution is handled within DNS itself.', '#	127.0.0.1       localhost', '#	::1             localhost')
    Set-Content -LiteralPath $h -Value $default -Encoding ASCII
    ipconfig /flushdns | Out-Null
    return 'Hosts file reset to Windows default (old copy saved as hosts.ef-backup)'
}

function Repair-Protection {
    foreach ($v in @(@('HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender', 'DisableAntiSpyware'), @('HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender', 'DisableAntiVirus'),
                     @('HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection', 'DisableRealtimeMonitoring'))) {
        Remove-ItemProperty -LiteralPath $v[0] -Name $v[1] -ErrorAction SilentlyContinue
    }
    try { Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction Stop } catch {}
    try { Set-NetFirewallProfile -Profile Domain, Public, Private -Enabled True -ErrorAction Stop } catch {}
    try { Update-MpSignature -ErrorAction SilentlyContinue } catch {}
    return 'Microsoft Defender and the firewall turned back on'
}

function Repair-Defs {
    $r = Invoke-PsJob 'Update-MpSignature' 'Updating virus definitions...'
    return 'Virus definitions updated'
}

function Repair-Clock {
    Set-Service w32time -StartupType Automatic -ErrorAction SilentlyContinue
    Start-Service w32time -ErrorAction SilentlyContinue
    w32tm /config /manualpeerlist:"time.windows.com,0x9 time.google.com,0x9" /syncfromflags:manual /update | Out-Null
    $o = (w32tm /resync /force) -join ' '
    New-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\tzautoupdate' -Name Start -Value 3 -PropertyType DWord -Force -ErrorAction SilentlyContinue | Out-Null
    if ($o -match 'success|completed') { return "Clock synced with internet time (now $(Get-Date -Format 'h:mm tt'))" }
    return 'Clock sync requested (check the time in the taskbar)'
}

function Repair-Dns {
    ipconfig /flushdns | Out-Null
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    return 'DNS cache cleared'
}

function Set-FastDns([bool]$Fast) {
    $done = @()
    foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
        if ($Fast) { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses @('1.1.1.1', '1.0.0.1') -ErrorAction SilentlyContinue }
        else { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue }
        $done += $a.Name
    }
    ipconfig /flushdns | Out-Null
    if ($done.Count -eq 0) { throw 'No connected network adapter found' }
    if ($Fast) { return "DNS set to Cloudflare 1.1.1.1 on $($done -join ', ')" }
    return "DNS set back to automatic on $($done -join ', ')"
}

function Repair-Printing {
    Stop-Service Spooler -Force -ErrorAction SilentlyContinue
    $dir = "$env:SystemRoot\System32\spool\PRINTERS"
    $n = @(Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue).Count
    Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    Start-Service Spooler -ErrorAction SilentlyContinue
    return "Printing fixed - print spooler restarted, $([int]($n / 2)) stuck job(s) cleared"
}

function Repair-Sound {
    foreach ($s in 'AudioEndpointBuilder', 'Audiosrv') { Restart-Service $s -Force -ErrorAction SilentlyContinue }
    return 'Sound services restarted'
}

function Repair-Bluetooth {
    foreach ($s in 'bthserv', 'BthAvctpSvc') { Restart-Service $s -Force -ErrorAction SilentlyContinue }
    return 'Bluetooth services restarted'
}

function Repair-Search {
    Stop-Service WSearch -Force -ErrorAction SilentlyContinue
    Set-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows Search' -Name SetupCompletedSuccessfully -Value 0 -ErrorAction SilentlyContinue
    Start-Service WSearch -ErrorAction SilentlyContinue
    return 'Windows Search index rebuilding (finishes in the background)'
}

function Repair-Store {
    $o = Invoke-PsJob "Get-AppxPackage -AllUsers Microsoft.WindowsStore | ForEach-Object { Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path `$_.InstallLocation 'AppXManifest.xml') -ErrorAction SilentlyContinue }" 'Repairing Microsoft Store...'
    Start-Process wsreset.exe -WindowStyle Hidden -ErrorAction SilentlyContinue
    return 'Microsoft Store reset and re-registered'
}

function Repair-StartMenu {
    $o = Invoke-PsJob "foreach (`$n in 'Microsoft.Windows.StartMenuExperienceHost','Microsoft.Windows.ShellExperienceHost') { Get-AppxPackage -AllUsers `$n | ForEach-Object { Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path `$_.InstallLocation 'AppXManifest.xml') -ErrorAction SilentlyContinue } }" 'Repairing the Start menu...'
    Stop-Process -Name StartMenuExperienceHost, ShellExperienceHost -Force -ErrorAction SilentlyContinue
    return 'Start menu and taskbar re-registered and restarted'
}

function Invoke-WinOldCleanup {
    $before = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'").FreeSpace
    $base = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches'
    foreach ($k in 'Previous Installations', 'Update Cleanup', 'Temporary Setup Files', 'Windows Upgrade Log Files', 'Delivery Optimization Files', 'Windows Error Reporting Files') {
        if (Test-Path -LiteralPath "$base\$k") { New-ItemProperty -LiteralPath "$base\$k" -Name StateFlags0099 -Value 2 -PropertyType DWord -Force | Out-Null }
    }
    $p = Start-Process cleanmgr.exe -ArgumentList '/sagerun:99' -PassThru
    Wait-Process2 $p 'Removing old Windows files (can take 5-15 minutes)...'
    $after = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'").FreeSpace
    return "Old Windows install and update leftovers removed - freed $(Format-Size ([math]::Max([double]0, [double]($after - $before))))"
}

function Restart-PcNow {
    $r = $script:Ask.Show("Restart this PC now?`r`n`r`nSave the reports first - the results in this window will be lost.", 'Restart', 'YesNo', 'Warning')
    if ("$r" -eq 'Yes') { Restart-Computer -Force }
}

# ================================================================== WINDOWS UPDATE: DRIVERS AND UPDATES
$script:WuScript = @'
$ErrorActionPreference = 'Stop'
$log = '__LOG__'; $out = '__OUT__'; $kind = '__KIND__'; $mode = '__MODE__'; $ids = @(__IDS__)
function L($m) { Add-Content -LiteralPath $log -Value $m }
try {
    $s = New-Object -ComObject Microsoft.Update.Session
    $s.ClientApplicationID = 'Electronic Fix PC Checkup'
    $q = $s.CreateUpdateSearcher()
    $q.ServerSelection = 2
    $q.Online = $true
    L 'Searching Windows Update...'
    $crit = "IsInstalled=0 and Type='Software' and IsHidden=0"
    if ($kind -eq 'Driver') { $crit = "IsInstalled=0 and Type='Driver' and IsHidden=0" }
    $r = $q.Search($crit)
    $list = @()
    foreach ($u in $r.Updates) { $list += [pscustomobject]@{ Id = $u.Identity.UpdateID; Title = $u.Title; MB = [math]::Round($u.MaxDownloadSize / 1MB) } }
    if ($mode -eq 'search') { ConvertTo-Json -InputObject @($list) -Depth 3 | Set-Content -LiteralPath $out -Encoding UTF8; L 'DONE'; exit 0 }
    $todo = @()
    foreach ($u in $r.Updates) { if ($ids -contains $u.Identity.UpdateID) { $todo += $u } }
    $results = @()
    $i = 0
    foreach ($u in $todo) {
        $i++
        if (-not $u.EulaAccepted) { $u.AcceptEula() }
        $one = New-Object -ComObject Microsoft.Update.UpdateColl
        [void]$one.Add($u)
        L ("Downloading {0} of {1}: {2}" -f $i, $todo.Count, $u.Title)
        $d = $s.CreateUpdateDownloader(); $d.Updates = $one; [void]$d.Download()
        L ("Installing {0} of {1}: {2}" -f $i, $todo.Count, $u.Title)
        $ins = $s.CreateUpdateInstaller(); $ins.Updates = $one
        $code = 4; $reboot = $false
        try { $res = $ins.Install(); $code = [int]$res.ResultCode; $reboot = [bool]$res.RebootRequired } catch { $code = 4 }
        $results += [pscustomobject]@{ Title = $u.Title; Code = $code; Reboot = $reboot }
    }
    ConvertTo-Json -InputObject @($results) -Depth 3 | Set-Content -LiteralPath $out -Encoding UTF8
    L 'DONE'
} catch { L ('ERROR: ' + $_.Exception.Message); exit 1 }
'@

function Invoke-WuJob([string]$Kind, [string]$Mode, [string[]]$Ids, [string]$Label) {
    $log = [System.IO.Path]::GetTempFileName()
    $out = [System.IO.Path]::GetTempFileName()
    $idText = (@($Ids) | Where-Object { $_ } | ForEach-Object { "'" + ($_ -replace "'", '') + "'" }) -join ','
    $code = $script:WuScript.Replace('__LOG__', $log).Replace('__OUT__', $out).Replace('__KIND__', $Kind).Replace('__MODE__', $Mode).Replace('__IDS__', $idText)
    $p = Start-HiddenPowerShell $code
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while (-not $p.HasExited) {
        Start-Sleep -Milliseconds 500
        $last = Get-Content -LiteralPath $log -Tail 1 -ErrorAction SilentlyContinue
        if (-not $last) { $last = $Label }
        Set-Status ("{0}  {1:mm\:ss}" -f $last, $sw.Elapsed)
    }
    $logText = (Get-Content -LiteralPath $log -ErrorAction SilentlyContinue) -join "`n"
    $data = @()
    try { $data = @((Get-Content -LiteralPath $out -Raw -ErrorAction Stop) | ConvertFrom-Json) } catch {}
    Remove-Item -LiteralPath $log, $out -Force -ErrorAction SilentlyContinue
    $err = ''
    if ($logText -match 'ERROR: (.+)') { $err = $matches[1] }
    return [pscustomobject]@{ Items = @($data | Where-Object { $_ }); Error = $err }
}

function Show-WuInstaller([string]$Kind) {
    $what = 'updates'; if ($Kind -eq 'Driver') { $what = 'drivers' }
    if (-not (Assert-Online "download $what")) { return }
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    if ($Kind -eq 'Driver') { [void](Invoke-Hidden 'pnputil.exe' '/scan-devices') }
    $found = Invoke-WuJob $Kind 'search' @() "Searching Windows Update for $what..."
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    if ($found.Error) { Add-FixEntry WARN "Windows Update search failed: $($found.Error)"; Set-Status 'Ready.'; return }
    $list = @($found.Items)
    if ($list.Count -eq 0) {
        $msg = "Windows Update has no $what waiting for this PC."
        if ($Kind -eq 'Driver') {
            $bad = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 -and $_.ConfigManagerErrorCode -ne 22 -and $_.ConfigManagerErrorCode -ne 45 })
            if ($bad.Count -gt 0) { $msg += "`r`n`r`n$($bad.Count) device(s) still need a driver - download it from the computer maker's support page (search the model and serial number). The hardware IDs are in the checkup results." }
        }
        [void]$script:Ask.Show($msg, "Windows Update - $what")
        Set-Status 'Ready.'
        return
    }
    $items = foreach ($u in $list) { [pscustomobject]@{ Text = $u.Title; Detail = "$($u.MB) MB"; Checked = $true } }
    $sel = Show-Checklist -Title "Install $what" -Columns ($what.Substring(0, 1).ToUpper() + $what.Substring(1)), 'Download' -ApplyText 'Install selected' -Items @($items) `
        -Intro "Found $($list.Count) $what on Windows Update. Untick any you don't want.`r`nThey download and install one at a time - the window stays usable. Some need a restart."
    if ($null -eq $sel) { return }
    $ids = @(); for ($i = 0; $i -lt $list.Count; $i++) { if ($sel[$i]) { $ids += $list[$i].Id } }
    if ($ids.Count -eq 0) { return }
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    $res = Invoke-WuJob $Kind 'install' $ids "Installing $what..."
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    if ($res.Error) { Add-FixEntry WARN "Windows Update install stopped: $($res.Error)" }
    $ok = @($res.Items | Where-Object { $_.Code -eq 2 -or $_.Code -eq 3 })
    $bad = @($res.Items | Where-Object { $_.Code -ne 2 -and $_.Code -ne 3 })
    $label = 'Windows updates installed'; if ($Kind -eq 'Driver') { $label = 'Drivers installed from Windows Update' }
    if ($ok.Count -gt 0) { Add-FixEntry FIX ("$label - $($ok.Count): " + (Join-Short @($ok | ForEach-Object { $_.Title }) 6)) }
    foreach ($b in $bad) { Add-FixEntry WARN "Could not install: $($b.Title)" }
    if (@($res.Items | Where-Object { $_.Reboot }).Count -gt 0) {
        Add-FixEntry WARN 'Restart needed to finish installing' 'restart'
    }
    Set-Status "Done: $($ok.Count) installed, $($bad.Count) failed."
}

# ================================================================== BLUE SCREEN EXPLAINER
$script:BugChecks = @{
    0x0A  = @('IRQL_NOT_LESS_OR_EQUAL', 'a driver or bad RAM', 'drivers')
    0x19  = @('BAD_POOL_HEADER', 'a faulty driver or RAM', 'drivers')
    0x1A  = @('MEMORY_MANAGEMENT', 'bad or loose RAM', 'memtest')
    0x1E  = @('KMODE_EXCEPTION_NOT_HANDLED', 'a faulty driver', 'drivers')
    0x24  = @('NTFS_FILE_SYSTEM', 'drive or file system errors', 'drive')
    0x3B  = @('SYSTEM_SERVICE_EXCEPTION', 'a faulty driver (often graphics or antivirus)', 'drivers')
    0x50  = @('PAGE_FAULT_IN_NONPAGED_AREA', 'bad RAM or a faulty driver', 'memtest')
    0x77  = @('KERNEL_STACK_INPAGE_ERROR', 'a failing drive or loose cable', 'drive')
    0x7A  = @('KERNEL_DATA_INPAGE_ERROR', 'a failing drive or loose cable', 'drive')
    0x7E  = @('SYSTEM_THREAD_EXCEPTION_NOT_HANDLED', 'a faulty driver', 'drivers')
    0x9C  = @('MACHINE_CHECK_EXCEPTION', 'a hardware fault (CPU, RAM or power)', 'memtest')
    0x9F  = @('DRIVER_POWER_STATE_FAILURE', 'a driver failing on sleep or wake', 'drivers')
    0xBE  = @('ATTEMPTED_WRITE_TO_READONLY_MEMORY', 'a faulty driver', 'drivers')
    0xC2  = @('BAD_POOL_CALLER', 'a faulty driver', 'drivers')
    0xC5  = @('DRIVER_CORRUPTED_EXPOOL', 'a faulty driver', 'drivers')
    0xD1  = @('DRIVER_IRQL_NOT_LESS_OR_EQUAL', 'a faulty driver (often network)', 'drivers')
    0xED  = @('UNMOUNTABLE_BOOT_VOLUME', 'drive or file system damage', 'drive')
    0xEF  = @('CRITICAL_PROCESS_DIED', 'damaged system files or a failing drive', 'sfc')
    0xF4  = @('CRITICAL_OBJECT_TERMINATION', 'a failing drive', 'drive')
    0x101 = @('CLOCK_WATCHDOG_TIMEOUT', 'the CPU (overheating or hardware fault)', 'stress')
    0x116 = @('VIDEO_TDR_FAILURE', 'the graphics card or its driver', 'drivers')
    0x117 = @('VIDEO_TDR_TIMEOUT_DETECTED', 'the graphics card or its driver', 'drivers')
    0x119 = @('VIDEO_SCHEDULER_INTERNAL_ERROR', 'the graphics driver', 'drivers')
    0x124 = @('WHEA_UNCORRECTABLE_ERROR', 'a hardware fault (CPU, RAM, overheating or power)', 'stress')
    0x12B = @('FAULTY_HARDWARE_CORRUPTED_PAGE', 'bad RAM', 'memtest')
    0x133 = @('DPC_WATCHDOG_VIOLATION', 'SSD firmware or a storage driver', 'drivers')
    0x139 = @('KERNEL_SECURITY_CHECK_FAILURE', 'a faulty driver or RAM', 'drivers')
    0x154 = @('UNEXPECTED_STORE_EXCEPTION', 'a failing drive', 'drive')
}

function Get-BsodSummary([int]$Days) {
    $since = (Get-Date).AddDays(-$Days)
    $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $since } -ErrorAction SilentlyContinue)
    $groups = @{}
    foreach ($e in $ev) {
        if ($e.Message -match '0x([0-9a-fA-F]{8})') {
            $code = [Convert]::ToInt32($matches[1], 16)
            if (-not $groups.ContainsKey($code)) { $groups[$code] = @{ N = 0; Last = $e.TimeCreated } }
            $groups[$code].N++
        }
    }
    $out = @()
    foreach ($code in $groups.Keys) {
        $info = $script:BugChecks[$code]
        $hex = '0x{0:X}' -f $code
        if ($info) { $out += [pscustomobject]@{ Code = $hex; Name = $info[0]; Cause = $info[1]; Action = $info[2]; Count = $groups[$code].N; Last = $groups[$code].Last } }
        else { $out += [pscustomobject]@{ Code = $hex; Name = 'Stop code ' + $hex; Cause = 'uncommon - search the stop code online'; Action = ''; Count = $groups[$code].N; Last = $groups[$code].Last } }
    }
    $dumps = @(Get-ChildItem "$env:SystemRoot\Minidump" -Filter *.dmp -ErrorAction SilentlyContinue)
    return [pscustomobject]@{ Items = @($out | Sort-Object Count -Descending); Dumps = $dumps.Count; Total = $ev.Count }
}

function Show-BsodExplainer {
    $s = Get-BsodSummary 90
    if ($s.Total -eq 0) { [void]$script:Ask.Show('No blue screen crashes recorded in the last 90 days.', 'Blue screen explainer'); return }
    $t = "Blue screens in the last 90 days: $($s.Total)`r`n`r`n"
    foreach ($i in $s.Items) { $t += "$($i.Name) ($($i.Code)) x$($i.Count), last $($i.Last.ToString('MMM d'))`r`n   Likely cause: $($i.Cause)`r`n`r`n" }
    if ($s.Dumps -gt 0) { $t += "$($s.Dumps) crash dump file(s) in C:\Windows\Minidump - open them with WhoCrashed or WinDbg to see the exact driver." }
    [void]$script:Ask.Show($t, 'Blue screen explainer')
}

# ================================================================== REPAIRS TOOLKIT
function Show-RepairsToolkit {
    $repairs = @(
        ,@('Fix the clock (sync internet time)', 'Wrong time causes "connection not private" errors', { Repair-Clock })
        ,@('Fix printing (clear stuck print jobs)', 'Restarts the print spooler', { Repair-Printing })
        ,@('Fix sound', 'Restarts the Windows audio services', { Repair-Sound })
        ,@('Fix Bluetooth', 'Restarts the Bluetooth services', { Repair-Bluetooth })
        ,@('Rebuild Windows Search', 'When search finds nothing - rebuilds in the background', { Repair-Search })
        ,@('Repair Microsoft Store', 'Re-registers and resets the Store', { Repair-Store })
        ,@('Repair Start menu and taskbar', 'When Start or the taskbar will not open', { Repair-StartMenu })
        ,@('Set fast, safe DNS (Cloudflare 1.1.1.1)', 'Faster lookups, blocks nothing', { Set-FastDns $true })
        ,@('Set DNS back to automatic', 'Undo the line above', { Set-FastDns $false })
        ,@('Turn Defender and firewall back on', 'After malware switched them off', { Repair-Protection })
        ,@('Remove proxy server', 'Adware and scams set these', { Repair-Proxy })
        ,@('Reset hosts file', 'Removes website hijacks (keeps a backup)', { Repair-Hosts })
    )
    $items = foreach ($r in $repairs) { [pscustomobject]@{ Text = $r[0]; Detail = $r[1]; Checked = $false } }
    $sel = Show-Checklist -Title 'Windows repairs' -Columns 'Repair', 'What it does' -ApplyText 'Run selected' -Items @($items) `
        -Intro "Tick the repairs to run. Each one is quick and safe, and is listed in the report."
    if ($null -eq $sel) { return }
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    for ($i = 0; $i -lt $repairs.Count; $i++) {
        if (-not $sel[$i]) { continue }
        Set-Status "Running: $($repairs[$i][0])..."
        try { Add-FixEntry FIX (& $repairs[$i][2]) } catch { Add-FixEntry WARN "$($repairs[$i][0]) failed: $($_.Exception.Message)" }
    }
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    Set-Status 'Repairs finished.'
}

# ================================================================== DRIVE REPAIR
function Show-DriveRepair {
    $letter = $env:SystemDrive.TrimEnd(':')
    $items = @(
        [pscustomobject]@{ Text = 'Check the drive for errors (now)'; Detail = 'Online scan, about 1-5 minutes'; Checked = $true }
        [pscustomobject]@{ Text = 'Fix drive errors at next restart'; Detail = 'Only if the scan finds problems'; Checked = $false }
        [pscustomobject]@{ Text = 'Optimize the drive'; Detail = 'TRIM for SSDs, defragment for hard drives'; Checked = $true }
        [pscustomobject]@{ Text = 'Remove old Windows install and update leftovers'; Detail = 'Often frees 10-30 GB - you cannot go back to the old Windows'; Checked = $false }
    )
    $sel = Show-Checklist -Title 'Drive repair' -Columns 'Drive tool', 'Notes' -ApplyText 'Run selected' -Items $items `
        -Intro "Works on drive $($env:SystemDrive). Long jobs run in the background so the window stays usable."
    if ($null -eq $sel) { return }
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    try {
        if ($sel[0]) {
            $o = Invoke-PsJob "Repair-Volume -DriveLetter $letter -Scan" 'Scanning drive for errors...'
            $res = ($o -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -Last 1)
            if ($o -match 'NoErrorsFound') { Add-FixEntry FIX 'Drive check - no errors found' }
            else {
                Add-FixEntry WARN "Drive check - problems found ($res)" 'drive'
                if (-not $sel[1]) { $sel[1] = Confirm-Fix 'The scan found problems. Schedule a repair at the next restart?' }
            }
        }
        if ($sel[1]) {
            $o = Invoke-PsJob "Repair-Volume -DriveLetter $letter -OfflineScanAndFix" 'Scheduling drive repair...'
            Add-FixEntry FIX 'Drive repair scheduled - it runs at the next restart (do not turn the PC off during it)'
        }
        if ($sel[2]) {
            $o = Invoke-PsJob "Optimize-Volume -DriveLetter $letter -Verbose" 'Optimizing drive (hard drives can take a while)...'
            Add-FixEntry FIX 'Drive optimized'
        }
        if ($sel[3]) { Add-FixEntry FIX (Invoke-WinOldCleanup) }
    } catch { Add-FixEntry WARN "Drive repair error: $($_.Exception.Message)" }
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    Set-Status 'Drive tools finished.'
}

# ================================================================== CLICK A PROBLEM TO FIX IT
$script:SafeActions = @('proxy', 'hosts', 'protect', 'defs', 'time', 'powerplan', 'dns')
$script:ActionNames = @{
    proxy = 'Remove the proxy server setting'; hosts = 'Reset the hosts file to the Windows default'; protect = 'Turn Microsoft Defender and the firewall back on'
    defs = 'Update the virus definitions'; time = 'Sync the clock with internet time'; powerplan = 'Set the power plan to Balanced'; dns = 'Clear the DNS cache'
}

function Invoke-RowAction([string]$Key, [switch]$NoConfirm) {
    try {
        switch ($Key) {
            'startup'    { Show-StartupManager; return }
            'cleaner'    { Show-Cleaner; return }
            'bloat'      { Show-Uninstaller; return }
            'browsers'   { Invoke-BrowserReset; return }
            'drivers'    { Show-WuInstaller 'Driver'; return }
            'updates'    { Show-WuInstaller 'Software'; return }
            'drive'      { Show-DriveRepair; return }
            'memtest'    { & $FixMemTest; return }
            'sfc'        { & $FixSfc; return }
            'stress'     { Show-StressTest; return }
            'restart'    { Restart-PcNow; return }
            'activation' { Start-Process 'ms-settings:activation'; return }
            'bsod'       { Show-BsodExplainer; return }
            'fixall'     { Invoke-FixAllSafe; return }
            'nettrouble' { Invoke-NetTroubleshooter; return }
            'renew'      { Invoke-RenewIp; return }
            'dnsfast'    { if (Confirm-Fix 'Switch this PC to Cloudflare DNS (1.1.1.1)?') { Add-FixEntry FIX (Set-FastDns $true) }; return }
            'netreset'   { & $FixNetwork; return }
            'persist'    { Show-PersistenceCleanup; return }
            'extensions' { Show-ExtensionRemover; return }
            'safety'     { Invoke-SafetyScanner; return }
            'winold'     { if ($NoConfirm -or (Confirm-Fix "Remove the old Windows install and update leftovers?`r`n`r`nOften frees 10-30 GB. You can't go back to the previous Windows version afterwards.")) { Add-FixEntry FIX (Invoke-WinOldCleanup) }; return }
            'powerplan'  { & $FixPower; return }
            'recheck'    { Set-Mode $rbOut; Select-Page 'Check'; Invoke-Checkup; return }
            'savereports' { Invoke-SaveReports; return }
            'cleanexit'  { Invoke-CleanExit; return }
        }
        $name = $script:ActionNames[$Key]
        if (-not $name) { return }
        if (-not $NoConfirm -and -not (Confirm-Fix "$name?")) { return }
        Set-Status "$name..."
        $msg = switch ($Key) {
            'proxy'   { Repair-Proxy }
            'hosts'   { Repair-Hosts }
            'protect' { Repair-Protection }
            'defs'    { Repair-Defs }
            'time'    { Repair-Clock }
            'dns'     { Repair-Dns }
        }
        Add-FixEntry FIX $msg
        Set-Status 'Fixed.'
    } catch {
        Add-FixEntry WARN "Fix failed: $($_.Exception.Message)"
    }
}

function Get-SafeActionsFound {
    $found = @()
    foreach ($r in $script:Report) {
        if (($r.Status -eq 'FAIL' -or $r.Status -eq 'WARN') -and $r.Action -and ($script:SafeActions -contains $r.Action) -and ($found -notcontains $r.Action)) { $found += $r.Action }
    }
    return $found
}

function Invoke-FixAllSafe {
    $found = @(Get-SafeActionsFound)
    if ($found.Count -eq 0) { [void]$script:Ask.Show('No safe fixes waiting. Run a checkup first, or everything safe is already fixed.', 'Fix all safe issues'); return }
    $list = ($found | ForEach-Object { ' - ' + $script:ActionNames[$_] }) -join "`r`n"
    if (-not (Confirm-Fix "Run these safe fixes?`r`n`r`n$list")) { return }
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    foreach ($a in $found) { Invoke-RowAction $a -NoConfirm }
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    Set-Status "Ran $($found.Count) safe fix(es). Run the checkup again to confirm."
}

# ================================================================== LIVE MONITOR
function Update-LiveMonitor {
    try {
        $cpu = (Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -ErrorAction Stop).PercentProcessorTime
        $os = Get-CimInstance Win32_OperatingSystem
        $ram = [math]::Round((1 - ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize)) * 100)
        $dk = (Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'" -ErrorAction SilentlyContinue).PercentDiskTime
        if ($null -eq $dk) { $dk = 0 }
        $dk = [int][math]::Min([double]100, [double]$dk)
        $t = "CPU $cpu%    RAM $ram%    Disk $dk%"
        $temp = Get-CpuTemp
        if ($null -ne $temp) { $t += "    $temp C" }
        $monLabel.Text = $t
    } catch {}
}

# ================================================================== NETWORK TROUBLESHOOTER
function Test-PingHost([string]$Target, [int]$Tries = 3) {
    $p = New-Object System.Net.NetworkInformation.Ping
    for ($i = 0; $i -lt $Tries; $i++) {
        try { $r = $p.Send($Target, 1000); if ($r.Status -eq 'Success') { return [int]$r.RoundtripTime } } catch {}
        [System.Windows.Forms.Application]::DoEvents()
    }
    return $null
}

function Invoke-NetTroubleshooter {
    Write-Result HEAD 'Network Troubleshooter'
    Set-Status 'Network troubleshooter running...'
    $verdict = { param($st, $text, $act) Write-Result $st "Result: $text" $act; Set-Status 'Network troubleshooter finished.' }

    $ad = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })
    if ($ad.Count -eq 0) {
        Write-Result FAIL 'Step 1 - Network adapter: nothing connected' 'netreset'
        & $verdict FAIL 'No connection - turn Wi-Fi on (check airplane mode and any Wi-Fi switch or key) or plug in a cable' ''
        return
    }
    $a = $ad[0]
    Write-Result PASS "Step 1 - Network adapter: $($a.Name) connected ($($a.LinkSpeed))"

    $ip = Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $a.ifIndex -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $ip -or $ip.IPAddress -like '169.254.*') {
        Write-Result FAIL 'Step 2 - IP address: the router did not give this PC an address' 'renew'
        & $verdict FAIL 'The router is not handing out an address - renew the IP; if that fails, restart the router' 'renew'
        return
    }
    Write-Result PASS "Step 2 - IP address: $($ip.IPAddress)"

    $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
    $gwMs = $null
    if ($gw) { $gwMs = Test-PingHost $gw }
    $netMs = Test-PingHost '1.1.1.1'
    if ($null -eq $netMs) { $netMs = Test-PingHost '8.8.8.8' }

    if (-not $gw) {
        Write-Result FAIL 'Step 3 - Router: no router address' 'renew'
        & $verdict FAIL 'This PC has no route to the router - renew the IP or reset the network' 'netreset'
        return
    }
    if ($null -eq $gwMs -and $null -eq $netMs) {
        Write-Result FAIL "Step 3 - Router ($gw): not answering" 'netreset'
        & $verdict FAIL "Can't reach the router - weak Wi-Fi, a bad cable, or the router needs a restart" 'netreset'
        return
    }
    if ($null -eq $gwMs) { Write-Result INFO "Step 3 - Router ($gw): does not answer pings, but traffic gets through" }
    else { Write-Result PASS "Step 3 - Router ($gw): answering in $gwMs ms" }

    if ($null -eq $netMs) {
        Write-Result FAIL 'Step 4 - Internet: no reply from the internet'
        & $verdict FAIL 'The router works but there is no internet - restart the modem/router, or call the internet provider' ''
        return
    }
    Write-Result PASS "Step 4 - Internet: reachable in $netMs ms"

    try { [void][System.Net.Dns]::GetHostAddresses('www.microsoft.com'); Write-Result PASS 'Step 5 - DNS: website names are resolving' }
    catch {
        Write-Result FAIL 'Step 5 - DNS: website names are not resolving' 'dnsfast'
        & $verdict FAIL 'Internet works but DNS is broken - switch to Cloudflare DNS' 'dnsfast'
        return
    }

    $web = $false
    try {
        $wc = New-Object System.Net.WebClient
        $t = $wc.DownloadString('http://www.msftconnecttest.com/connecttest.txt')
        $req = [System.Net.WebRequest]::Create('https://www.microsoft.com'); $req.Method = 'HEAD'; $req.Timeout = 8000
        $resp = $req.GetResponse(); $resp.Close()
        $web = ($t -match 'Microsoft Connect Test')
    } catch {}
    if (-not $web) {
        $px = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
        if ($px -and $px.ProxyEnable -eq 1) {
            Write-Result FAIL 'Step 6 - Websites: blocked by a proxy setting' 'proxy'
            & $verdict FAIL 'A proxy setting is blocking websites - remove it' 'proxy'
        } else {
            Write-Result FAIL 'Step 6 - Websites: secure sites will not load' 'time'
            & $verdict FAIL 'Secure websites fail - usually a wrong clock, or security software / a hotel or captive Wi-Fi login page' 'time'
        }
        return
    }
    Write-Result PASS 'Step 6 - Websites: loading normally'
    & $verdict PASS 'The network works end to end. If it still feels slow, run the Network and speed test' ''
}

function Invoke-RenewIp {
    if (-not (Confirm-Fix "Renew this PC's IP address?`r`n`r`nThe connection drops for a few seconds.")) { return }
    Set-Status 'Renewing IP address...'
    [void](Invoke-Hidden 'ipconfig.exe' '/release')
    [void](Invoke-Hidden 'ipconfig.exe' '/renew')
    ipconfig /flushdns | Out-Null
    Add-FixEntry FIX 'IP address renewed'
}

# ================================================================== DETAILED DRIVE HEALTH
function Get-SmartAttributes([byte[]]$Data) {
    $attrs = @{}
    if (-not $Data) { return $attrs }
    for ($i = 2; ($i + 12) -le $Data.Length -and $i -lt 362; $i += 12) {
        $id = [int]$Data[$i]
        if ($id -eq 0) { continue }
        $raw = [uint64]0
        for ($b = 0; $b -lt 6; $b++) { $raw += ([uint64]$Data[$i + 5 + $b]) -shl (8 * $b) }
        $attrs[$id] = [pscustomobject]@{ Current = [int]$Data[$i + 3]; Raw = $raw }
    }
    return $attrs
}

function Write-SmartAttributes($A) {
    if ($A.ContainsKey(9)) {
        $h = [double]($A[9].Raw -band 0xFFFFFFFF)
        Write-Result INFO ("    Powered on: {0:N0} hours (about {1:N1} years of use)" -f $h, ($h / 8760))
    }
    $checks = @(
        ,@(5, 'Reallocated sectors')
        ,@(197, 'Sectors waiting to be reallocated')
        ,@(198, 'Unreadable sectors')
        ,@(187, 'Reported uncorrectable errors')
        ,@(199, 'Cable or connection errors (CRC)')
    )
    foreach ($c in $checks) {
        $id = [int]$c[0]
        if (-not $A.ContainsKey($id)) { continue }
        $v = [double]($A[$id].Raw -band 0xFFFFFFFFFFFF)
        $st = 'PASS'; $act = ''
        switch ($id) {
            5   { if ($v -gt 50) { $st = 'FAIL' } elseif ($v -gt 0) { $st = 'WARN' } }
            197 { if ($v -gt 0) { $st = 'FAIL' } }
            198 { if ($v -gt 0) { $st = 'FAIL' } }
            187 { if ($v -gt 0) { $st = 'WARN' } }
            199 { if ($v -gt 0) { $st = 'WARN' } }
        }
        $txt = ("    {0}: {1:N0}" -f $c[1], $v)
        if ($id -eq 199 -and $v -gt 0) { $txt += ' - reseat or replace the drive cable' }
        if ($st -ne 'PASS' -and $id -ne 199) { $act = 'drive' }
        if ($st -eq 'FAIL') { $script:Facts['DriveFail'] = $true; $txt += ' - drive is failing, back up now' }
        Write-Result $st $txt $act
    }
    foreach ($lid in 231, 202, 177, 233, 169) {
        if ($A.ContainsKey($lid)) {
            $life = [int]$A[$lid].Current
            if ($life -gt 0 -and $life -le 100) {
                if ($life -lt 10) { Write-Result FAIL "    SSD life left: about $life% - replace soon" 'drive' }
                elseif ($life -lt 30) { Write-Result WARN "    SSD life left: about $life%" }
                else { Write-Result PASS "    SSD life left: about $life%" }
                break
            }
        }
    }
    if ($A.ContainsKey(241)) {
        $tb = [double]$A[241].Raw * 512 / 1e12
        if ($tb -gt 0 -and $tb -lt 5000) { Write-Result INFO ("    Data written: about {0:N1} TB" -f $tb) }
    }
}

function Test-DriveDetail {
    Write-Result HEAD 'Detailed Drive Health'
    $any = $false
    $disks = @(Get-CimInstance Win32_DiskDrive -ErrorAction SilentlyContinue)
    foreach ($sd in @(Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictData -ErrorAction SilentlyContinue)) {
        $disk = $disks | Where-Object { $_.PNPDeviceID -and $sd.InstanceName -like ($_.PNPDeviceID + '*') } | Select-Object -First 1
        $name = 'Drive'
        if ($disk) { $name = $disk.Model }
        $a = Get-SmartAttributes ([byte[]]$sd.VendorSpecific)
        if ($a.Count -eq 0) { continue }
        $any = $true
        Write-Result INFO "Drive: $name"
        Write-SmartAttributes $a
    }
    foreach ($pd in @(Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object { "$($_.BusType)" -eq 'NVMe' })) {
        try { $rc = $pd | Get-StorageReliabilityCounter -ErrorAction Stop } catch { continue }
        $any = $true
        Write-Result INFO "Drive: $($pd.FriendlyName) (NVMe)"
        if ($rc.PowerOnHours) { Write-Result INFO ("    Powered on: {0:N0} hours (about {1:N1} years of use)" -f $rc.PowerOnHours, ($rc.PowerOnHours / 8760)) }
        if ($null -ne $rc.Wear) {
            $life = 100 - [int]$rc.Wear
            if ($life -lt 10) { Write-Result FAIL "    SSD life left: about $life% - replace soon" 'drive' }
            elseif ($life -lt 30) { Write-Result WARN "    SSD life left: about $life%" }
            else { Write-Result PASS "    SSD life left: about $life%" }
        }
        if ($rc.ReadErrorsUncorrected -gt 0) { $script:Facts['DriveFail'] = $true; Write-Result FAIL "    Uncorrectable read errors: $($rc.ReadErrorsUncorrected) - back up now" 'drive' }
        elseif ($null -ne $rc.ReadErrorsUncorrected) { Write-Result PASS '    Uncorrectable read errors: 0' }
        if ($rc.TemperatureMax) { Write-Result INFO "    Highest temperature recorded: $($rc.TemperatureMax) C" }
    }
    if (-not $any) { Write-Result INFO 'This PC does not share detailed drive data with Windows (common on some laptops and USB drives)' }
}

# ================================================================== BATTERY DRAIN TEST
function Get-BatteryNow {
    $st = Get-CimInstance -Namespace root\wmi -ClassName BatteryStatus -ErrorAction SilentlyContinue | Select-Object -First 1
    $full = (Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue | Select-Object -First 1).FullChargedCapacity
    $pct = (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1).EstimatedChargeRemaining
    return [pscustomobject]@{ Cap = $st.RemainingCapacity; Rate = $st.DischargeRate; Full = $full; Pct = $pct
        OnPower = ([System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus -eq 'Online') }
}

function Show-BatteryDrainTest {
    if (-not (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { [void]$script:Ask.Show('No battery found on this PC.', 'Battery drain test'); return }
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Electronic Fix - Battery drain test'
    $f.Size = New-Object System.Drawing.Size(540, 460)
    $f.StartPosition = 'CenterScreen'
    $f.BackColor = [System.Drawing.Color]::White
    $f.Font = New-Object System.Drawing.Font('Segoe UI', 10)
    $intro = New-Object System.Windows.Forms.Label
    $intro.Text = "Unplug the charger, then press Start. The screen stays on (normal brightness) and the PC sits idle.`r`nThe result estimates battery life for light use like web browsing."
    $intro.Size = New-Object System.Drawing.Size(500, 48); $intro.Location = New-Object System.Drawing.Point(14, 10)
    $lblDur = New-Object System.Windows.Forms.Label; $lblDur.Text = 'Minutes:'; $lblDur.AutoSize = $true; $lblDur.Location = New-Object System.Drawing.Point(14, 72)
    $dur = New-Object System.Windows.Forms.ComboBox; $dur.DropDownStyle = 'DropDownList'; [void]$dur.Items.AddRange(@('5', '10', '15', '30')); $dur.SelectedIndex = 1
    $dur.Location = New-Object System.Drawing.Point(84, 68); $dur.Width = 56
    $bStart = New-EFButton 'Start' $null; $bStart.SetPrimary($EFRed); $bStart.SetBounds(160, 64, 110, 34)
    $bStop = New-EFButton 'Stop' $null; $bStop.SetBounds(280, 64, 110, 34); $bStop.Enabled = $false
    $big = New-Object System.Windows.Forms.Label
    $big.Font = New-Object System.Drawing.Font('Segoe UI', 13)
    $big.Size = New-Object System.Drawing.Size(500, 120); $big.Location = New-Object System.Drawing.Point(14, 108)
    $b0 = Get-BatteryNow
    $big.Text = "Charge now: $($b0.Pct)%`r`nPower use: -`r`nEstimated battery life: -"
    $log = New-Object System.Windows.Forms.ListBox; $log.Size = New-Object System.Drawing.Size(498, 150); $log.Location = New-Object System.Drawing.Point(14, 236)
    $f.Controls.AddRange(@($intro, $lblDur, $dur, $bStart, $bStop, $big, $log))

    $state = @{ Running = $false; Start = $null; End = $null; StartCap = $null; StartPct = $null; Watts = $null; Hours = $null; Samples = 0 }
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 10000
    $stopAll = { $timer.Stop(); [EFPower]::KeepAwake($false); $state.Running = $false; $bStart.Enabled = $true; $bStop.Enabled = $false }
    $timer.Add_Tick({
        $b = Get-BatteryNow
        $state.Samples++
        if ($b.OnPower) { & $stopAll; [void]$log.Items.Add('Charger plugged in - test stopped.'); return }
        $mins = ((Get-Date) - $state.Start).TotalMinutes
        $w = $null
        if ($state.StartCap -and $b.Cap -and $mins -ge 1 -and $state.StartCap -gt $b.Cap) { $w = (($state.StartCap - $b.Cap) / 1000.0) / ($mins / 60.0) }
        elseif ($b.Rate -and $b.Rate -gt 0) { $w = $b.Rate / 1000.0 }
        if ($w -and $w -gt 0.5) {
            $state.Watts = $w
            if ($b.Full) { $state.Hours = ($b.Full / 1000.0) / $w }
        }
        $wTxt = '-'; if ($state.Watts) { $wTxt = '{0:N1} W' -f $state.Watts }
        $hTxt = 'measuring...'; if ($state.Hours) { $hTxt = '{0}h {1:00}m from a full charge' -f [int][math]::Floor($state.Hours), [int](($state.Hours % 1) * 60) }
        $left = $state.End - (Get-Date); if ($left.TotalSeconds -lt 0) { $left = New-TimeSpan }
        $big.Text = "Charge now: $($b.Pct)%   (time left: $('{0:mm\:ss}' -f $left))`r`nPower use: $wTxt`r`nEstimated battery life: $hTxt"
        [void]$log.Items.Add(("{0:HH:mm:ss}  {1}%  {2}" -f (Get-Date), $b.Pct, $wTxt))
        $log.TopIndex = $log.Items.Count - 1
        if ((Get-Date) -ge $state.End) { & $stopAll; [void]$log.Items.Add('Finished.') }
    })
    $bStart.Add_Click({
        $b = Get-BatteryNow
        if ($b.OnPower) { [void]$script:Ask.Show('Unplug the charger first, then press Start.', 'Battery drain test'); return }
        $state.Start = Get-Date
        $state.End = (Get-Date).AddMinutes([int]$dur.SelectedItem)
        $state.StartCap = $b.Cap; $state.StartPct = $b.Pct; $state.Watts = $null; $state.Hours = $null; $state.Samples = 0
        $state.Running = $true
        [EFPower]::KeepAwake($true)
        $bStart.Enabled = $false; $bStop.Enabled = $true
        [void]$log.Items.Add("Started at $($b.Pct)% for $($dur.SelectedItem) minutes.")
        $timer.Start()
    })
    $bStop.Add_Click({ & $stopAll; [void]$log.Items.Add('Stopped.') })
    $f.Add_FormClosing({ if ($state.Running) { & $stopAll } })
    [void]$f.ShowDialog()
    $timer.Dispose()
    [EFPower]::KeepAwake($false)
    if (-not $state.Hours) { return }
    $detail = "uses {0:N1} W at light use - about {1}h {2:00}m from a full charge" -f $state.Watts, [int][math]::Floor($state.Hours), [int](($state.Hours % 1) * 60)
    $script:Facts['BatteryHours'] = $state.Hours
    Add-HwResult 'Battery drain test' $detail
}

# ================================================================== WEBCAM AND MICROPHONE (in Edge)
$script:CamMicHtml = @'
<!DOCTYPE html><html><head><meta charset="utf-8"><title>Electronic Fix - Webcam and microphone test</title>
<style>body{margin:0;font-family:Segoe UI,Arial,sans-serif;background:#f4f5f7;color:#22262b}
header{background:#fff;border-bottom:3px solid #cc0000;padding:12px 20px;font-size:18px}header b{color:#cc0000}
main{display:flex;gap:16px;padding:16px;flex-wrap:wrap}.card{background:#fff;border-radius:12px;padding:16px;flex:1;min-width:340px;box-shadow:0 1px 3px rgba(0,0,0,.08)}
h2{margin:0 0 10px;font-size:15px;color:#8a9097;text-transform:uppercase;letter-spacing:.05em}
video{width:100%;background:#111;border-radius:8px;aspect-ratio:16/9;object-fit:contain}
select{width:100%;padding:6px;margin-bottom:10px;border-radius:6px;border:1px solid #d6d9dd}
.meter{height:22px;background:#eceef1;border-radius:11px;overflow:hidden}.meter div{height:100%;width:0;background:#1e9e5a;transition:width .05s}
.info{font-size:13px;color:#5b6168;margin:8px 0}.big{font-size:22px;font-weight:600;margin:10px 0}
button{background:#cc0000;color:#fff;border:0;border-radius:8px;padding:9px 16px;font-size:14px;cursor:pointer}button:disabled{background:#c9ccd1}
.bad{color:#b42323;font-weight:600}.done{margin-top:14px;padding:10px;background:#fdf2e0;border-radius:8px;font-size:14px}</style></head>
<body><header><b>ELECTRONIC FIX</b> &nbsp;Webcam and microphone test</header>
<main><div class="card"><h2>Webcam</h2><select id="cams"></select><video id="v" autoplay playsinline muted></video><div class="info" id="camInfo">Starting camera...</div></div>
<div class="card"><h2>Microphone</h2><select id="mics"></select><div class="info">Talk or tap near the microphone - the bar should move.</div>
<div class="meter"><div id="lvl"></div></div><div class="big" id="peak">Level: 0%</div>
<button id="rec">Record 4 seconds</button> <audio id="play" controls style="width:100%;margin-top:10px"></audio><div class="info" id="micInfo"></div></div></main>
<div style="padding:0 16px 16px"><div class="done">When you are done, close this window - the tool will ask whether each test passed.</div></div>
<script>
var camStream=null,micStream=null,ac=null,an=null,raf=0,peak=0;
function fill(sel,list,kind){sel.innerHTML='';list.forEach(function(d,i){var o=document.createElement('option');o.value=d.deviceId;o.textContent=d.label||(kind+' '+(i+1));sel.appendChild(o);});}
function startCam(id){if(camStream){camStream.getTracks().forEach(function(t){t.stop();});}
 navigator.mediaDevices.getUserMedia({video:id?{deviceId:{exact:id},width:{ideal:1920}}:{width:{ideal:1920}}}).then(function(s){camStream=s;var v=document.getElementById('v');v.srcObject=s;
 var t=s.getVideoTracks()[0];var st=t.getSettings();document.getElementById('camInfo').textContent=t.label+(st.width?(' - '+st.width+' x '+st.height):'');}).catch(function(e){document.getElementById('camInfo').innerHTML='<span class="bad">Camera not working: '+e.name+'</span> (unplugged, disabled, blocked by a privacy switch, or missing driver)';});}
function startMic(id){if(micStream){micStream.getTracks().forEach(function(t){t.stop();});}if(raf){cancelAnimationFrame(raf);}
 navigator.mediaDevices.getUserMedia({audio:id?{deviceId:{exact:id}}:true}).then(function(s){micStream=s;document.getElementById('micInfo').textContent=s.getAudioTracks()[0].label;
 ac=ac||new (window.AudioContext||window.webkitAudioContext)();var src=ac.createMediaStreamSource(s);an=ac.createAnalyser();an.fftSize=1024;src.connect(an);var buf=new Float32Array(an.fftSize);peak=0;
 (function loop(){an.getFloatTimeDomainData(buf);var sum=0;for(var i=0;i<buf.length;i++){sum+=buf[i]*buf[i];}var lvl=Math.min(100,Math.round(Math.sqrt(sum/buf.length)*300));if(lvl>peak){peak=lvl;}
 document.getElementById('lvl').style.width=lvl+'%';document.getElementById('peak').textContent='Level: '+lvl+'%   (highest '+peak+'%)';raf=requestAnimationFrame(loop);})();
 }).catch(function(e){document.getElementById('micInfo').innerHTML='<span class="bad">Microphone not working: '+e.name+'</span> (disabled, muted by a key or switch, or missing driver)';});}
document.getElementById('rec').onclick=function(){if(!micStream){return;}var b=this;b.disabled=true;b.textContent='Recording...';var ch=[];var r=new MediaRecorder(micStream);
 r.ondataavailable=function(e){ch.push(e.data);};r.onstop=function(){var a=document.getElementById('play');a.src=URL.createObjectURL(new Blob(ch));a.play();b.disabled=false;b.textContent='Record 4 seconds';};r.start();setTimeout(function(){r.stop();},4000);};
navigator.mediaDevices.getUserMedia({video:true,audio:true}).catch(function(){}).then(function(s){if(s){s.getTracks().forEach(function(t){t.stop();});}return navigator.mediaDevices.enumerateDevices();}).then(function(ds){
 var cams=ds.filter(function(d){return d.kind==='videoinput';}),mics=ds.filter(function(d){return d.kind==='audioinput';});
 var cs=document.getElementById('cams'),ms=document.getElementById('mics');fill(cs,cams,'Camera');fill(ms,mics,'Microphone');
 if(cams.length){startCam(cams[0].deviceId);}else{document.getElementById('camInfo').innerHTML='<span class="bad">No camera found</span> - check Device Manager, the privacy switch or the camera key';}
 if(mics.length){startMic(mics[0].deviceId);}else{document.getElementById('micInfo').innerHTML='<span class="bad">No microphone found</span>';}
 cs.onchange=function(){startCam(cs.value);};ms.onchange=function(){startMic(ms.value);};});
</script></body></html>
'@

function Get-EdgePath {
    return (@("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
              "$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe") |
            Where-Object { Test-Path $_ } | Select-Object -First 1)
}

function Show-CamMicTest {
    $browser = Get-EdgePath
    $cams = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { $_.PNPClass -eq 'Camera' -or $_.PNPClass -eq 'Image' })
    $camDetail = 'No camera detected by Windows'
    if ($cams.Count -gt 0) { $camDetail = 'Camera: ' + (($cams | ForEach-Object { $_.Name }) -join ', ') }
    if (-not $browser) {
        Show-CameraTest
        Show-MicTest
        return
    }
    $html = Join-Path $env:TEMP 'ef-cammic.html'
    Set-Content -LiteralPath $html -Value $script:CamMicHtml -Encoding UTF8
    $profileDir = Join-Path $env:TEMP 'ef-cammic-profile'
    $argsList = "--app=`"file:///$($html -replace '\\', '/')`" --use-fake-ui-for-media-stream --autoplay-policy=no-user-gesture-required --no-first-run --window-size=1000,760 --user-data-dir=`"$profileDir`""
    $p = Start-Process -FilePath $browser -ArgumentList $argsList -PassThru
    Wait-Process2 $p 'Webcam and microphone test open - close that window when done...'
    Set-Status 'Ready.'
    Add-HwResult 'Webcam' $camDetail
    Add-HwResult 'Microphone' ''
}

# ================================================================== MALWARE HIDING PLACES
$script:Persistence = New-Object System.Collections.ArrayList

function Get-ExePath([string]$Cmd) {
    $c = [Environment]::ExpandEnvironmentVariables([string]$Cmd).Trim()
    if ($c.StartsWith('"')) { $e = $c.IndexOf('"', 1); if ($e -gt 1) { return $c.Substring(1, $e - 1) } }
    $m = [regex]::Match($c, '^(.+?\.(exe|com|bat|cmd|vbs|js|ps1|dll|scr))(\s|,|$)', 'IgnoreCase')
    if ($m.Success) { return $m.Groups[1].Value }
    return ($c -split '\s')[0]
}

function Test-TrustedFile([string]$Path) {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return $false }
    try { return ((Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction Stop).Status -eq 'Valid') } catch { return $false }
}

function Get-PersistenceReason([string]$Cmd) {
    $c = [Environment]::ExpandEnvironmentVariables([string]$Cmd)
    if ($c -match '(?i)(powershell|pwsh)(\.exe)?["'']?\s.*(\s-e(c|nc|ncodedcommand)?\s|-w(indowstyle)?\s+h(idden)?\b|downloadstring|iex\b|invoke-expression)') { return 'hidden PowerShell command' }
    if ($c -match '(?i)\bmshta(\.exe)?\b') { return 'runs a script with mshta' }
    if ($c -match '(?i)\b(wscript|cscript)(\.exe)?\b') { return 'runs a hidden script' }
    if ($c -match '(?i)regsvr32.*(/i:http|scrobj)') { return 'downloads code with regsvr32' }
    if ($c -match '(?i)certutil.*urlcache|bitsadmin.*transfer') { return 'downloads files in the background' }
    $exe = Get-ExePath $c
    if ($exe -match '(?i)\\AppData\\|\\Temp\\|\\Users\\Public\\|^[a-z]:\\ProgramData\\[^\\]+$|\\Windows\\Temp\\') {
        if (-not (Test-Path -LiteralPath $exe)) { return $null }
        if (-not (Test-TrustedFile $exe)) { return 'unsigned program in a user folder' }
    }
    return $null
}

function Get-PersistenceItems {
    $items = New-Object System.Collections.ArrayList
    foreach ($t in @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.State -ne 'Disabled' -and $_.TaskPath -notlike '\Microsoft\*' })) {
        foreach ($ac in @($t.Actions)) {
            if (-not $ac.Execute) { continue }
            $cmd = "$($ac.Execute) $($ac.Arguments)"
            $why = Get-PersistenceReason $cmd
            if ($why) { [void]$items.Add([pscustomobject]@{ Kind = 'Task'; Name = $t.TaskName; Detail = "$why - $cmd"; Ref = $t }); break }
        }
    }
    foreach ($s in @(Get-CimInstance Win32_Service -ErrorAction SilentlyContinue | Where-Object { $_.StartMode -ne 'Disabled' -and $_.PathName })) {
        $why = Get-PersistenceReason $s.PathName
        if ($why) { [void]$items.Add([pscustomobject]@{ Kind = 'Service'; Name = $s.DisplayName; Detail = "$why - $($s.PathName)"; Ref = $s.Name }) }
    }
    foreach ($r in @(Get-StartupItems | Where-Object { $_.Enabled })) {
        $why = Get-PersistenceReason $r.Command
        if ($why) { [void]$items.Add([pscustomobject]@{ Kind = 'Startup'; Name = $r.Name; Detail = "$why - $($r.Command)"; Ref = $r }) }
    }
    foreach ($c in @(Get-CimInstance -Namespace root\subscription -ClassName __EventConsumer -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'SCM Event Log Consumer' })) {
        $what = $c.CommandLineTemplate
        if (-not $what) { $what = 'script consumer' }
        [void]$items.Add([pscustomobject]@{ Kind = 'WMI'; Name = $c.Name; Detail = "hidden WMI trigger - $what"; Ref = $c })
    }
    try {
        $mp = Get-MpPreference -ErrorAction Stop
        foreach ($x in @($mp.ExclusionPath)) { if ($x) { [void]$items.Add([pscustomobject]@{ Kind = 'ExclusionPath'; Name = $x; Detail = 'Defender skips this folder - malware adds these'; Ref = $x }) } }
        foreach ($x in @($mp.ExclusionProcess)) { if ($x) { [void]$items.Add([pscustomobject]@{ Kind = 'ExclusionProcess'; Name = $x; Detail = 'Defender skips this program - malware adds these'; Ref = $x }) } }
    } catch {}
    return $items
}

function Test-Persistence {
    Write-Result HEAD 'Malware Hiding Places'
    Set-Status 'Checking scheduled tasks, services and startup entries...'
    $script:Persistence.Clear()
    foreach ($i in @(Get-PersistenceItems)) { [void]$script:Persistence.Add($i) }
    $script:Facts['Persistence'] = $script:Persistence.Count
    if ($script:Persistence.Count -eq 0) { Write-Result PASS 'Scheduled tasks, services, startup entries, WMI and Defender exclusions look clean'; return }
    foreach ($i in $script:Persistence) {
        $d = $i.Detail; if ($d.Length -gt 110) { $d = $d.Substring(0, 107) + '...' }
        Write-Result WARN "$($i.Kind): $($i.Name) - $d" 'persist'
    }
}

function Show-PersistenceCleanup {
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    Set-Status 'Scanning malware hiding places...'
    $list = @(Get-PersistenceItems)
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    Set-Status 'Ready.'
    if ($list.Count -eq 0) { [void]$script:Ask.Show('Nothing suspicious found in scheduled tasks, services, startup entries, WMI or Defender exclusions.', 'Malware hiding places'); return }
    $items = foreach ($i in $list) { [pscustomobject]@{ Text = "$($i.Kind): $($i.Name)"; Detail = $i.Detail; Checked = $true; Highlight = $true } }
    $sel = Show-Checklist -Title 'Malware hiding places' -Columns 'Item', 'Why it was flagged' -ApplyText 'Disable selected' -Items @($items) `
        -Intro "These start programs in ways malware uses. Untick anything you recognise as the customer's own software.`r`nTasks, services and startup entries are DISABLED, not deleted, so they can be turned back on."
    if ($null -eq $sel) { return }
    $done = @(); $failed = @()
    for ($n = 0; $n -lt $list.Count; $n++) {
        if (-not $sel[$n]) { continue }
        $i = $list[$n]
        try {
            switch ($i.Kind) {
                'Task'    { Disable-ScheduledTask -TaskName $i.Ref.TaskName -TaskPath $i.Ref.TaskPath -ErrorAction Stop | Out-Null }
                'Service' { Stop-Service -Name $i.Ref -Force -ErrorAction SilentlyContinue; Set-Service -Name $i.Ref -StartupType Disabled -ErrorAction Stop }
                'Startup' { Set-StartupEnabled $i.Ref $false }
                'WMI'     {
                    Get-CimInstance -Namespace root\subscription -ClassName __FilterToConsumerBinding -ErrorAction SilentlyContinue |
                        Where-Object { "$($_.Consumer)" -like "*$($i.Name)*" } | Remove-CimInstance -ErrorAction SilentlyContinue
                    $i.Ref | Remove-CimInstance -ErrorAction Stop
                }
                'ExclusionPath'    { Remove-MpPreference -ExclusionPath $i.Ref -ErrorAction Stop }
                'ExclusionProcess' { Remove-MpPreference -ExclusionProcess $i.Ref -ErrorAction Stop }
            }
            $done += $i.Name
        } catch { $failed += $i.Name }
    }
    if ($done.Count -gt 0) { Add-FixEntry FIX ("Malware hiding places disabled - $($done.Count): " + (Join-Short $done 8)) }
    if ($failed.Count -gt 0) { Add-FixEntry WARN ("Could not disable: " + (Join-Short $failed 8)) }
}

function Invoke-SafetyScanner {
    if (-not (Assert-Online 'download Microsoft Safety Scanner')) { return }
    if (-not (Confirm-Fix "Run Microsoft Safety Scanner as a second opinion?`r`n`r`nIt downloads about 200 MB from Microsoft, then runs a quick scan and removes anything it finds (10-30 minutes). The window stays usable.")) { return }
    $exe = Join-Path $env:TEMP 'ef-msert.exe'
    $url = 'https://go.microsoft.com/fwlink/?LinkId=212732'
    if (-not [Environment]::Is64BitOperatingSystem) { $url = 'https://go.microsoft.com/fwlink/?LinkId=212733' }
    [void](Invoke-PsJob "[Net.ServicePointManager]::SecurityProtocol = 'Tls12'; (New-Object Net.WebClient).DownloadFile('$url', '$exe')" 'Downloading Microsoft Safety Scanner (about 200 MB)...')
    if (-not (Test-Path -LiteralPath $exe)) { Add-FixEntry WARN 'Microsoft Safety Scanner download failed'; return }
    $logPath = "$env:SystemRoot\debug\msert.log"
    $start = Get-Date
    $p = Start-Process -FilePath $exe -ArgumentList '/Q' -PassThru -WindowStyle Hidden
    Wait-Process2 $p 'Microsoft Safety Scanner is scanning (quick scan)...'
    Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
    $summary = ''
    if ((Test-Path -LiteralPath $logPath) -and (Get-Item -LiteralPath $logPath).LastWriteTime -ge $start) {
        $txt = Get-Content -LiteralPath $logPath -Raw -ErrorAction SilentlyContinue
        $last = $txt.Substring([math]::Max(0, $txt.LastIndexOf('Microsoft Safety Scanner')))
        if ($last -match '(?i)No infection found') { $summary = 'no threats found' }
        elseif ($last -match '(?i)Found ([^\r\n]+)') { $summary = 'found: ' + $matches[1] }
    }
    if (-not $summary) { $summary = 'scan finished (see C:\Windows\debug\msert.log)' }
    if ($summary -like 'found*') { Add-FixEntry WARN "Microsoft Safety Scanner - $summary (removed where possible)" }
    else { Add-FixEntry FIX "Microsoft Safety Scanner - $summary" }
}

# ================================================================== REMOVE BROWSER EXTENSIONS
$script:ExtBad = 'coupon|search|pdf converter|converter|weather|shopping|deals|savings|package track|recipe|manuals|maps.*directions|tv stream|speed ?test|safe ?brows|new tab'
$script:ExtBuiltin = 'Chrome Web Store Payments|Google Docs Offline|Edge relevant text changes|Microsoft Clipboard Extension|Google Translate|^Slides$|^Docs$|^Sheets$'

function Show-ExtensionRemover {
    $exts = @(Get-BrowserExtensions | Where-Object { $_.Name -notmatch $script:ExtBuiltin })
    if ($exts.Count -eq 0) { [void]$script:Ask.Show('No browser extensions found for this Windows account.', 'Remove browser extensions'); return }
    $items = foreach ($e in $exts) {
        $flag = ($e.Name -match $script:ExtBad)
        $d = $e.Id; if ($flag) { $d = "Looks like adware - $($e.Id)" }
        [pscustomobject]@{ Text = "$($e.Browser): $($e.Name)"; Detail = $d; Checked = $flag; Highlight = $flag }
    }
    $sel = Show-Checklist -Title 'Remove browser extensions' -Columns 'Extension', 'Why / ID' -ApplyText 'Remove selected' -Items @($items) `
        -Intro "Red = looks like adware. Chrome, Edge and Firefox will be closed first.`r`nIf the customer syncs their browser to an account, removed extensions can come back - remove them there too."
    if ($null -eq $sel) { return }
    $chosen = @(); for ($i = 0; $i -lt $exts.Count; $i++) { if ($sel[$i]) { $chosen += $exts[$i] } }
    if ($chosen.Count -eq 0) { return }
    Stop-Process -Name chrome, msedge, firefox -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    $done = @()
    foreach ($e in $chosen) {
        try {
            if ($e.Browser -eq 'Firefox') {
                if ($e.Dir -and (Test-Path -LiteralPath $e.Dir)) { Remove-Item -LiteralPath $e.Dir -Recurse -Force -ErrorAction Stop }
            } else {
                if ($e.Dir -and (Test-Path -LiteralPath $e.Dir)) { Remove-Item -LiteralPath $e.Dir -Recurse -Force -ErrorAction Stop }
                $vendor = 'Google\Chrome'; if ($e.Browser -eq 'Edge') { $vendor = 'Microsoft\Edge' }
                foreach ($root in 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node', 'HKCU:\SOFTWARE') {
                    Remove-Item -LiteralPath "$root\$vendor\Extensions\$($e.Id)" -Recurse -Force -ErrorAction SilentlyContinue
                }
                foreach ($root in 'HKLM:\SOFTWARE\Policies', 'HKCU:\SOFTWARE\Policies') {
                    $fl = "$root\$vendor\ExtensionInstallForcelist"
                    $props = Get-ItemProperty -LiteralPath $fl -ErrorAction SilentlyContinue
                    if ($props) {
                        foreach ($pp in $props.PSObject.Properties) {
                            if ($pp.Name -notlike 'PS*' -and "$($pp.Value)" -like "$($e.Id)*") { Remove-ItemProperty -LiteralPath $fl -Name $pp.Name -ErrorAction SilentlyContinue }
                        }
                    }
                }
            }
            $done += "$($e.Browser) $($e.Name)"
        } catch { Add-FixEntry WARN "Could not remove $($e.Browser) extension $($e.Name): $($_.Exception.Message)" }
    }
    if ($done.Count -gt 0) { Add-FixEntry FIX ("Browser extensions removed - $($done.Count): " + (Join-Short $done 8)) }
}

# ================================================================== WINDOWS RESET HELPER
function Show-ResetHelper {
    if (-not (Test-Path -LiteralPath (Join-Path (Get-ReportFolder) 'Rescue'))) {
        $r0 = $script:Ask.Show("Save a before-reinstall rescue sheet first?`r`n`r`nIt writes down the Windows key, BitLocker keys, Wi-Fi passwords, printers and programs so you can set the PC back up.", 'Reset or reinstall Windows', 'YesNo', 'Question')
        if ("$r0" -eq 'Yes') { Show-RescueSheet }
    }
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Electronic Fix - Reset or reinstall Windows'
    $f.Size = New-Object System.Drawing.Size(520, 440)
    $f.StartPosition = 'CenterScreen'
    $f.BackColor = [System.Drawing.Color]::White
    $f.Font = New-Object System.Drawing.Font('Segoe UI', 10)
    $note = New-Object System.Windows.Forms.Label
    $note.Text = "Before any reset: back up the customer's data, note the BitLocker recovery key, and save the reports."
    $note.Size = New-Object System.Drawing.Size(470, 40); $note.Location = New-Object System.Drawing.Point(16, 10)
    $note.ForeColor = $EFRed
    $f.Controls.Add($note)
    $state = @{ Choice = '' }
    $opts = @(
        ,@('reset', 'Reset this PC (keep files or remove everything)')
        ,@('recovery', 'Restart into recovery options (advanced startup)')
        ,@('assistant', 'Download Windows 11 Installation Assistant (upgrade)')
        ,@('mct11', 'Download Windows 11 install USB tool')
        ,@('mct10', 'Download Windows 10 install USB tool')
        ,@('settings', 'Open Windows recovery settings')
    )
    $y = 56
    foreach ($o in $opts) {
        $b = New-EFButton $o[1] $null
        $b.AlignLeft = $true
        $b.Tag = $o[0]
        $b.SetBounds(16, $y, 470, 40)
        $b.Add_Click({ $state.Choice = [string]$this.Tag; $f.Close() })
        $f.Controls.Add($b)
        $y += 48
    }
    [void]$f.ShowDialog()
    $desk = [Environment]::GetFolderPath('Desktop')
    $dl = {
        param($url, $name, $label)
        if (-not (Assert-Online 'download it')) { return }
        $path = Join-Path $desk $name
        [void](Invoke-PsJob "[Net.ServicePointManager]::SecurityProtocol = 'Tls12'; (New-Object Net.WebClient).DownloadFile('$url', '$path')" "Downloading $label...")
        if (Test-Path -LiteralPath $path) { Add-FixEntry FIX "$label downloaded to the desktop"; Start-Process -FilePath $path }
        else { Add-FixEntry WARN "$label download failed" }
    }
    switch ($state.Choice) {
        'reset' {
            if (Confirm-Fix "Open Reset this PC?`r`n`r`nWindows asks whether to keep the customer's files or remove everything. Make sure the data is backed up first.") {
                $sr = "$env:SystemRoot\System32\systemreset.exe"
                if (Test-Path $sr) { Start-Process $sr } else { Start-Process 'ms-settings:recovery' }
                Add-FixEntry FIX 'Reset this PC opened'
            }
        }
        'recovery' {
            if (Confirm-Fix "Restart into recovery options now?`r`n`r`nThe PC restarts in 10 seconds. Save the reports first.") {
                Add-FixEntry FIX 'Restarting into recovery options'
                shutdown.exe /r /o /t 10 | Out-Null
            }
        }
        'assistant' { & $dl 'https://go.microsoft.com/fwlink/?linkid=2171764' 'Windows11InstallationAssistant.exe' 'Windows 11 Installation Assistant' }
        'mct11'     { & $dl 'https://go.microsoft.com/fwlink/?linkid=2156295' 'MediaCreationTool_Win11.exe' 'Windows 11 install USB tool' }
        'mct10'     { & $dl 'https://go.microsoft.com/fwlink/?LinkId=691209' 'MediaCreationTool_Win10.exe' 'Windows 10 install USB tool' }
        'settings'  { Start-Process 'ms-settings:recovery' }
    }
}

# ================================================================== QUICK FIXES
function Invoke-Fix([string]$Name, [string]$Confirm, [scriptblock]$Action) {
    if ($Confirm) {
        $r = $script:Ask.Show($Confirm, "Electronic Fix - $Name", 'YesNo', 'Warning')
        if ("$r" -ne 'Yes') { return }
    }
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    Set-Status "Running: $Name..."
    $status = 'FIX'
    try {
        $result = & $Action
        $text = $Name
        if ($result) { $text += " - $result" }
    } catch {
        $status = 'WARN'
        $text = "$Name failed: $($_.Exception.Message)"
    }
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    Add-FixEntry $status $text
    Set-Status 'Ready.'
}

$FixRestorePoint = {
    Invoke-Fix 'Restore point' '' {
        $key = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        New-ItemProperty -Path $key -Name 'SystemRestorePointCreationFrequency' -Value 0 -PropertyType DWord -Force | Out-Null
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description 'Electronic Fix - before repairs' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        'created "Electronic Fix - before repairs"'
    }
}

$FixStartup  = { try { Show-StartupManager } catch { Add-FixEntry WARN "Startup apps failed: $($_.Exception.Message)" } }
$FixCleaner  = { try { Show-Cleaner } catch { $form.Cursor = [System.Windows.Forms.Cursors]::Default; Add-FixEntry WARN "Cleaner failed: $($_.Exception.Message)" } }
$FixPrograms = { try { Show-Uninstaller } catch { $form.Cursor = [System.Windows.Forms.Cursors]::Default; Add-FixEntry WARN "Remove programs failed: $($_.Exception.Message)" } }
$FixTweaks   = { try { Show-Tweaks } catch { Add-FixEntry WARN "Ads and pop-ups failed: $($_.Exception.Message)" } }

$FixFull     = { try { Invoke-FullService } catch { $form.Cursor = [System.Windows.Forms.Cursors]::Default; Add-FixEntry WARN "Full service stopped: $($_.Exception.Message)" } }
$FixBackup   = { try { Show-Backup } catch { Add-FixEntry WARN "Backup error: $($_.Exception.Message)" } }
$FixRestore  = { try { Show-Restore } catch { $form.Cursor = [System.Windows.Forms.Cursors]::Default; Add-FixEntry WARN "Restore error: $($_.Exception.Message)" } }
$FixMalware  = { try { Show-MalwareScan } catch { Add-FixEntry WARN "Malware scan error: $($_.Exception.Message)" } }
$FixBrowsers = { try { Invoke-BrowserReset } catch { Add-FixEntry WARN "Browser reset error: $($_.Exception.Message)" } }
$FixApps     = { try { Show-AppInstaller } catch { Add-FixEntry WARN "App install error: $($_.Exception.Message)" } }
$FixUpdate   = { try { Invoke-UpdateEverything } catch { Add-FixEntry WARN "Update error: $($_.Exception.Message)" } }
$FixBrand      = { try { Show-SupportInfoTool } catch { Add-FixEntry WARN "Electronic Fix in Windows error: $($_.Exception.Message)" } }
$FixToolUpdate = { try { Invoke-ToolUpdateCheck $true } catch { Set-Status "Update check failed: $($_.Exception.Message)" } }
$FixSafeAll  = { try { Invoke-FixAllSafe } catch { Add-FixEntry WARN "Fix all error: $($_.Exception.Message)" } }
$FixDrivers  = { try { Show-WuInstaller 'Driver' } catch { $form.Cursor = [System.Windows.Forms.Cursors]::Default; Add-FixEntry WARN "Driver finder error: $($_.Exception.Message)" } }
$FixWinUpd   = { try { Show-WuInstaller 'Software' } catch { $form.Cursor = [System.Windows.Forms.Cursors]::Default; Add-FixEntry WARN "Windows Update error: $($_.Exception.Message)" } }
$FixRepairs  = { try { Show-RepairsToolkit } catch { $form.Cursor = [System.Windows.Forms.Cursors]::Default; Add-FixEntry WARN "Repairs error: $($_.Exception.Message)" } }
$FixDrive    = { try { Show-DriveRepair } catch { $form.Cursor = [System.Windows.Forms.Cursors]::Default; Add-FixEntry WARN "Drive repair error: $($_.Exception.Message)" } }
$FixBsod     = { try { Show-BsodExplainer } catch {} }
$FixNetTrouble = { try { Invoke-NetTroubleshooter } catch { Add-FixEntry WARN "Network troubleshooter error: $($_.Exception.Message)" } }
$FixPersist    = { try { Show-PersistenceCleanup } catch { $form.Cursor = [System.Windows.Forms.Cursors]::Default; Add-FixEntry WARN "Hiding places error: $($_.Exception.Message)" } }
$FixExt        = { try { Show-ExtensionRemover } catch { Add-FixEntry WARN "Extension remover error: $($_.Exception.Message)" } }
$FixResetWin   = { try { Show-ResetHelper } catch { Add-FixEntry WARN "Reset helper error: $($_.Exception.Message)" } }
$FixSettings = { Start-Process notepad.exe -ArgumentList ('"' + $script:SettingsPath + '"') -Wait; Read-Settings; Set-Status 'Settings reloaded.' }

$FixPower = {
    Invoke-Fix 'Power plan' '' {
        powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'powercfg could not switch plans' }
        'set to Balanced'
    }
}

$FixDns = {
    Invoke-Fix 'Flush DNS' '' { ipconfig /flushdns | Out-Null; 'DNS cache cleared' }
}

$FixNetwork = {
    Invoke-Fix 'Reset network' "Reset Winsock and TCP/IP?`r`n`r`nAny STATIC IP settings will be lost and the PC must restart afterward. Wi-Fi passwords are kept." {
        netsh winsock reset | Out-Null
        netsh int ip reset | Out-Null
        ipconfig /flushdns | Out-Null
        'Winsock + TCP/IP reset (restart required)'
    }
}

$FixWindowsUpdate = {
    Invoke-Fix 'Fix Windows Update' "Reset Windows Update?`r`n`r`nStops the update services, renames the SoftwareDistribution folder and restarts the services. Update history will look empty afterward - that is normal." {
        $svcs = 'wuauserv', 'bits', 'cryptsvc'
        foreach ($s in $svcs) { Stop-Service $s -Force -ErrorAction SilentlyContinue }
        $sd = "$env:SystemRoot\SoftwareDistribution"
        $bak = "$sd.bak"
        if (Test-Path $bak) { Remove-Item $bak -Recurse -Force -ErrorAction SilentlyContinue }
        if (Test-Path $sd) { Rename-Item $sd 'SoftwareDistribution.bak' -Force -ErrorAction Stop }
        foreach ($s in $svcs) { Start-Service $s -ErrorAction SilentlyContinue }
        'update components reset - run Windows Update again'
    }
}

$FixSfc = {
    Invoke-Fix 'System file repair' "Run DISM + SFC in a separate window?`r`n`r`nTakes 15-30 minutes. You can keep using this tool. Leave the black window open until it finishes." {
        Start-Process cmd.exe -ArgumentList '/k title Electronic Fix - System File Repair & DISM /Online /Cleanup-Image /RestoreHealth & sfc /scannow & echo. & echo FINISHED - you can close this window.'
        'DISM + SFC started in a separate window'
    }
}

$FixMemTest = {
    Invoke-Fix 'Memory test' "Open Windows Memory Diagnostic?`r`n`r`nChoose 'Restart now and check for problems'. It takes 15+ minutes. Save the report first! The result shows in the Performance check next time." {
        Start-Process mdsched.exe
        'Windows Memory Diagnostic opened'
    }
}

# ================================================================== REPORTS
function Get-CustomerSectionName([string]$s) {
    switch -Wildcard ($s) {
        'System Information*'  { return 'Computer details' }
        'Performance*'         { return 'Speed & performance' }
        'Speed Score*'         { return 'Speed' }
        'Temperatures*'        { return 'Temperatures' }
        'Drivers*'             { return 'Drivers' }
        'Network*'             { return 'Internet & Wi-Fi' }
        'Storage*'             { return 'Hard drive / SSD' }
        'Junk*'                { return 'Junk files' }
        'Bloatware*'           { return 'Unwanted & risky programs' }
        'Battery*'             { return 'Battery' }
        'Windows & Security*'  { return 'Windows & security' }
        'Windows 11*'          { return 'Windows 11 upgrade' }
        'BitLocker*'           { return 'Drive encryption' }
        'Crash*'               { return 'Crashes & stability' }
        default                { return $s }
    }
}

function Save-Reports {
    $folder = Get-ReportFolder
    $base = 'EF-Checkup-' + (Get-TicketKey)
    if ((Get-TicketKey) -ne $env:COMPUTERNAME) { $base += "-$env:COMPUTERNAME" }
    $base += '-' + (Get-Date -Format 'yyyy-MM-dd_HHmm')
    $enc = { param($t) [System.Net.WebUtility]::HtmlEncode([string]$t) }
    $dateText = Get-Date -Format 'MMMM d, yyyy h:mm tt'
    $ticket = $ticketBox.Text.Trim()
    if (-not $script:Model) {
        $cs = Get-CimInstance Win32_ComputerSystem
        $script:Model = ("{0} {1}" -f $cs.Manufacturer, $cs.Model).Trim()
    }

    $custRow = ''
    if ($script:CustomerName) { $custRow = "<tr><td><b>Customer</b></td><td>$(& $enc $script:CustomerName)</td></tr>" }
    $sugList = @(Get-Suggestions)
    $css = @'
body{font-family:Segoe UI,Arial,sans-serif;margin:0;color:#222}
header{background:#cc0000;color:#fff;padding:18px 28px}
header h1{margin:0;font-size:28px;letter-spacing:1px}header p{margin:2px 0 0;font-size:16px}
main{padding:10px 28px 30px;max-width:900px}
h2{color:#cc0000;border-bottom:2px solid #eee;padding-bottom:4px;margin-top:26px;font-size:18px}
.r{padding:3px 0;font-family:Consolas,monospace;white-space:pre-wrap}
.r b{display:inline-block;width:52px}
.pass b,.good{color:#008000}.warn b,.attn{color:#cd6e00}.fail b,.bad{color:#c80000}.info b{color:#888}.fix b{color:#005ac8}
.meta td{padding:2px 14px 2px 0}
.overall{padding:14px 18px;border-radius:8px;font-size:20px;font-weight:bold;margin:16px 0;color:#fff}
.sec{display:flex;justify-content:space-between;border-bottom:1px solid #eee;padding:8px 0;font-size:15px}
.sec span:last-child{font-weight:bold}
ul{margin:4px 0 8px 18px;padding:0}li{margin:2px 0}
table.ba{border-collapse:collapse;width:100%}table.ba td,table.ba th{border-bottom:1px solid #eee;padding:6px;text-align:left}
footer{margin-top:30px;padding-top:12px;border-top:2px solid #cc0000;color:#555;font-size:13px}
header.logo{background:#fff;color:#222;border-bottom:8px solid #cc0000;display:flex;align-items:center;justify-content:space-between;gap:16px;padding:14px 28px}
header.logo img{height:64px}header.logo p{margin:0;font-size:20px;color:#cc0000;font-weight:600;text-align:right}
@media print{header,.overall,footer{-webkit-print-color-adjust:exact;print-color-adjust:exact}}
'@
    $makeHeader = {
        param($subtitle)
        if ($script:LogoBase64) {
            "<header class='logo'><img src='data:image/png;base64,$($script:LogoBase64)' alt='Electronic Fix'><p>$subtitle</p></header>"
        } else {
            "<header><h1>ELECTRONIC FIX</h1><p>$subtitle</p></header>"
        }
    }

    # ---------- technical report
    $sb = New-Object System.Text.StringBuilder
    foreach ($r in $script:Report) {
        if ($r.Section -eq 'Hardware Tests' -or $r.Section -eq 'Work Performed') { continue }
        if ($r.Status -eq 'HEAD') { [void]$sb.AppendLine("<h2>$(& $enc $r.Text)</h2>") }
        else { [void]$sb.AppendLine("<div class='r $($r.Status.ToLower())'><b>$($r.Status)</b>$(& $enc $r.Text)</div>") }
    }
    if ($script:HwResults.Count -gt 0) {
        [void]$sb.AppendLine('<h2>Hardware Tests</h2>')
        foreach ($h in $script:HwResults) { [void]$sb.AppendLine("<div class='r $($h.Status.ToLower())'><b>$($h.Status)</b>$(& $enc $h.Text)</div>") }
    }
    if ($script:FixLog.Count -gt 0) {
        [void]$sb.AppendLine('<h2>Work Performed</h2>')
        foreach ($x in $script:FixLog) { [void]$sb.AppendLine("<div class='r $($x.Status.ToLower())'><b>$($x.Status)</b>$(& $enc $x.Text)</div>") }
    }
    if ($sugList.Count -gt 0) {
        [void]$sb.AppendLine('<h2>Recommended Repairs / Upgrades</h2>')
        foreach ($sg in $sugList) {
            $pr = ''; if ($sg.Price) { $pr = " - $($sg.Price)" }
            [void]$sb.AppendLine("<div class='r info'><b>REC</b>$(& $enc ($sg.Item + $pr + '  (' + $sg.Why + ')'))</div>")
        }
    }
    $tech = "<!DOCTYPE html><html><head><meta charset='utf-8'><title>$base</title><style>$css</style></head><body>" +
            (& $makeHeader 'PC Checkup - Technician Report') + "<main>" +
            "<table class='meta'>$custRow<tr><td><b>Computer</b></td><td>$(& $enc $script:Model) ($env:COMPUTERNAME)</td></tr><tr><td><b>Date</b></td><td>$dateText</td></tr></table>" +
            $sb.ToString() + "<footer>Electronic Fix  |  $ShopFooter</footer></main></body></html>"
    $techPath = Join-Path $folder "$base-TECH.html"
    Set-Content -LiteralPath $techPath -Value $tech -Encoding UTF8

    # ---------- customer summary
    $sections = [ordered]@{}
    foreach ($r in $script:Report) {
        if ($r.Section -eq 'Hardware Tests' -or $r.Section -eq 'Work Performed' -or $r.Section -eq 'Before & After') { continue }
        if ($r.Section -like 'Electronic Fix PC Checkup*' -or $r.Section -eq 'Summary' -or -not $r.Section) { continue }
        if ($r.Status -eq 'HEAD') { if (-not $sections.Contains($r.Section)) { $sections[$r.Section] = New-Object System.Collections.ArrayList }; continue }
        if ($r.Status -eq 'WARN' -or $r.Status -eq 'FAIL') { [void]$sections[$r.Section].Add($r) }
    }
    $allFails = @($script:Report | Where-Object { $_.Status -eq 'FAIL' -and $_.Section -ne 'Before & After' }).Count + @($script:HwResults | Where-Object { $_.Status -eq 'FAIL' }).Count
    $allWarns = @($script:Report | Where-Object { $_.Status -eq 'WARN' -and $_.Section -ne 'Before & After' }).Count
    if ($allFails -gt 0)     { $overall = 'Problems found - see details below'; $ocolor = '#c80000' }
    elseif ($allWarns -gt 0) { $overall = 'Good, with a few things to look at'; $ocolor = '#cd6e00' }
    else                     { $overall = 'Healthy - everything checked out'; $ocolor = '#008000' }
    if ($script:Report.Count -gt 0) { $script:HealthScore = Get-HealthScore }
    if ($null -ne $script:HealthScore) {
        $overall = "Health score $($script:HealthScore)/100 ($(Get-HealthWord $script:HealthScore)) &nbsp;-&nbsp; $overall"
        $custRow += "<tr><td><b>Health score</b></td><td>$($script:HealthScore) / 100</td></tr>"
    }

    $cb = New-Object System.Text.StringBuilder
    if ($sections.Count -gt 0) {
        [void]$cb.AppendLine('<h2>What we checked</h2>')
        foreach ($k in $sections.Keys) {
            $issues = $sections[$k]
            $hasFail = @($issues | Where-Object { $_.Status -eq 'FAIL' }).Count -gt 0
            if ($hasFail) { $word = "<span class='bad'>Problem</span>" }
            elseif ($issues.Count -gt 0) { $word = "<span class='attn'>Needs attention</span>" }
            else { $word = "<span class='good'>Good</span>" }
            [void]$cb.AppendLine("<div class='sec'><span>$(& $enc (Get-CustomerSectionName $k))</span>$word</div>")
            if ($issues.Count -gt 0) {
                [void]$cb.AppendLine('<ul>')
                foreach ($i in $issues) { [void]$cb.AppendLine("<li>$(& $enc ($i.Text.Trim()))</li>") }
                [void]$cb.AppendLine('</ul>')
            }
        }
    }
    if ($script:HwResults.Count -gt 0) {
        [void]$cb.AppendLine('<h2>Hardware tests</h2>')
        foreach ($h in $script:HwResults) {
            if ($h.Status -eq 'PASS') { $w = "<span class='good'>Passed</span>" } else { $w = "<span class='bad'>Failed</span>" }
            $label = $h.Name
            if ($h.Status -ne 'PASS') { $label = $h.Text }
            [void]$cb.AppendLine("<div class='sec'><span>$(& $enc $label)</span>$w</div>")
        }
    }
    $wins = @(Get-SpeedHighlights)
    if ($wins.Count -gt 0) {
        [void]$cb.AppendLine("<div class='overall' style='background:#1e9e5a'>" + (($wins | ForEach-Object { & $enc $_ }) -join '<br>') + '</div>')
    }
    if ($script:Compare.Count -gt 0) {
        [void]$cb.AppendLine('<h2>Before &amp; after our work</h2><table class="ba"><tr><th></th><th>Before</th><th>After</th><th></th></tr>')
        foreach ($c in $script:Compare) {
            $cls = 'info'; if ($c.Result -eq 'Better') { $cls = 'good' } elseif ($c.Result -eq 'Worse') { $cls = 'attn' }
            [void]$cb.AppendLine("<tr><td>$(& $enc $c.Name)</td><td>$($c.Before)</td><td>$($c.After)</td><td class='$cls'>$($c.Result)</td></tr>")
        }
        [void]$cb.AppendLine('</table>')
    }
    $fixesDone = @($script:FixLog | Where-Object { $_.Status -eq 'FIX' })
    if ($fixesDone.Count -gt 0) {
        [void]$cb.AppendLine('<h2>Work performed</h2><ul>')
        foreach ($x in $fixesDone) { [void]$cb.AppendLine("<li>$(& $enc $x.Text)</li>") }
        [void]$cb.AppendLine('</ul>')
    }
    if ($sugList.Count -gt 0 -and $script:Settings.ShowRecommendationsOnCustomerReport) {
        [void]$cb.AppendLine('<h2>Our recommendations</h2><table class="ba"><tr><th>Recommended</th><th>Why</th><th>Price</th></tr>')
        foreach ($sg in $sugList) { [void]$cb.AppendLine("<tr><td>$(& $enc $sg.Item)</td><td>$(& $enc $sg.Why)</td><td>$(& $enc $sg.Price)</td></tr>") }
        [void]$cb.AppendLine('</table>')
    }
    $cust = "<!DOCTYPE html><html><head><meta charset='utf-8'><title>$base</title><style>$css</style></head><body>" +
            (& $makeHeader 'Computer Health Report') + "<main>" +
            "<table class='meta'>$custRow<tr><td><b>Computer</b></td><td>$(& $enc $script:Model)</td></tr><tr><td><b>Date</b></td><td>$dateText</td></tr></table>" +
            "<div class='overall' style='background:$ocolor'>$overall</div>" + $cb.ToString() +
            "<footer><b>Thank you for choosing Electronic Fix!</b> Questions about this report? Just give us a call.<br>$ShopFooter</footer>" +
            "</main></body></html>"
    $custPath = Join-Path $folder "$base-CUSTOMER.html"
    Set-Content -LiteralPath $custPath -Value $cust -Encoding UTF8

    if ($script:BatteryReportHtml) {
        Set-Content -LiteralPath (Join-Path $folder "$base-BATTERY.html") -Value $script:BatteryReportHtml -Encoding UTF8
    }
    Save-ServiceRecord
    Set-Status "Saved 2 reports to $folder"
    Start-Process $custPath
}

# ================================================================== SPEED SCORE (v10)
function Invoke-CpuBench([int]$Threads, [int]$Ms) {
    [EFBench]::Start($Threads, $Ms)
    while (-not [EFBench]::IsDone) { Start-Sleep -Milliseconds 100; [System.Windows.Forms.Application]::DoEvents() }
    return [int][math]::Round([EFBench]::OpsPerSecond / 100000)
}

# Windows logs how long each start-up took (until the desktop is ready and settled)
function Get-StartupTime {
    try { $ev = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 1 -ErrorAction Stop }
    catch { return $null }
    try {
        $x = [xml]$ev.ToXml()
        $bt = ($x.Event.EventData.Data | Where-Object { $_.Name -eq 'BootTime' } | Select-Object -First 1).'#text'
        if (-not $bt) { return $null }
        $boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
        return [pscustomobject]@{ Seconds = [int][math]::Round([double]$bt / 1000); When = $ev.TimeCreated; Fresh = ($ev.TimeCreated -gt $boot) }
    } catch { return $null }
}

function Get-SpeedWord([int]$Score) {
    if ($Score -ge 90) { return 'Fast' }
    if ($Score -ge 60) { return 'OK' }
    return 'Slow'
}

function Test-SpeedScore {
    Write-Result HEAD 'Speed Score'
    Set-Status 'Speed score: processor, one core (3 sec)...'
    $single = Invoke-CpuBench 1 3000
    $cores = [Environment]::ProcessorCount
    Set-Status "Speed score: processor, all $cores threads (3 sec)..."
    $multi = Invoke-CpuBench $cores 3000

    $seq = $null; $rnd = $null
    $winsat = Join-Path $env:SystemRoot 'System32\winsat.exe'
    $letter = $env:SystemDrive.TrimEnd(':')
    if (Test-Path $winsat) {
        Set-Status 'Speed score: drive, reading large files...'
        $r = Invoke-Hidden $winsat "disk -drive $letter -seq -read"
        if ($r.Output -match '([\d\.]+)\s+MB/s') { $seq = [math]::Round([double]$matches[1]) }
        Set-Status 'Speed score: drive, reading small files...'
        $r = Invoke-Hidden $winsat "disk -drive $letter -ran -read"
        if ($r.Output -match '([\d\.]+)\s+MB/s') { $rnd = [math]::Round([double]$matches[1], 1) }
    }

    # Score: 100 = a typical modern laptop with an SSD
    $parts = @(@($single, 1500, 0.30), @($multi, 6000, 0.20))
    if ($null -ne $seq) { $parts += , @($seq, 500, 0.20) }
    if ($null -ne $rnd) { $parts += , @($rnd, 40, 0.30) }
    $sum = 0.0; $wsum = 0.0
    foreach ($p in $parts) {
        $ratio = [math]::Min(5.0, [math]::Max(0.02, [double]$p[0] / [double]$p[1]))
        $sum += $p[2] * [math]::Log($ratio); $wsum += $p[2]
    }
    $score = [int][math]::Round(100 * [math]::Exp($sum / $wsum))

    Write-Result INFO "Processor: $single (one core), $multi (all $cores threads)"
    if ($null -ne $seq) { Write-Result INFO "Drive: $seq MB/s large files, $rnd MB/s small files" }
    else { Write-Result INFO 'Drive speed: not measured (Windows speed tool missing)' }
    $word = Get-SpeedWord $score
    if ($score -ge 60) { Write-Result PASS "Speed score: $score ($word - 100 is a typical modern laptop with an SSD)" }
    else { Write-Result WARN "Speed score: $score ($word - 100 is a typical modern laptop with an SSD)" }
    if ($null -ne $rnd -and $rnd -lt 5) {
        Write-Result WARN 'Small-file speed is very low - this is a hard drive, not an SSD. An SSD upgrade makes it 3-5x faster.'
        $script:Facts['HDD'] = $true
    }

    Set-Metric 'Speed score' $score 'higher'
    Set-Metric 'Processor score (one core)' $single 'higher'
    Set-Metric 'Processor score (all cores)' $multi 'higher'
    if ($null -ne $seq) { Set-Metric 'Disk read speed (MB/s)' $seq 'higher'; $script:Facts['SeqRead'] = $seq }
    if ($null -ne $rnd) { Set-Metric 'Small-file speed (MB/s)' $rnd 'higher' }

    $st = Get-StartupTime
    if (-not $st) {
        Write-Result INFO 'Startup time: Windows has not recorded one yet'
    } elseif (-not $st.Fresh -and $rbOut.Checked) {
        Write-Result WARN "Startup time: not measured since the last restart (last: $($st.Seconds) s). Restart, wait 2 minutes, then re-check for a fresh before / after."
    } else {
        $txt = "Startup time: $($st.Seconds) seconds"
        if (-not $st.Fresh) { $txt += " (measured $($st.When.ToString('MMM d')))" }
        if ($st.Seconds -gt 90) { Write-Result WARN "$txt - slow (a healthy PC with an SSD starts in 20-40 seconds)" }
        elseif ($st.Seconds -gt 50) { Write-Result INFO "$txt - a little slow" }
        else { Write-Result PASS $txt }
        Set-Metric 'Startup time (seconds)' $st.Seconds 'lower'
    }
}

# Plain-English speed wins for the customer report and notes
function Get-SpeedHighlights {
    $out = @()
    $boot = $script:Compare | Where-Object { $_.Name -eq 'Startup time (seconds)' } | Select-Object -First 1
    if ($boot -and $boot.After -gt 0 -and $boot.After -lt $boot.Before) {
        $ratio = $boot.Before / $boot.After
        if ($ratio -ge 1.3) { $out += ('Starts up {0:0.0}x faster ({1} seconds -> {2} seconds)' -f $ratio, $boot.Before, $boot.After) }
        else { $out += ('Starts up {0} seconds faster ({1} -> {2} seconds)' -f ($boot.Before - $boot.After), $boot.Before, $boot.After) }
    }
    $sc = $script:Compare | Where-Object { $_.Name -eq 'Speed score' } | Select-Object -First 1
    if ($sc -and $sc.Before -gt 0 -and $sc.After -gt $sc.Before) {
        $pct = [math]::Round(($sc.After - $sc.Before) * 100 / $sc.Before)
        if ($pct -ge 3) { $out += ('Speed score up {0}% ({1} -> {2})' -f $pct, $sc.Before, $sc.After) }
    }
    return $out
}

# ================================================================== BEFORE-REINSTALL RESCUE (v10)
function ConvertFrom-DigitalProductId([byte[]]$Id) {
    if (-not $Id -or $Id.Length -lt 67) { return $null }
    $k = [byte[]]$Id[52..66]
    $isWin8 = [int]([math]::Floor($k[14] / 6)) -band 1
    $k[14] = [byte](($k[14] -band 0xF7) -bor (($isWin8 -band 2) * 4))
    $chars = 'BCDFGHJKMPQRTVWXY2346789'
    $out = ''
    $last = 0
    for ($j = 24; $j -ge 0; $j--) {
        $cur = 0
        for ($y = 14; $y -ge 0; $y--) {
            $cur = $cur * 256 + $k[$y]
            $k[$y] = [byte][math]::Floor($cur / 24)
            $cur = $cur % 24
        }
        $out = $chars[$cur] + $out
        $last = $cur
    }
    if ($isWin8 -eq 1) { $s = $out.Substring(1); $out = $s.Substring(0, $last) + 'N' + $s.Substring($last) }
    return (($out -split '(.{5})' | Where-Object { $_ }) -join '-')
}

function Get-RescueData([switch]$Drivers, [string]$Folder) {
    $d = [ordered]@{}
    $enc = { param($t) [System.Net.WebUtility]::HtmlEncode([string]$t) }

    Set-Status 'Rescue: computer details...'
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue
    $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    $spec = @(
        @('Computer', "$($cs.Manufacturer) $($cs.Model)"), @('Serial number', $bios.SerialNumber), @('Computer name', $env:COMPUTERNAME),
        @('Processor', $cpu.Name), @('Memory', ('{0:N0} GB' -f ($cs.TotalPhysicalMemory / 1GB))),
        @('Windows', "$($os.Caption) $($cv.DisplayVersion) (build $($os.BuildNumber))"), @('Installed on', $os.InstallDate.ToString('MMM d, yyyy')))
    foreach ($dk in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) { $spec += , @('Drive', ('{0} - {1:N0} GB {2}' -f $dk.FriendlyName, ($dk.Size / 1GB), $dk.MediaType)) }
    foreach ($g in @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)) { $spec += , @('Graphics', $g.Name) }
    $d['Computer'] = $spec

    Set-Status 'Rescue: Windows key and activation...'
    $win = @()
    $oem = (Get-CimInstance SoftwareLicensingService -ErrorAction SilentlyContinue).OA3xOriginalProductKey
    if ($oem) { $win += , @('Key stored in the BIOS', $oem) } else { $win += , @('Key stored in the BIOS', 'none') }
    $inst = $null
    try { $inst = ConvertFrom-DigitalProductId ([byte[]]$cv.DigitalProductId) } catch {}
    if ($inst) { $win += , @('Installed key', "$inst  (if this is a generic key, the PC uses a digital license)") }
    $lic = Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($lic) {
        $stTxt = switch ([int]$lic.LicenseStatus) { 1 { 'Activated' } 0 { 'NOT activated' } default { "status $($lic.LicenseStatus)" } }
        $chan = 'unknown'
        if ($lic.Description -match 'RETAIL') { $chan = 'Retail (key can move to another PC)' }
        elseif ($lic.Description -match 'OEM') { $chan = 'OEM (tied to this PC - reactivates by itself after a reinstall)' }
        elseif ($lic.Description -match 'VOLUME') { $chan = 'Volume / business' }
        $win += , @('Activation', $stTxt)
        $win += , @('License type', $chan)
        $win += , @('Edition to reinstall', $lic.Name -replace '^Windows\(R\),\s*', '')
    }
    $d['Windows key and activation'] = $win

    Set-Status 'Rescue: BitLocker recovery keys...'
    $bl = @()
    foreach ($v in @(Get-BitLockerVolume -ErrorAction SilentlyContinue)) {
        if ($v.VolumeStatus -eq 'FullyDecrypted') { $bl += , @($v.MountPoint, 'Not encrypted'); continue }
        $keys = @($v.KeyProtector | Where-Object { $_.KeyProtectorType -eq 'RecoveryPassword' })
        if ($keys.Count -eq 0) { $bl += , @($v.MountPoint, "Encrypted ($($v.ProtectionStatus)) - NO recovery key found on the PC. Check the customer's Microsoft account.") }
        foreach ($k in $keys) { $bl += , @($v.MountPoint, "Recovery key: $($k.RecoveryPassword)  (ID $($k.KeyProtectorId))") }
    }
    if ($bl.Count -eq 0) { $bl += , @('BitLocker', 'Not used, or could not be read') }
    $d['BitLocker'] = $bl

    Set-Status 'Rescue: user accounts...'
    $acc = @()
    $admins = @()
    try { $admins = @(Get-LocalGroupMember -SID 'S-1-5-32-544' -ErrorAction Stop | ForEach-Object { ($_.Name -split '\\')[-1] }) } catch {}
    $emails = @{}
    foreach ($ic in @(Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\IdentityStore\Cache' -ErrorAction SilentlyContinue)) {
        foreach ($sub in @(Get-ChildItem (Join-Path $ic.PSPath 'IdentityCache') -ErrorAction SilentlyContinue)) {
            $un = (Get-ItemProperty $sub.PSPath -ErrorAction SilentlyContinue).UserName
            if ($un -and $un -match '@') { $emails[$sub.PSChildName] = $un }
        }
    }
    foreach ($u in @(Get-LocalUser -ErrorAction SilentlyContinue | Where-Object { $_.Enabled })) {
        $kind = 'Local account'
        if ("$($u.PrincipalSource)" -eq 'MicrosoftAccount') { $kind = 'Microsoft account' }
        $mail = $emails["$($u.SID)"]; if ($mail) { $kind += " ($mail)" }
        if ($admins -contains $u.Name) { $kind += ' - administrator' }
        $acc += , @($u.Name, $kind)
    }
    $d['User accounts'] = $acc

    Set-Status 'Rescue: Microsoft Office...'
    $off = @()
    $c2r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
    if ($c2r) { $off += , @('Office installed', "$($c2r.ProductReleaseIds) - version $($c2r.VersionToReport)") }
    foreach ($idk in @(Get-ChildItem 'HKCU:\Software\Microsoft\Office\16.0\Common\Identity\Identities' -ErrorAction SilentlyContinue)) {
        $em = (Get-ItemProperty $idk.PSPath -ErrorAction SilentlyContinue).EmailAddress
        if ($em) { $off += , @('Signed in to Office as', $em) }
    }
    foreach ($ospp in @("$env:ProgramFiles\Microsoft Office\Office16\OSPP.VBS", "${env:ProgramFiles(x86)}\Microsoft Office\Office16\OSPP.VBS", "$env:ProgramFiles\Microsoft Office\Office15\OSPP.VBS", "${env:ProgramFiles(x86)}\Microsoft Office\Office15\OSPP.VBS")) {
        if (-not (Test-Path -LiteralPath $ospp)) { continue }
        $r = Invoke-Hidden 'cscript.exe' "//nologo `"$ospp`" /dstatus"
        $name = ''
        foreach ($ln in ($r.Output -split "`r?`n")) {
            if ($ln -match 'LICENSE NAME:\s*(.+)') { $name = $matches[1].Trim() }
            if ($ln -match 'Last 5 characters of installed product key:\s*(\S+)') { $off += , @('Office key (last 5)', "$($matches[1]) - $name") }
        }
        break
    }
    if ($off.Count -eq 0) { $off += , @('Office', 'Not found') }
    else { $off += , @('Note', 'Microsoft 365 comes back by signing in. Older Office needs its full key from the box, email or the customer''s Microsoft account.') }
    $d['Microsoft Office'] = $off

    Set-Status 'Rescue: Wi-Fi networks...'
    $wifi = @()
    $wf = Join-Path $Folder 'WiFi'
    New-Item -ItemType Directory -Path $wf -Force | Out-Null
    [void](Invoke-Hidden 'netsh.exe' ("wlan export profile key=clear folder=`"{0}`"" -f $wf))
    foreach ($x in @(Get-ChildItem -LiteralPath $wf -Filter *.xml -ErrorAction SilentlyContinue)) {
        try {
            $xml = [xml](Get-Content -LiteralPath $x.FullName -Raw)
            $nm = $xml.WLANProfile.name
            $pw = $xml.WLANProfile.MSM.security.sharedKey.keyMaterial
            if (-not $pw) { $pw = '(no password / work network)' }
            $wifi += , @($nm, $pw)
        } catch {}
    }
    if ($wifi.Count -eq 0) { $wifi += , @('Wi-Fi', 'No saved networks') }
    $d['Wi-Fi networks and passwords'] = $wifi

    Set-Status 'Rescue: printers and network...'
    $pr = @()
    $ports = @{}
    foreach ($pt in @(Get-PrinterPort -ErrorAction SilentlyContinue)) { if ($pt.PrinterHostAddress) { $ports[$pt.Name] = $pt.PrinterHostAddress } }
    $def = (Get-CimInstance Win32_Printer -Filter 'Default=TRUE' -ErrorAction SilentlyContinue).Name
    foreach ($p in @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'PDF|XPS|OneNote|Fax' })) {
        $where = $p.PortName; if ($ports[$p.PortName]) { $where = "network address $($ports[$p.PortName])" }
        $t = "$($p.DriverName) - $where"; if ($p.Name -eq $def) { $t += ' - DEFAULT' }
        $pr += , @($p.Name, $t)
    }
    if ($pr.Count -eq 0) { $pr += , @('Printers', 'None set up') }
    $d['Printers'] = $pr

    $net = @()
    foreach ($ifc in @(Get-NetIPInterface -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.Dhcp -eq 'Disabled' -and $_.InterfaceAlias -notmatch 'Loopback|vEthernet|VMware|VirtualBox' })) {
        $cfg = Get-NetIPConfiguration -InterfaceIndex $ifc.ifIndex -ErrorAction SilentlyContinue
        $ip = @($cfg.IPv4Address | ForEach-Object { "$($_.IPAddress)/$($_.PrefixLength)" }) -join ', '
        if ($ip) { $net += , @("$($ifc.InterfaceAlias) (fixed IP)", "IP $ip - gateway $($cfg.IPv4DefaultGateway.NextHop) - DNS $(@($cfg.DNSServer | Where-Object { $_.AddressFamily -eq 2 } | ForEach-Object { $_.ServerAddresses }) -join ', ')") }
    }
    foreach ($dns in @(Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.ServerAddresses.Count -gt 0 -and $_.InterfaceAlias -notmatch 'Loopback|vEthernet' })) {
        $ifc2 = Get-NetIPInterface -InterfaceIndex $dns.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        if ($ifc2 -and $ifc2.Dhcp -eq 'Enabled') {
            $static = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($ifc2.InterfaceGuid)" -ErrorAction SilentlyContinue).NameServer
            if ($static) { $net += , @("$($dns.InterfaceAlias) custom DNS", $static) }
        }
    }
    foreach ($m in @(Get-ChildItem 'HKCU:\Network' -ErrorAction SilentlyContinue)) {
        $net += , @("Mapped drive $($m.PSChildName.ToUpper()):", (Get-ItemProperty $m.PSPath).RemotePath)
    }
    if ($net.Count -eq 0) { $net += , @('Network', 'Automatic settings (nothing to write down)') }
    $d['Network settings'] = $net

    Set-Status 'Rescue: browsers...'
    $br = @()
    $prog = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\http\UserChoice' -ErrorAction SilentlyContinue).ProgId
    if ($prog) {
        $bn = switch -Wildcard ($prog) { 'MSEdge*' { 'Microsoft Edge' } 'Chrome*' { 'Google Chrome' } 'Firefox*' { 'Firefox' } 'Brave*' { 'Brave' } 'Opera*' { 'Opera' } default { $prog } }
        $br += , @('Default browser', $bn)
    }
    foreach ($up in Get-UserProfiles) {
        foreach ($b in @(@('Chrome', 'AppData\Local\Google\Chrome\User Data'), @('Edge', 'AppData\Local\Microsoft\Edge\User Data'), @('Brave', 'AppData\Local\BraveSoftware\Brave-Browser\User Data'))) {
            $ls = Join-Path $up.FullName (Join-Path $b[1] 'Local State')
            if (-not (Test-Path -LiteralPath $ls)) { continue }
            try {
                $j = Get-Content -LiteralPath $ls -Raw -ErrorAction Stop | ConvertFrom-Json
                foreach ($pp in $j.profile.info_cache.PSObject.Properties) {
                    $who = $pp.Value.user_name; if (-not $who) { $who = 'not signed in (bookmarks are NOT synced)' } else { $who = "signed in as $who (bookmarks and passwords come back by signing in)" }
                    $br += , @("$($b[0]) - $($up.Name) - $($pp.Value.name)", $who)
                }
            } catch {}
        }
    }
    $d['Browsers'] = $br

    Set-Status 'Rescue: installed programs...'
    $apps = @(Get-InstalledApps | Sort-Object DisplayName)
    $d['Installed programs'] = @($apps | ForEach-Object { , @([string]$_.DisplayName, ("{0} {1}" -f $_.Publisher, $_.DisplayVersion).Trim()) })
    $wg = Get-Winget
    if ($wg) {
        Set-Status 'Rescue: saving the app list for reinstalling...'
        [void](Invoke-Hidden $wg ("export -o `"{0}`" --accept-source-agreements" -f (Join-Path $Folder 'apps-winget.json')))
    }

    Set-Status 'Rescue: desktop picture...'
    try {
        $shell = New-Object -ComObject Shell.Application
        $shell.MinimizeAll()
        Start-Sleep -Milliseconds 1500
        $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
        $bmp = New-Object System.Drawing.Bitmap($scr.Width, $scr.Height)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($scr.Location, [System.Drawing.Point]::Empty, $scr.Size)
        $bmp.Save((Join-Path $Folder 'Desktop.png'), [System.Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose(); $bmp.Dispose()
        $shell.UndoMinimizeALL()
        $form.Activate()
    } catch {}
    $desk = @()
    foreach ($up in Get-UserProfiles) {
        $dp = Join-Path $up.FullName 'Desktop'
        $names = @(Get-ChildItem -LiteralPath $dp -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' } | ForEach-Object { $_.Name })
        if ($names.Count -gt 0) { $desk += , @("$($up.Name) desktop ($($names.Count) items)", (Join-Short $names 40)) }
    }
    $d['Desktop'] = $desk

    if ($Drivers) {
        Set-Status 'Rescue: saving drivers (a few minutes)...'
        $dd = Join-Path $Folder 'Drivers'
        New-Item -ItemType Directory -Path $dd -Force | Out-Null
        $p = Start-Process pnputil.exe -ArgumentList "/export-driver * `"$dd`"" -WindowStyle Hidden -PassThru
        Wait-Process2 $p 'Rescue: saving drivers...'
        $d['Drivers'] = @(, @('Saved', "$((Get-ChildItem -LiteralPath $dd -Directory -ErrorAction SilentlyContinue).Count) drivers in the Drivers folder - point Device Manager here after reinstalling"))
    }
    return $d
}

function Show-RescueSheet {
    $items = @(
        [pscustomobject]@{ Text = 'Windows key, activation, BitLocker keys, accounts, Office'; Detail = 'Always included'; Checked = $true }
        [pscustomobject]@{ Text = 'Wi-Fi passwords, printers, network settings, browsers'; Detail = 'Always included'; Checked = $true }
        [pscustomobject]@{ Text = 'Program list (and app list to reinstall them later)'; Detail = 'Always included'; Checked = $true }
        [pscustomobject]@{ Text = 'Picture of the desktop'; Detail = 'Windows minimize for 2 seconds'; Checked = $true }
        [pscustomobject]@{ Text = 'Drivers (for reinstalling without internet)'; Detail = 'A few minutes, 200 MB - 2 GB'; Checked = $false }
    )
    $sel = Show-Checklist -Title 'Before-reinstall rescue' -Columns 'What to save', 'Notes' -ApplyText 'Save rescue sheet' -Items $items `
        -Intro "Writes down everything you'd need to set this PC back up after a reset or reinstall. Customer files are NOT copied - use Back up customer data for those.`r`nSaved to the USB drive under Reports\Rescue. It contains passwords and keys - keep it private and delete it after the job."
    if ($null -eq $sel) { return }
    $root = Join-Path (Get-ReportFolder) 'Rescue'
    $folder = Join-Path $root ("{0} {1}" -f (Get-TicketKey), (Get-Date -Format 'yyyy-MM-dd HHmm'))
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    $data = Get-RescueData -Drivers:([bool]$sel[4]) -Folder $folder
    if (-not $sel[3]) { Remove-Item -LiteralPath (Join-Path $folder 'Desktop.png') -Force -ErrorAction SilentlyContinue }
    $enc = { param($t) [System.Net.WebUtility]::HtmlEncode([string]$t) }
    $i = Get-ShopInfo
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("<!DOCTYPE html><html><head><meta charset='utf-8'><title>Rescue sheet - $(& $enc $env:COMPUTERNAME)</title><style>")
    [void]$sb.Append("body{font-family:Segoe UI,Arial,sans-serif;color:#22262b;max-width:900px;margin:24px auto;padding:0 16px}h1{color:#cc0000;margin-bottom:2px}")
    [void]$sb.Append(".sub{color:#6e747b;margin-bottom:18px}.warn{background:#fdf1f1;border-left:4px solid #cc0000;padding:10px 14px;margin:14px 0}")
    [void]$sb.Append("h2{font-size:16px;margin:22px 0 6px;border-bottom:2px solid #eee;padding-bottom:4px}table{border-collapse:collapse;width:100%}")
    [void]$sb.Append("td{padding:5px 8px;border-bottom:1px solid #f0f0f0;vertical-align:top;font-size:13px}td:first-child{width:34%;color:#5b6168}")
    [void]$sb.Append("td.v{font-family:Consolas,monospace}img{max-width:100%;border:1px solid #ddd;margin-top:8px}@media print{.warn{break-inside:avoid}}</style></head><body>")
    [void]$sb.Append("<h1>$(& $enc $i.Name) - Before-reinstall rescue sheet</h1><div class='sub'>$(& $enc $env:COMPUTERNAME) - $(Get-Date -Format 'MMM d, yyyy h:mm tt')</div>")
    [void]$sb.Append("<div class='warn'><b>Private:</b> this sheet has Wi-Fi passwords, product keys and BitLocker recovery keys. Keep it with the job and delete it when the customer has their PC back.</div>")
    foreach ($sec in $data.Keys) {
        [void]$sb.Append("<h2>$(& $enc $sec)</h2><table>")
        foreach ($row in @($data[$sec])) {
            $cls = ''; if ($sec -match 'key|BitLocker|Wi-Fi') { $cls = " class='v'" }
            [void]$sb.Append("<tr><td>$(& $enc $row[0])</td><td$cls>$(& $enc $row[1])</td></tr>")
        }
        [void]$sb.Append('</table>')
    }
    if (Test-Path -LiteralPath (Join-Path $folder 'Desktop.png')) { [void]$sb.Append("<h2>Desktop before the reinstall</h2><img src='Desktop.png' alt='Desktop'>") }
    [void]$sb.Append("<h2>Putting it back</h2><table><tr><td>Wi-Fi and programs</td><td>Run PC Checkup on the reinstalled PC: Tools &gt; After reinstall: put things back, and pick this folder.</td></tr>")
    [void]$sb.Append("<tr><td>Printers, mapped drives, accounts</td><td>Set up by hand from this sheet.</td></tr></table></body></html>")
    $html = Join-Path $folder 'Rescue sheet.html'
    Set-Content -LiteralPath $html -Value $sb.ToString() -Encoding UTF8
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    $blNote = ''
    if (@($data['BitLocker'] | Where-Object { $_[1] -match 'NO recovery key' }).Count -gt 0) { $blNote = ' - WARNING: BitLocker is on but no recovery key was found' }
    Add-FixEntry INFO "Before-reinstall rescue sheet saved: $folder$blNote"
    Set-Status 'Rescue sheet saved.'
    Start-Process $html
}

function Show-RescueRestore {
    $fb = New-Object System.Windows.Forms.FolderBrowserDialog
    $fb.Description = 'Pick the rescue folder for this computer (Reports\Rescue\...)'
    $start = Join-Path (Get-ReportFolder) 'Rescue'
    if (Test-Path -LiteralPath $start) { $fb.SelectedPath = $start }
    if ($fb.ShowDialog() -ne 'OK') { return }
    $src = $fb.SelectedPath
    $wifiFiles = @(Get-ChildItem -LiteralPath (Join-Path $src 'WiFi') -Filter *.xml -ErrorAction SilentlyContinue)
    $pk = @()
    $wj = Join-Path $src 'apps-winget.json'
    if (Test-Path -LiteralPath $wj) {
        try {
            $j = Get-Content -LiteralPath $wj -Raw | ConvertFrom-Json
            foreach ($s in @($j.Sources)) { foreach ($p in @($s.Packages)) { if ($p.PackageIdentifier) { $pk += [string]$p.PackageIdentifier } } }
        } catch {}
    }
    if ($wifiFiles.Count -eq 0 -and $pk.Count -eq 0) { [void]$script:Ask.Show('That folder has no Wi-Fi networks or app list. Pick the folder that has "Rescue sheet.html" in it.', 'Put things back'); return }
    $skip = 'Microsoft\.(VCRedist|VCLibs|DotNet|WindowsAppRuntime|UI\.Xaml|Edge|EdgeWebView|AppInstaller|WindowsTerminal|DesktopAppInstaller)|^9N|^9W|^XP'
    $items = @()
    if ($wifiFiles.Count -gt 0) { $items += [pscustomobject]@{ Text = "Wi-Fi networks ($($wifiFiles.Count))"; Detail = (Join-Short @($wifiFiles | ForEach-Object { $_.BaseName -replace '^[^-]+-', '' }) 6); Checked = $true } }
    $installed = @(Get-InstalledApps | ForEach-Object { $_.DisplayName })
    foreach ($id in ($pk | Sort-Object -Unique)) {
        $items += [pscustomobject]@{ Text = $id; Detail = 'App'; Checked = ($id -notmatch $skip) }
    }
    $sel = Show-Checklist -Title 'After reinstall: put things back' -Columns 'What', 'Details' -ApplyText 'Put back selected' -Items $items `
        -Intro "Adds the saved Wi-Fi networks and reinstalls the ticked programs with Windows' app installer.`r`nWindows parts, runtimes and Store apps are unticked - they come back by themselves. Printers and accounts: see the rescue sheet."
    if ($null -eq $sel) { return }
    $n = 0; $okApps = @(); $badApps = @()
    if ($wifiFiles.Count -gt 0) {
        if ($sel[0]) {
            foreach ($x in $wifiFiles) { [void](Invoke-Hidden 'netsh.exe' ("wlan add profile filename=`"{0}`" user=all" -f $x.FullName)) }
            Add-FixEntry FIX "Wi-Fi networks put back: $($wifiFiles.Count)"
        }
        $n = 1
    }
    $todo = @()
    for ($k = $n; $k -lt $items.Count; $k++) { if ($sel[$k]) { $todo += $items[$k].Text } }
    if ($todo.Count -gt 0) {
        $wg = Get-Winget
        if (-not $wg) { [void]$script:Ask.Show("Windows' app installer (winget) isn't ready yet on this PC.`r`nUpdate 'App Installer' from the Microsoft Store, then try again.", 'Put things back'); return }
        if (-not (Assert-Online 'download the programs')) { return }
        Set-Status 'Refreshing the app catalogue...'
        [void](Invoke-Hidden $wg 'source update')
        $progress.Maximum = $todo.Count; $progress.Value = 0
        foreach ($id in $todo) {
            if ($script:CancelReq) { break }
            $res = Install-OneApp ([pscustomobject]@{ Id = $id; Name = $id }) $wg
            if ($res.Ok) { $okApps += $id } else { $badApps += "$id ($($res.Reason))" }
            $progress.Value = [math]::Min($progress.Maximum, $progress.Value + 1)
        }
        if ($okApps.Count -gt 0) { Add-FixEntry FIX ("Programs reinstalled - $($okApps.Count): " + (Join-Short $okApps 10)) }
        foreach ($b in $badApps) { Add-FixEntry WARN "Could not reinstall: $b" }
    }
    $sheet = Join-Path $src 'Rescue sheet.html'
    if (Test-Path -LiteralPath $sheet) { Start-Process $sheet }
    Set-Status "Put back: $($okApps.Count) programs, $($badApps.Count) failed. Printers and accounts are on the rescue sheet."
}

# ================================================================== OVERNIGHT MODE (v10)
$script:OvnDir = Join-Path $env:ProgramData 'ElectronicFix\Overnight'
$script:OvnState = Join-Path $script:OvnDir 'state.json'
$script:OvnTask = 'Electronic Fix Overnight'

# The overnight engine runs as a hidden Windows task (SYSTEM) at every start-up until it is done.
$script:OvernightEngine = @'
$ErrorActionPreference = 'Continue'
$dir = Join-Path $env:ProgramData 'ElectronicFix\Overnight'
$statePath = Join-Path $dir 'state.json'
$logPath = Join-Path $dir 'overnight-log.txt'
function Log([string]$m) { Add-Content -LiteralPath $logPath -Value ("{0:MMM d HH:mm:ss}  {1}" -f (Get-Date), $m) -Encoding UTF8 }
$mutex = New-Object System.Threading.Mutex($false, 'Global\ElectronicFixOvernight')
if (-not $mutex.WaitOne(0)) { exit }
if (-not (Test-Path -LiteralPath $statePath)) { exit }
$st = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
if ($st.Status -ne 'Running') { exit }
function Save-State { $st | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $statePath -Encoding UTF8 }
function Add-Result([string]$Status, [string]$Text) {
    $st.Results = @($st.Results) + @([pscustomobject]@{ Status = $Status; Text = $Text })
    Save-State; Log "$Status  $Text"
}
function Set-Current([string]$t) { $st.Current = $t; Save-State; Log $t }
function Restart-Now([string]$Why) {
    $st.Reboots = [int]$st.Reboots + 1
    Save-State
    Log "Restarting: $Why (restart $($st.Reboots))"
    & shutdown.exe /r /t 30 /c "Electronic Fix overnight mode: restarting to $Why" /d p:2:17
    exit
}
function Short([string[]]$n, [int]$max = 6) { if ($n.Count -le $max) { return ($n -join ', ') }; return (($n[0..($max - 1)] -join ', ') + " and $($n.Count - $max) more") }

Log "---- engine started (restart count $($st.Reboots))"
Start-Sleep -Seconds 60
for ($w = 0; $w -lt 30; $w++) {
    try { if ((New-Object System.Net.NetworkInformation.Ping).Send('1.1.1.1', 1500).Status -eq 'Success') { break } } catch {}
    Start-Sleep -Seconds 10
}

function Step-Updates {
    $round = [int]$st.UpdateRound + 1
    Set-Current "Windows updates - round $round"
    try {
        $session = New-Object -ComObject Microsoft.Update.Session
        $session.ClientApplicationID = 'Electronic Fix Overnight'
        $searcher = $session.CreateUpdateSearcher()
        $crit = "IsInstalled=0 and IsHidden=0 and Type='Software'"
        if ($st.Drivers) { $crit += " or IsInstalled=0 and IsHidden=0 and Type='Driver'" }
        $found = $searcher.Search($crit)
    } catch { Add-Result 'WARN' "Windows Update search failed: $($_.Exception.Message)"; return 'next' }
    $coll = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($u in $found.Updates) {
        if ($u.Title -match 'Preview|Feature update|Upgrade to Windows') { continue }
        if ($u.InstallationBehavior.CanRequestUserInput) { continue }
        if (-not $u.EulaAccepted) { try { $u.AcceptEula() } catch {} }
        [void]$coll.Add($u)
    }
    if ($coll.Count -eq 0) {
        if ($round -eq 1) { Add-Result 'INFO' 'Windows Update: already up to date' } else { Add-Result 'INFO' 'Windows Update: nothing left to install' }
        return 'next'
    }
    Set-Current "Windows updates - round ${round}: downloading $($coll.Count)"
    try { $dl = $session.CreateUpdateDownloader(); $dl.Updates = $coll; [void]$dl.Download() } catch { Log "Download error: $($_.Exception.Message)" }
    Set-Current "Windows updates - round ${round}: installing $($coll.Count)"
    $ok = @(); $bad = @(); $reboot = $false
    try {
        $inst = $session.CreateUpdateInstaller(); $inst.Updates = $coll
        $res = $inst.Install()
        for ($i = 0; $i -lt $coll.Count; $i++) {
            $code = $res.GetUpdateResult($i).ResultCode
            if ($code -eq 2 -or $code -eq 3) { $ok += $coll.Item($i).Title } else { $bad += $coll.Item($i).Title }
        }
        $reboot = [bool]$res.RebootRequired
    } catch { Add-Result 'WARN' "Windows Update install stopped: $($_.Exception.Message)" }
    if ($ok.Count -gt 0) { Add-Result 'FIX' ("Windows updates installed (round $round) - $($ok.Count): " + (Short $ok)) }
    foreach ($b in $bad) { Add-Result 'WARN' "Windows update failed: $b" }
    $st.UpdateRound = $round
    Save-State
    if ($round -ge 6) { Add-Result 'INFO' 'Windows Update: stopped after 6 rounds - check for more in the morning'; if ($reboot) { $st.Index = [int]$st.Index + 1; Restart-Now 'finish installing updates' }; return 'next' }
    if ($reboot) { Restart-Now 'finish installing updates' }
    if ($ok.Count -eq 0) { return 'next' }
    return 'again'
}

function Step-MemTest {
    if (-not $st.MemPending) {
        Set-Current 'Memory test - restarting into Windows Memory Diagnostic'
        $st.MemPending = $true; $st.MemStarted = (Get-Date).ToString('o'); Save-State
        $r = & bcdedit.exe /bootsequence '{memdiag}' 2>&1
        if ($LASTEXITCODE -ne 0) { $st.MemPending = $false; Add-Result 'WARN' "Memory test could not be scheduled: $r"; return 'next' }
        Restart-Now 'run the memory test'
    }
    Set-Current 'Memory test - reading the result'
    $since = [datetime]$st.MemStarted
    $ev = $null
    for ($t = 0; $t -lt 20 -and -not $ev; $t++) {
        $ev = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-MemoryDiagnostics-Results'; StartTime = $since } -MaxEvents 1 -ErrorAction SilentlyContinue
        if (-not $ev) { Start-Sleep -Seconds 30 }
    }
    $st.MemPending = $false
    if (-not $ev) { Add-Result 'INFO' 'Memory test ran - Windows shows the result after someone signs in; it appears in the Re-check (Performance)' }
    elseif ($ev.Message -match 'no errors') { Add-Result 'PASS' 'Memory test: no errors found' }
    else { Add-Result 'FAIL' 'Memory test: ERRORS FOUND - the RAM needs replacing' }
    return 'next'
}

function Step-Sfc {
    Set-Current 'System file repair - DISM (15-30 minutes)'
    $o1 = & dism.exe /Online /Cleanup-Image /RestoreHealth 2>&1 | Out-String
    $dismOk = ($LASTEXITCODE -eq 0)
    Set-Current 'System file repair - SFC'
    $tmp = Join-Path $dir 'sfc.txt'
    & cmd.exe /c "sfc /scannow > `"$tmp`"" | Out-Null
    $o2 = ''
    try { $o2 = [System.IO.File]::ReadAllText($tmp, [System.Text.Encoding]::Unicode) -replace "`0", '' } catch {}
    if ($o2 -match 'did not find any integrity violations') { Add-Result 'PASS' 'System files: no problems found' }
    elseif ($o2 -match 'successfully repaired') { Add-Result 'FIX' 'System file repair - damaged Windows files found and repaired' }
    elseif ($o2 -match 'unable to fix') { Add-Result 'WARN' 'System file repair - some damaged files could not be fixed (a Windows repair install may be needed)' }
    else { Add-Result 'INFO' 'System file repair ran (DISM + SFC)' }
    if (-not $dismOk) { Log "DISM output: $o1" }
    return 'next'
}

function Step-Chkdsk {
    if ($st.SpotfixDone) { Add-Result 'FIX' 'Drive check - errors fixed during the restart'; return 'next' }
    Set-Current 'Drive check (chkdsk scan)'
    $o = & chkdsk.exe "$($env:SystemDrive)" /scan 2>&1 | Out-String
    if ($o -match 'found no problems|no further action is required') { Add-Result 'PASS' 'Drive check: no file system errors'; return 'next' }
    if ($o -match 'spotfix|found problems|errors found|corruption') {
        Add-Result 'WARN' 'Drive check: file system errors found - fixing them with a restart'
        $null = & cmd.exe /c "echo Y| chkdsk $($env:SystemDrive) /spotfix" 2>&1
        $st.SpotfixDone = $true
        Restart-Now 'fix drive errors'
    }
    Add-Result 'INFO' 'Drive check ran'
    return 'next'
}

function Step-Defender {
    try { $mp = Get-MpComputerStatus -ErrorAction Stop } catch { $mp = $null }
    if (-not $mp -or -not $mp.AntivirusEnabled) { Add-Result 'WARN' 'Defender full scan skipped - Microsoft Defender is not the active antivirus'; return 'next' }
    Set-Current 'Defender - updating virus definitions'
    try { Update-MpSignature -ErrorAction Stop } catch { Log "Signature update: $($_.Exception.Message)" }
    $start = Get-Date
    Set-Current 'Defender full scan (1-3 hours)'
    try { Start-MpScan -ScanType FullScan -ErrorAction Stop } catch { Add-Result 'WARN' "Defender full scan stopped: $($_.Exception.Message)"; return 'next' }
    $hits = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { $_.InitialDetectionTime -ge $start })
    if ($hits.Count -eq 0) { Add-Result 'PASS' 'Defender full scan: no threats found' }
    else {
        try { Remove-MpThreat -ErrorAction SilentlyContinue } catch {}
        $names = @($hits | ForEach-Object { (Get-MpThreat -ThreatID $_.ThreatID -ErrorAction SilentlyContinue).ThreatName } | Where-Object { $_ } | Sort-Object -Unique)
        Add-Result 'FIX' ("Defender full scan - removed $($hits.Count) threat(s): " + (Short $names))
    }
    return 'next'
}

function Step-Finish {
    Set-Current 'Finishing'
    try {
        if ($null -ne $st.Power.Standby) { & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_SLEEP STANDBYIDLE $st.Power.Standby | Out-Null }
        if ($null -ne $st.Power.Hibernate) { & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_SLEEP HIBERNATEIDLE $st.Power.Hibernate | Out-Null }
        & powercfg.exe /setactive SCHEME_CURRENT | Out-Null
    } catch {}
    $st.Status = 'Done'; $st.Finished = (Get-Date).ToString('o'); $st.Current = 'Finished'
    Save-State
    $rows = foreach ($r in @($st.Results)) {
        $c = '#5b6168'; if ($r.Status -eq 'FIX' -or $r.Status -eq 'PASS') { $c = '#167a45' } elseif ($r.Status -eq 'WARN' -or $r.Status -eq 'FAIL') { $c = '#a86400' }
        "<tr><td style='color:$c;font-weight:600'>$($r.Status)</td><td>$([System.Net.WebUtility]::HtmlEncode([string]$r.Text))</td></tr>"
    }
    $html = "<!DOCTYPE html><html><head><meta charset='utf-8'><title>Overnight results</title><style>body{font-family:Segoe UI,Arial;max-width:900px;margin:24px auto;color:#22262b}h1{color:#cc0000}td{padding:6px 8px;border-bottom:1px solid #eee;vertical-align:top}</style></head><body>" +
            "<h1>Electronic Fix - overnight results</h1><p>$env:COMPUTERNAME - started $(([datetime]$st.Started).ToString('MMM d h:mm tt')), finished $((Get-Date).ToString('MMM d h:mm tt')), $($st.Reboots) restart(s)</p><table>$($rows -join '')</table>" +
            "<p>Open PC Checkup to add these to the report, then run the Re-check.</p></body></html>"
    $out = Join-Path $dir 'Overnight results.html'
    Set-Content -LiteralPath $out -Value $html -Encoding UTF8
    try { Copy-Item -LiteralPath $out -Destination (Join-Path $env:PUBLIC 'Desktop\Electronic Fix - overnight results.html') -Force } catch {}
    & schtasks.exe /Delete /TN 'Electronic Fix Overnight' /F | Out-Null
    Log '---- all done'
}

while ($true) {
    $st = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
    if ($st.Status -ne 'Running') { exit }
    $steps = @($st.Steps)
    if ([int]$st.Index -ge $steps.Count) { Step-Finish; break }
    $name = $steps[[int]$st.Index]
    $r = 'next'
    try {
        switch ($name) {
            'updates' { $r = Step-Updates }
            'memtest' { $r = Step-MemTest }
            'sfc'     { $r = Step-Sfc }
            'chkdsk'  { $r = Step-Chkdsk }
            'defender' { $r = Step-Defender }
        }
    } catch { Add-Result 'WARN' "$name step error: $($_.Exception.Message)" }
    if ([int]$st.Reboots -ge 12) { Add-Result 'WARN' 'Stopped restarting after 12 restarts'; $st.Index = $steps.Count; Save-State; continue }
    if ($r -ne 'again') { $st.Index = [int]$st.Index + 1; Save-State }
}
'@

function Get-OvernightState {
    if (-not (Test-Path -LiteralPath $script:OvnState)) { return $null }
    try { return (Get-Content -LiteralPath $script:OvnState -Raw | ConvertFrom-Json) } catch { return $null }
}
function Save-OvernightState($St) { $St | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $script:OvnState -Encoding UTF8 }

function Get-SleepValue([string]$Setting) {
    $o = (& powercfg.exe /q SCHEME_CURRENT SUB_SLEEP $Setting 2>$null) -join "`n"
    if ($o -match 'Current AC Power Setting Index:\s*0x([0-9a-fA-F]+)') { return [Convert]::ToInt32($matches[1], 16) }
    return $null
}

function Stop-Overnight([switch]$Quiet) {
    $st = Get-OvernightState
    & schtasks.exe /Delete /TN $script:OvnTask /F 2>$null | Out-Null
    & shutdown.exe /a 2>$null | Out-Null
    & bcdedit.exe /deletevalue '{bootmgr}' bootsequence 2>$null | Out-Null
    foreach ($p in @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like '*ef-overnight.ps1*' })) {
        try { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue } catch {}
    }
    if ($st) {
        try {
            if ($null -ne $st.Power.Standby) { & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_SLEEP STANDBYIDLE $st.Power.Standby | Out-Null }
            if ($null -ne $st.Power.Hibernate) { & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_SLEEP HIBERNATEIDLE $st.Power.Hibernate | Out-Null }
            & powercfg.exe /setactive SCHEME_CURRENT | Out-Null
        } catch {}
        if ($st.Status -eq 'Running') { $st.Status = 'Stopped'; $st.Current = 'Stopped by the technician'; Save-OvernightState $st }
    }
    if (-not $Quiet) { Set-Status 'Overnight mode stopped.' }
}

# Brings overnight results into this session's report (runs when the tool opens)
function Import-OvernightResults([switch]$AskRecheck) {
    $st = Get-OvernightState
    if (-not $st -or $st.Imported -or $st.Status -eq 'Running') { return $false }
    foreach ($r in @($st.Results)) {
        $s = switch ([string]$r.Status) { 'FIX' { 'FIX' } 'WARN' { 'WARN' } 'FAIL' { 'WARN' } default { 'INFO' } }
        Add-FixEntry $s ([string]$r.Text)
    }
    $label = 'Overnight mode finished'; if ($st.Status -eq 'Stopped') { $label = 'Overnight mode was stopped early' }
    Add-FixEntry INFO ("{0} - {1} restart(s)" -f $label, [int]$st.Reboots)
    $st.Imported = $true
    Save-OvernightState $st
    $html = Join-Path $script:OvnDir 'Overnight results.html'
    if (Test-Path -LiteralPath $html) {
        try { Copy-Item -LiteralPath $html -Destination (Join-Path (Get-ReportFolder) ("{0}-{1}-OVERNIGHT.html" -f (Get-TicketKey), (Get-Date -Format 'yyyy-MM-dd'))) -Force } catch {}
    }
    Remove-Item -LiteralPath (Join-Path $env:PUBLIC 'Desktop\Electronic Fix - overnight results.html') -Force -ErrorAction SilentlyContinue
    if ($AskRecheck) {
        $fixes = @($st.Results | Where-Object { $_.Status -eq 'FIX' }).Count
        $probs = @($st.Results | Where-Object { $_.Status -eq 'WARN' -or $_.Status -eq 'FAIL' }).Count
        $r = $script:Ask.Show("$label.`r`n`r`n$fixes fix(es) done, $probs item(s) to look at - they are under Work Performed.`r`n`r`nRun the Re-check now for the before / after?", 'Overnight mode', 'YesNo', 'Question')
        if ("$r" -eq 'Yes') { Set-Mode $rbOut; Select-Page 'Check'; [void](Invoke-UiAction 'Run checkup') }
    }
    return $true
}

function Show-OvernightMode {
    $cur = Get-OvernightState
    if ($cur -and $cur.Status -eq 'Running') {
        $log = Join-Path $script:OvnDir 'overnight-log.txt'
        $tail = ''
        if (Test-Path -LiteralPath $log) { $tail = (Get-Content -LiteralPath $log -Tail 8 -ErrorAction SilentlyContinue) -join "`r`n" }
        $done = @($cur.Results | Where-Object { $_.Status -eq 'FIX' }).Count
        $r = $script:Ask.Show("Overnight mode is running.`r`n`r`nNow: $($cur.Current)`r`nStep $([int]$cur.Index + 1) of $(@($cur.Steps).Count) - $([int]$cur.Reboots) restart(s) so far - $done fix(es) done.`r`n`r`nLatest:`r`n$tail`r`n`r`nStop overnight mode now?", 'Overnight mode', 'YesNo', 'Information')
        if ("$r" -eq 'Yes') { Stop-Overnight; [void](Import-OvernightResults) }
        return
    }
    if ($cur -and -not $cur.Imported) { [void](Import-OvernightResults -AskRecheck); return }
    if (-not $script:IsAdmin) { [void]$script:Ask.Show('Overnight mode needs Administrator rights - start the tool with Run-Checkup.bat.', 'Overnight mode', 'OK', 'Warning'); return }

    $items = @(
        [pscustomobject]@{ Text = 'Full service first (cleanup, startup apps, pop-ups, checkup)'; Detail = 'Now, about 10 minutes - before the first restart'; Checked = $true }
        [pscustomobject]@{ Text = 'Windows updates (restarts as many times as needed)'; Detail = '30 min - 3 hours'; Checked = $true }
        [pscustomobject]@{ Text = 'Driver updates from Windows Update'; Detail = 'Part of the update rounds'; Checked = $true }
        [pscustomobject]@{ Text = 'Memory test (Windows Memory Diagnostic)'; Detail = '1 restart, 15-40 minutes'; Checked = $true }
        [pscustomobject]@{ Text = 'System file repair (DISM + SFC)'; Detail = '20-40 minutes'; Checked = $true }
        [pscustomobject]@{ Text = 'Drive check (fixes errors with a restart if needed)'; Detail = '5-20 minutes'; Checked = $true }
        [pscustomobject]@{ Text = 'Microsoft Defender full scan'; Detail = '1-3 hours'; Checked = $true }
    )
    $sel = Show-Checklist -Title 'Overnight mode' -Columns 'Do overnight', 'Time' -ApplyText 'Start overnight mode' -Items $items `
        -Intro "Runs everything below by itself, restarting as needed - no one has to sign in. In the morning, open PC Checkup: the results go straight into the report.`r`nLeave the PC plugged in and online. Close the customer's programs first."
    if ($null -eq $sel) { return }
    $steps = @()
    if ($sel[1] -or $sel[2]) { $steps += 'updates' }
    if ($sel[3]) { $steps += 'memtest' }
    if ($sel[4]) { $steps += 'sfc' }
    if ($sel[5]) { $steps += 'chkdsk' }
    if ($sel[6]) { $steps += 'defender' }
    if ($steps.Count -eq 0 -and -not $sel[0]) { return }

    $warn = @()
    $bat = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
    if ($bat.Count -gt 0 -and @($bat | Where-Object { $_.BatteryStatus -eq 2 -or $_.BatteryStatus -eq 6 }).Count -eq 0) { $warn += '- The laptop is on battery - plug in the charger.' }
    Update-NetStatus
    if (-not $script:Online) { $warn += '- No internet - Windows updates and virus definitions will fail.' }
    $free = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction SilentlyContinue).FreeSpace
    if ($free -and $free -lt 15GB) { $warn += "- Only $(Format-Size $free) free on $env:SystemDrive - updates need about 15 GB." }
    try { if (@(Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop).KeyProtector | Where-Object { $_.KeyProtectorType -match 'Pin' }) { $warn += '- BitLocker asks for a PIN at start-up - the restarts will stop at the PIN screen.' } } catch {}
    $msg = "Start overnight mode?`r`n`r`nThe PC will restart several times by itself. Don't unplug it or remove the USB drive until the morning (the overnight part runs from the PC itself)."
    if ($warn.Count -gt 0) { $msg += "`r`n`r`nCheck first:`r`n" + ($warn -join "`r`n") }
    $r = $script:Ask.Show($msg, 'Overnight mode', 'YesNo', 'Question')
    if ("$r" -ne 'Yes') { return }

    if ($sel[0]) {
        if (-not $rbOut.Checked) { Set-Mode $rbIn }
        Invoke-FullService -NoAsk
    }
    if ($steps.Count -eq 0) { return }

    New-Item -ItemType Directory -Path $script:OvnDir -Force | Out-Null
    $engine = Join-Path $script:OvnDir 'ef-overnight.ps1'
    Set-Content -LiteralPath $engine -Value $script:OvernightEngine -Encoding UTF8
    Remove-Item -LiteralPath (Join-Path $script:OvnDir 'overnight-log.txt') -Force -ErrorAction SilentlyContinue
    $evening = @($script:FixLog | Where-Object { $_.Status -eq 'FIX' -or $_.Status -eq 'WARN' } | ForEach-Object { [pscustomobject]@{ Status = $_.Status; Text = "$($_.Text) (evening)" } })
    $power = [pscustomobject]@{ Standby = (Get-SleepValue 'STANDBYIDLE'); Hibernate = (Get-SleepValue 'HIBERNATEIDLE') }
    $st = [pscustomobject]@{
        Status = 'Running'; Steps = $steps; Index = 0; UpdateRound = 0; Drivers = [bool]$sel[2]; Reboots = 0
        MemPending = $false; MemStarted = ''; SpotfixDone = $false; Started = (Get-Date).ToString('o'); Finished = ''
        Current = 'Starting'; Results = $evening; Power = $power; Imported = $false; Computer = $env:COMPUTERNAME
    }
    Save-OvernightState $st
    & powercfg.exe /change standby-timeout-ac 0 | Out-Null
    & powercfg.exe /change hibernate-timeout-ac 0 | Out-Null
    try {
        $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$engine`""
        $trg = New-ScheduledTaskTrigger -AtStartup
        $trg.Delay = 'PT1M'
        $pri = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
        $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
        Register-ScheduledTask -TaskName $script:OvnTask -Action $act -Trigger $trg -Principal $pri -Settings $set -Force -ErrorAction Stop | Out-Null
        Start-ScheduledTask -TaskName $script:OvnTask -ErrorAction Stop
    } catch {
        Stop-Overnight -Quiet
        Remove-Item -LiteralPath $script:OvnState -Force -ErrorAction SilentlyContinue
        [void]$script:Ask.Show("Overnight mode could not start: $($_.Exception.Message)", 'Overnight mode', 'OK', 'Warning')
        return
    }
    $names = @{ updates = 'Windows updates'; memtest = 'memory test'; sfc = 'system file repair'; chkdsk = 'drive check'; defender = 'Defender full scan' }
    Add-FixEntry INFO ('Overnight mode started: ' + (($steps | ForEach-Object { $names[$_] }) -join ', '))
    [void]$script:Ask.Show("Overnight mode is running.`r`n`r`nIt works in the background and restarts the PC when needed - you can close this tool now.`r`n`r`nTomorrow: open PC Checkup, the results go into the report, then run the Re-check.", 'Overnight mode', 'OK', 'Information')
    Set-Status 'Overnight mode is running.'
}

# ================================================================== PICKUP TOOLS (v10.1)
function Test-RebootPending {
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { return $true }
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { return $true }
    return $false
}

function Get-ClockOffMinutes {
    try {
        $req = [System.Net.WebRequest]::Create('https://www.microsoft.com')
        $req.Method = 'HEAD'; $req.Timeout = 5000
        $resp = $req.GetResponse()
        $netTime = [datetime]::Parse($resp.Headers['Date']).ToUniversalTime()
        $resp.Close()
        return [int][math]::Round(([datetime]::UtcNow - $netTime).TotalMinutes)
    } catch { return $null }
}

# ---------------------------------------------------------------- clean exit
function Invoke-CleanExit {
    $ov = Get-OvernightState
    if ($ov -and $ov.Status -eq 'Running') {
        [void]$script:Ask.Show('Overnight mode is still running on this PC. Stop it first (Fix > Overnight mode), then run Clean exit.', 'Clean exit', 'OK', 'Warning')
        return
    }
    $toolOnPc = ($script:ToolRoot -like "$env:SystemDrive\*")
    $msg = "Remove everything PC Checkup left on this computer?`r`n`r`n" +
           " - temporary test files and test browser windows`r`n - overnight mode files and task`r`n - put sleep settings back if they were changed`r`n"
    if ($toolOnPc) { $msg += " - the copy of PC Checkup in $($script:ToolRoot) (deleted when the tool closes; reports stay)`r`n" }
    if (Get-LabelSetting 'StickerPrinter') { $msg += " - the connection to the shop label printer`r`n" }
    $msg += "`r`nThe Electronic Fix support info and desktop shortcut stay. Restore points stay."
    $r = $script:Ask.Show($msg, 'Clean exit', 'YesNo', 'Question')
    if ("$r" -ne 'Yes') { return }
    $done = @()
    if ($ov -and -not $ov.Imported) { [void](Import-OvernightResults) }

    Set-Status 'Clean exit: closing test windows...'
    try { Stop-GpuTestBrowser } catch {}
    foreach ($p in @(Get-CimInstance Win32_Process -Filter "Name='msedge.exe' OR Name='chrome.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like '*ef-cammic-profile*' })) {
        try { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue } catch {}
    }
    try { [EFPower]::KeepAwake($false) } catch {}
    Start-Sleep -Milliseconds 800

    Set-Status 'Clean exit: removing temporary files...'
    $n = 0
    foreach ($it in @(Get-ChildItem -LiteralPath $env:TEMP -Filter 'ef-*' -Force -ErrorAction SilentlyContinue)) {
        try { Remove-Item -LiteralPath $it.FullName -Recurse -Force -ErrorAction Stop; $n++ } catch {}
    }
    if ($n -gt 0) { $done += "$n temporary item(s)" }

    if ($ov) {
        try {
            if ($null -ne $ov.Power.Standby) { & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_SLEEP STANDBYIDLE $ov.Power.Standby | Out-Null }
            if ($null -ne $ov.Power.Hibernate) { & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_SLEEP HIBERNATEIDLE $ov.Power.Hibernate | Out-Null }
            & powercfg.exe /setactive SCHEME_CURRENT | Out-Null
        } catch {}
    }
    & schtasks.exe /Delete /TN $script:OvnTask /F 2>$null | Out-Null
    if (Test-Path -LiteralPath $script:OvnDir) {
        Remove-Item -LiteralPath $script:OvnDir -Recurse -Force -ErrorAction SilentlyContinue
        $done += 'overnight mode files'
    }
    Remove-Item -LiteralPath (Join-Path $env:PUBLIC 'Desktop\Electronic Fix - overnight results.html') -Force -ErrorAction SilentlyContinue
    try { if (Remove-ShopLabelPrinter) { $done += 'shop label printer connection' } } catch {}

    if ($toolOnPc) {
        $files = @('EF-PC-Checkup.ps1', 'EF-PC-Checkup.ps1.bak', 'Run-Checkup.bat', 'README.txt', 'settings.json', 'logo.png') | ForEach-Object { Join-Path $script:ToolRoot $_ }
        $script:DeleteOnExit = @($files | Where-Object { Test-Path -LiteralPath $_ })
        $done += 'PC Checkup copy (removed when the tool closes)'
    }
    $script:CleanExitDone = $true
    if ($done.Count -eq 0) { $done += 'nothing was left behind' }
    Add-FixEntry INFO ('Clean exit - ' + ($done -join ', '))
    Set-Status 'Clean exit done.'
}

# Deletes the tool's own files after it closes (only when it was copied onto the PC)
function Invoke-DeleteOnExit {
    if (-not $script:DeleteOnExit -or $script:DeleteOnExit.Count -eq 0) { return }
    $dels = ($script:DeleteOnExit | ForEach-Object { "del /f /q `"$_`"" }) -join ' & '
    $dir = $script:ToolRoot
    $cmd = "ping 127.0.0.1 -n 4 >nul & $dels & rd `"$dir`" 2>nul"
    Start-Process cmd.exe -ArgumentList "/c $cmd" -WindowStyle Hidden
}

# ---------------------------------------------------------------- quality check before pickup
function Invoke-QualityCheck {
    Write-Line HEAD 'Quality check before pickup'
    $bad = 0
    $add = {
        param([bool]$Ok, [string]$Good, [string]$Bad, [string]$Action = '', [switch]$Soft)
        if ($Ok) { Write-Line PASS $Good }
        elseif ($Soft) { Write-Line WARN $Bad $Action; $script:QcBad++ }
        else { Write-Line FAIL $Bad $Action; $script:QcBad++ }
    }
    $script:QcBad = 0
    Set-Status 'Quality check...'

    & $add ([bool]$script:StepDone[2]) 'Re-check done (before / after is in the report)' 'Re-check not run yet - run the checkup as a Pickup' 'recheck'
    $left = @($script:Report | Where-Object { $_.Status -eq 'FAIL' -and $_.Section -ne 'Before & After' -and $_.Section -ne 'Summary' })
    if ($script:Report.Count -gt 0) {
        & $add ($left.Count -eq 0) 'No problems left in the latest checkup' "$($left.Count) problem(s) still in the latest checkup - fix them or tell the customer" -Soft
    }
    $hwBad = @($script:HwResults | Where-Object { $_.Status -ne 'PASS' })
    if ($script:HwResults.Count -gt 0) { & $add ($hwBad.Count -eq 0) 'All hardware tests passed' "$($hwBad.Count) hardware test(s) failed - make sure the customer knows" -Soft }

    $lic = Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($lic) { & $add ([int]$lic.LicenseStatus -eq 1) 'Windows is activated' 'Windows is NOT activated' 'activation' }

    Update-NetStatus
    & $add $script:Online 'Internet works' 'No internet connection' 'nettrouble'
    if ($script:Online) {
        $off = Get-ClockOffMinutes
        if ($null -ne $off) { & $add ([math]::Abs($off) -lt 3) 'Clock is correct' "Clock is off by $([math]::Abs($off)) minutes" 'time' }
    }
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        if ($mp.AntivirusEnabled) { & $add ([bool]$mp.RealTimeProtectionEnabled) 'Virus protection is on' 'Microsoft Defender real-time protection is OFF' 'protect' }
        else {
            $av = @(Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction SilentlyContinue)
            & $add ($av.Count -gt 0) "Virus protection: $(($av | ForEach-Object { $_.displayName }) -join ', ')" 'No antivirus found' 'protect'
        }
    } catch {}
    $vol = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction SilentlyContinue
    if ($vol -and $vol.Size) {
        $pct = [math]::Round($vol.FreeSpace * 100 / $vol.Size)
        & $add ($pct -ge 15) "Free space: $pct% ($(Format-Size $vol.FreeSpace))" "Free space is low: $pct% ($(Format-Size $vol.FreeSpace))" 'cleaner' -Soft
    }
    & $add (-not (Test-RebootPending)) 'No restart waiting' 'A restart is waiting to finish updates - restart before pickup' 'restart'
    $ov = Get-OvernightState
    & $add (-not ($ov -and $ov.Status -eq 'Running')) 'Overnight mode is not running' 'Overnight mode is still running' -Soft
    & $add ([bool]$script:StepDone[3]) 'Reports saved' 'Reports not saved yet' 'savereports'
    & $add ([bool]$script:CleanExitDone) 'Clean exit done' 'Clean exit not done - remove the tool''s leftovers' 'cleanexit' -Soft

    if ($script:QcBad -eq 0) { Write-Line PASS 'Ready for pickup!'; Set-Status 'Quality check passed - ready for pickup.' }
    else { Write-Line INFO "$($script:QcBad) item(s) to look at - click Fix on a line to sort it"; Set-Status "Quality check: $($script:QcBad) item(s) to look at." }
}

# ---------------------------------------------------------------- counter screen for the customer
function Get-FriendlyFixText([string]$t) {
    $t = $t -replace '\s*\((evening)\)\s*$', ''
    $t = $t -replace '\s*\([^)]*\)\s*$', ''
    $t = $t -replace '^(.{0,80}?)(:\s.*)$', '$1'
    if ($t.Length -gt 80) { $t = $t.Substring(0, 77) + '...' }
    return $t
}

function Show-CounterScreen {
    $i = Get-ShopInfo
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'
    $f.WindowState = 'Maximized'
    $f.TopMost = $true
    $f.BackColor = [System.Drawing.Color]::White
    $f.KeyPreview = $true
    $f.Cursor = [System.Windows.Forms.Cursors]::Hand
    $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $k = [math]::Max(0.7, [math]::Min(1.6, $scr.Height / 1080.0))
    $fnt = { param([float]$size, [string]$style = 'Regular') New-Object System.Drawing.Font('Segoe UI', [float]($size * $k), [System.Drawing.FontStyle]$style) }
    $W = $scr.Width; $margin = [int](90 * $k); $y = [int](50 * $k)

    $bar = New-Object System.Windows.Forms.Panel; $bar.BackColor = $EFRed; $bar.SetBounds(0, 0, $W, [int](12 * $k)); $f.Controls.Add($bar)
    if ($script:LogoPath) {
        $pb = New-Object System.Windows.Forms.PictureBox
        $pb.Image = [System.Drawing.Image]::FromFile($script:LogoPath); $pb.SizeMode = 'Zoom'
        $pb.SetBounds($margin, $y, [int](360 * $k), [int](96 * $k)); $f.Controls.Add($pb)
    } else {
        $lg = New-Object System.Windows.Forms.Label; $lg.Text = 'ELECTRONIC FIX'; $lg.ForeColor = $EFRed; $lg.Font = & $fnt 34 'Bold'; $lg.AutoSize = $true; $lg.Location = New-Object System.Drawing.Point($margin, $y); $f.Controls.Add($lg)
    }
    $y += [int](130 * $k)
    $h1 = New-Object System.Windows.Forms.Label; $h1.Text = 'Your computer is ready!'; $h1.Font = & $fnt 40 'Bold'; $h1.AutoSize = $true
    $h1.ForeColor = [System.Drawing.Color]::FromArgb(34, 38, 43); $h1.Location = New-Object System.Drawing.Point($margin, $y); $f.Controls.Add($h1)
    $y += [int](90 * $k)

    if ($null -ne $script:HealthScore) {
        $hs = [int]$script:HealthScore
        $col = [System.Drawing.Color]::FromArgb(30, 158, 90)
        if ($hs -lt 60) { $col = [System.Drawing.Color]::FromArgb(204, 0, 0) } elseif ($hs -lt 80) { $col = [System.Drawing.Color]::FromArgb(224, 138, 0) }
        $sc = New-Object System.Windows.Forms.Label; $sc.Text = "$hs"; $sc.Font = & $fnt 72 'Bold'; $sc.ForeColor = $col; $sc.AutoSize = $true
        $sc.Location = New-Object System.Drawing.Point(($margin - [int](8 * $k)), $y); $f.Controls.Add($sc)
        $sl = New-Object System.Windows.Forms.Label; $sl.Text = "PC Health Score`r`n$(Get-HealthWord $hs)"; $sl.Font = & $fnt 20; $sl.AutoSize = $true
        $sl.ForeColor = [System.Drawing.Color]::FromArgb(91, 97, 104); $sl.Location = New-Object System.Drawing.Point(($margin + $sc.PreferredWidth + [int](10 * $k)), ($y + [int](34 * $k))); $f.Controls.Add($sl)
        $y += [int](150 * $k)
    }
    foreach ($wn in @(Get-SpeedHighlights)) {
        $l = New-Object System.Windows.Forms.Label; $l.Text = [string][char]0x2714 + "  $wn"; $l.Font = & $fnt 26 'Bold'; $l.AutoSize = $true
        $l.ForeColor = [System.Drawing.Color]::FromArgb(22, 122, 69); $l.Location = New-Object System.Drawing.Point($margin, $y); $f.Controls.Add($l)
        $y += [int](56 * $k)
    }
    $fixes = @($script:FixLog | Where-Object { $_.Status -eq 'FIX' } | ForEach-Object { Get-FriendlyFixText $_.Text } | Select-Object -Unique)
    $hwPass = @($script:HwResults | Where-Object { $_.Status -eq 'PASS' }).Count
    if ($fixes.Count -gt 0 -or $hwPass -gt 0) {
        $y += [int](16 * $k)
        $wh = New-Object System.Windows.Forms.Label; $wh.Text = 'What we did'; $wh.Font = & $fnt 22 'Bold'; $wh.AutoSize = $true
        $wh.ForeColor = [System.Drawing.Color]::FromArgb(34, 38, 43); $wh.Location = New-Object System.Drawing.Point($margin, $y); $f.Controls.Add($wh)
        $y += [int](52 * $k)
        $maxRows = [math]::Max(3, [int](($scr.Height - $y - 150 * $k) / (42 * $k)))
        $lines = @($fixes)
        if ($hwPass -gt 0) { $lines += "Tested the hardware - $hwPass test(s) passed" }
        $shown = 0
        foreach ($ln in $lines) {
            if ($shown -ge $maxRows) { break }
            if ($shown -eq $maxRows - 1 -and $lines.Count -gt $maxRows) { $ln = "...and $($lines.Count - $shown) more on your report" }
            $l = New-Object System.Windows.Forms.Label; $l.Text = [string][char]0x2022 + "  $ln"; $l.Font = & $fnt 18; $l.AutoSize = $true
            $l.ForeColor = [System.Drawing.Color]::FromArgb(51, 56, 61); $l.Location = New-Object System.Drawing.Point(($margin + [int](6 * $k)), $y); $f.Controls.Add($l)
            $y += [int](42 * $k); $shown++
        }
    }
    $ft = New-Object System.Windows.Forms.Label
    $ft.Text = "Thank you for choosing $($i.Name)!     $($i.Phone)     $($i.Web -replace '^https?://', '')"
    $ft.Font = & $fnt 18 'Bold'; $ft.ForeColor = [System.Drawing.Color]::White; $ft.BackColor = $EFRed; $ft.TextAlign = 'MiddleCenter'
    $ft.SetBounds(0, $scr.Height - [int](80 * $k), $W, [int](80 * $k)); $f.Controls.Add($ft)
    $hint = New-Object System.Windows.Forms.Label; $hint.Text = 'Click anywhere or press Esc to close'; $hint.Font = & $fnt 10; $hint.AutoSize = $true
    $hint.ForeColor = [System.Drawing.Color]::FromArgb(176, 181, 187); $hint.Location = New-Object System.Drawing.Point(($W - [int](300 * $k)), [int](24 * $k)); $f.Controls.Add($hint)
    $close = { $f.Close() }
    $f.Add_KeyDown({ if ($_.KeyCode -eq 'Escape' -or $_.KeyCode -eq 'Space' -or $_.KeyCode -eq 'Enter') { $f.Close() } })
    $f.Add_Click($close)
    foreach ($c in $f.Controls) { $c.Add_Click($close) }
    [void]$f.ShowDialog()
    $f.Dispose()
}

# ---------------------------------------------------------------- service sticker
function Show-ServiceSticker {
    $i = Get-ShopInfo
    $days = 90
    if ($script:Settings.PSObject.Properties['WarrantyDays'] -and [int]$script:Settings.WarrantyDays -gt 0) { $days = [int]$script:Settings.WarrantyDays }
    $shop = $null
    $script:ShopPrinterError = ''
    if (Get-LabelSetting 'StickerPrinter') {
        $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
        $shop = Connect-ShopLabelPrinter
        $form.Cursor = [System.Windows.Forms.Cursors]::Default
        if (-not $shop) {
            $why = "Couldn't reach the shop label printer ($(Get-LabelSetting 'StickerPrinter')).`r`n`r`nMake sure this PC is on the shop network and the shop PC is on and awake."
            if ($script:ShopPrinterError) { $why += "`r`n`r`nWindows said: $($script:ShopPrinterError)" }
            [void]$script:Ask.Show($why, 'Service sticker', 'OK', 'Warning')
        }
    }
    $printers = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'Fax|OneNote|XPS' } | ForEach-Object { $_.Name })
    if ($printers.Count -eq 0) { [void]$script:Ask.Show("No printers are available on this PC.`r`n`r`nTo use the DYMO on the shop PC: run PC Checkup on that PC once and choose Tools > Set up this PC as the shop label printer.", 'Service sticker'); return }

    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Electronic Fix - Service sticker'
    $f.Size = New-Object System.Drawing.Size(560, 470)
    $f.StartPosition = 'CenterScreen'
    $f.BackColor = [System.Drawing.Color]::White
    $f.Font = New-Object System.Drawing.Font('Segoe UI', 10)
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false
    $mk = { param($t, $x, $y) $l = New-Object System.Windows.Forms.Label; $l.Text = $t; $l.AutoSize = $true; $l.Location = New-Object System.Drawing.Point($x, $y); $f.Controls.Add($l) }
    & $mk 'Printer:' 16 20
    $cbP = New-Object System.Windows.Forms.ComboBox; $cbP.DropDownStyle = 'DropDownList'; $cbP.SetBounds(130, 16, 400, 28); [void]$cbP.Items.AddRange($printers); $f.Controls.Add($cbP)
    $pick = 0
    for ($n = 0; $n -lt $printers.Count; $n++) { if ($printers[$n] -match 'DYMO|Brother QL|Zebra|Label|Rollo|Munbyn') { $pick = $n; break } }
    if ($shop) { for ($n = 0; $n -lt $printers.Count; $n++) { if ($printers[$n] -eq $shop) { $pick = $n; break } } }
    $cbP.SelectedIndex = $pick
    & $mk 'Label size:' 16 58
    $sizes = [ordered]@{ '2.25 x 1.25 in (DYMO 30334)' = @(2.25, 1.25); '2.4 x 1.1 in (Brother 62 mm)' = @(2.4, 1.1); '2 x 1 in' = @(2.0, 1.0); '3 x 2 in' = @(3.0, 2.0); '4 x 2 in' = @(4.0, 2.0) }
    $cbS = New-Object System.Windows.Forms.ComboBox; $cbS.DropDownStyle = 'DropDownList'; $cbS.SetBounds(130, 54, 400, 28); foreach ($s in $sizes.Keys) { [void]$cbS.Items.Add($s) }; $cbS.SelectedIndex = 0; $f.Controls.Add($cbS)
    & $mk 'Warranty (days):' 16 96
    $nd = New-Object System.Windows.Forms.NumericUpDown; $nd.SetBounds(130, 92, 80, 28); $nd.Minimum = 0; $nd.Maximum = 730; $nd.Value = $days; $f.Controls.Add($nd)
    & $mk 'Copies:' 240 96
    $nc = New-Object System.Windows.Forms.NumericUpDown; $nc.SetBounds(300, 92, 60, 28); $nc.Minimum = 1; $nc.Maximum = 5; $nc.Value = 1; $f.Controls.Add($nc)
    $prev = New-Object System.Windows.Forms.PictureBox; $prev.SetBounds(16, 140, 514, 220); $prev.BorderStyle = 'FixedSingle'; $prev.BackColor = [System.Drawing.Color]::FromArgb(244, 245, 247); $prev.SizeMode = 'Zoom'; $f.Controls.Add($prev)
    $bPrint = New-EFButton 'Print sticker' $null; $bPrint.SetPrimary($EFRed); $bPrint.SetBounds(300, 376, 130, 38); $f.Controls.Add($bPrint)
    $bClose = New-EFButton 'Close' $null; $bClose.SetBounds(440, 376, 90, 38); $bClose.Add_Click({ $f.Close() }); $f.Controls.Add($bClose)

    $logo = $null
    if ($script:LogoPath) { try { $logo = [System.Drawing.Image]::FromFile($script:LogoPath) } catch {} }
    $draw = {
        param($g, [System.Drawing.RectangleF]$r, [int]$wd)
        $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
        $g.FillRectangle([System.Drawing.Brushes]::White, $r)
        $pad = $r.Height * 0.07
        $x = $r.X + $pad; $y = $r.Y + $pad; $w = $r.Width - 2 * $pad; $h = $r.Height - 2 * $pad
        $logoH = $h * 0.30
        if ($logo) { $lw = [math]::Min($w, $logoH * $logo.Width / $logo.Height); $g.DrawImage($logo, [single]$x, [single]$y, [single]$lw, [single]$logoH) }
        else { $g.DrawString('ELECTRONIC FIX', (New-Object System.Drawing.Font('Segoe UI', [single]($logoH * 0.55), [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::World)), (New-Object System.Drawing.SolidBrush($EFRed)), [single]$x, [single]$y) }
        $line = $h * 0.14
        $fB = New-Object System.Drawing.Font('Segoe UI', [single]($line * 0.78), [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::World)
        $fR = New-Object System.Drawing.Font('Segoe UI', [single]($line * 0.7), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::World)
        $ty = $y + $logoH + $h * 0.04
        $fmt = New-Object System.Drawing.StringFormat; $fmt.Trimming = 'EllipsisCharacter'; $fmt.FormatFlags = 'NoWrap'
        $g.DrawString(("Serviced " + (Get-Date -Format 'MMM d, yyyy')), $fB, [System.Drawing.Brushes]::Black, (New-Object System.Drawing.RectangleF($x, $ty, $w, $line)), $fmt); $ty += $line
        if ($wd -gt 0) { $g.DrawString(("Warranty until " + (Get-Date).AddDays($wd).ToString('MMM d, yyyy')), $fB, [System.Drawing.Brushes]::Black, (New-Object System.Drawing.RectangleF($x, $ty, $w, $line)), $fmt); $ty += $line }
        $g.DrawString([string]$i.Phone, $fR, [System.Drawing.Brushes]::Black, (New-Object System.Drawing.RectangleF($x, $ty, $w, $line)), $fmt); $ty += $line
        $g.DrawString(($i.Web -replace '^https?://', ''), $fR, [System.Drawing.Brushes]::Black, (New-Object System.Drawing.RectangleF($x, $ty, $w, $line)), $fmt)
        $fB.Dispose(); $fR.Dispose()
    }
    $refresh = {
        $sz = $sizes[[string]$cbS.SelectedItem]
        $pw = 600; $ph = [int]($pw * $sz[1] / $sz[0])
        $bmp = New-Object System.Drawing.Bitmap($pw, $ph)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        & $draw $g (New-Object System.Drawing.RectangleF(0, 0, $pw, $ph)) ([int]$nd.Value)
        $g.Dispose()
        if ($prev.Image) { $prev.Image.Dispose() }
        $prev.Image = $bmp
    }
    $cbS.Add_SelectedIndexChanged($refresh)
    $nd.Add_ValueChanged($refresh)
    $bPrint.Add_Click({
        $sz = $sizes[[string]$cbS.SelectedItem]
        $doc = New-Object System.Drawing.Printing.PrintDocument
        $doc.DocumentName = 'Electronic Fix service sticker'
        $doc.PrinterSettings.PrinterName = [string]$cbP.SelectedItem
        $doc.PrinterSettings.Copies = [int16]$nc.Value
        $doc.DefaultPageSettings.PaperSize = New-Object System.Drawing.Printing.PaperSize('EF sticker', [int]($sz[0] * 100), [int]($sz[1] * 100))
        $doc.DefaultPageSettings.Margins = New-Object System.Drawing.Printing.Margins(0, 0, 0, 0)
        $doc.DefaultPageSettings.Landscape = $false
        $doc.OriginAtMargins = $false
        $wdv = [int]$nd.Value
        $doc.Add_PrintPage({
            param($s, $e)
            $r = New-Object System.Drawing.RectangleF(0, 0, [single]($sz[0] * 100), [single]($sz[1] * 100))
            & $draw $e.Graphics $r $wdv
            $e.HasMorePages = $false
        })
        try {
            $doc.Print()
            if ($wdv -gt 0) { Save-WarrantyRecord ((Get-Date).AddDays($wdv)) }
            Add-FixEntry INFO ("Service sticker printed" + $(if ($wdv -gt 0) { " - warranty until " + (Get-Date).AddDays($wdv).ToString('MMM d, yyyy') } else { '' }))
            Set-Status 'Sticker sent to the printer.'
            $f.Close()
        } catch { [void][Windows.Forms.MessageBox]::Show("Could not print: $($_.Exception.Message)", 'Service sticker') }
    })
    $f.Add_Shown($refresh)
    [void]$f.ShowDialog()
    if ($logo) { $logo.Dispose() }
    $f.Dispose()
}

function Save-WarrantyRecord([datetime]$Until) {
    try {
        Confirm-RegKey $script:EfKey
        New-ItemProperty -LiteralPath $script:EfKey -Name 'WarrantyUntil' -Value ($Until.ToString('yyyy-MM-dd')) -PropertyType String -Force | Out-Null
    } catch {}
}

function Get-WarrantyLine {
    $cur = Get-ItemProperty -LiteralPath $script:EfKey -ErrorAction SilentlyContinue
    if (-not $cur -or -not $cur.WarrantyUntil) { return $null }
    try { $u = [datetime]::ParseExact([string]$cur.WarrantyUntil, 'yyyy-MM-dd', $null) } catch { return $null }
    if ($u -ge (Get-Date).Date) { return [pscustomobject]@{ Status = 'PASS'; Text = "Under Electronic Fix warranty until $($u.ToString('MMM d, yyyy'))" } }
    return [pscustomobject]@{ Status = 'INFO'; Text = "Warranty ended $($u.ToString('MMM d, yyyy'))" }
}

# ================================================================== SHOP LABEL PRINTER OVER THE NETWORK (v10.2)
# The DYMO stays on the shop PC. That PC shares it; bench PCs connect over the shop network.
$script:LabelShare = 'EF-Labels'
$script:LabelUser = 'eflabels'

function Get-LabelSetting([string]$Name) {
    $p = $script:Settings.PSObject.Properties[$Name]
    if ($p) { return [string]$p.Value }
    return ''
}

function Test-TcpPort([string]$Host2, [int]$Port, [int]$Ms = 1500) {
    $c = New-Object System.Net.Sockets.TcpClient
    try {
        $ar = $c.BeginConnect($Host2, $Port, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne($Ms) -and $c.Connected) { $c.EndConnect($ar); return $true }
        return $false
    } catch { return $false } finally { $c.Close() }
}

function New-RandomPassword {
    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789'
    $rng = New-Object System.Security.Cryptography.RNGCryptoServiceProvider
    $b = New-Object byte[] 20
    $rng.GetBytes($b)
    return (-join ($b | ForEach-Object { $chars[$_ % $chars.Length] })) + '!7'
}

# Run once on the shop PC that has the DYMO plugged in
function Show-LabelPrinterSetup {
    if (-not $script:IsAdmin) { [void]$script:Ask.Show('This needs Administrator rights - start the tool with Run-Checkup.bat.', 'Shop label printer', 'OK', 'Warning'); return }
    $local = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.Type -eq 'Local' -and $_.Name -match 'DYMO|LabelWriter|Brother QL|Zebra|Rollo|Label' })
    if ($local.Count -eq 0) {
        [void]$script:Ask.Show("No label printer is plugged into this PC.`r`n`r`nRun this on the PC that has the DYMO connected by USB, with the DYMO software installed and a test label printing.", 'Shop label printer', 'OK', 'Warning')
        return
    }
    $pr = $local[0]
    $r = $script:Ask.Show("Share '$($pr.Name)' so bench computers can print stickers over the shop network?`r`n`r`nThis PC will:`r`n - share the printer as '$($script:LabelShare)'`r`n - turn on printer sharing in the firewall (private networks only)`r`n - add a hidden account '$($script:LabelUser)' that can only be used to print labels`r`n`r`nThe printer details are saved in this USB drive's settings, so every bench PC finds it.", 'Shop label printer', 'YesNo', 'Question')
    if ("$r" -ne 'Yes') { return }
    $notes = @()
    try {
        Set-Printer -Name $pr.Name -Shared $true -ShareName $script:LabelShare -ErrorAction Stop
    } catch { [void]$script:Ask.Show("Could not share the printer: $($_.Exception.Message)", 'Shop label printer', 'OK', 'Warning'); return }

    try { Enable-NetFirewallRule -Group '@FirewallAPI.dll,-28502' -ErrorAction Stop } catch { [void](Invoke-Hidden 'netsh.exe' 'advfirewall firewall set rule group="File and Printer Sharing" new enable=Yes') }
    foreach ($svc in 'Spooler', 'LanmanServer') { try { Set-Service -Name $svc -StartupType Automatic -ErrorAction SilentlyContinue; Start-Service -Name $svc -ErrorAction SilentlyContinue } catch {} }

    $pub = @(Get-NetConnectionProfile -ErrorAction SilentlyContinue | Where-Object { $_.NetworkCategory -eq 'Public' })
    if ($pub.Count -gt 0) {
        $r2 = $script:Ask.Show("This PC's network '$($pub[0].Name)' is set to Public, which blocks printer sharing.`r`n`r`nSet it to Private? (Only do this on the shop's own network.)", 'Shop label printer', 'YesNo', 'Question')
        if ("$r2" -eq 'Yes') { foreach ($n in $pub) { try { Set-NetConnectionProfile -InterfaceIndex $n.InterfaceIndex -NetworkCategory Private -ErrorAction Stop } catch {} }; $notes += 'network set to Private' }
        else { $notes += 'network is still Public - bench PCs may not reach the printer' }
    }

    $pass = New-RandomPassword
    $sec = ConvertTo-SecureString $pass -AsPlainText -Force
    try {
        $u = Get-LocalUser -Name $script:LabelUser -ErrorAction SilentlyContinue
        if ($u) { Set-LocalUser -Name $script:LabelUser -Password $sec -PasswordNeverExpires $true -ErrorAction Stop; Enable-LocalUser -Name $script:LabelUser -ErrorAction SilentlyContinue }
        else { New-LocalUser -Name $script:LabelUser -Password $sec -PasswordNeverExpires -UserMayNotChangePassword -Description 'Electronic Fix - label printing only' -ErrorAction Stop | Out-Null }
        try { Add-LocalGroupMember -SID 'S-1-5-32-545' -Member $script:LabelUser -ErrorAction SilentlyContinue } catch {}
        $ul = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\SpecialAccounts\UserList'
        New-Item -Path $ul -Force | Out-Null
        New-ItemProperty -Path $ul -Name $script:LabelUser -Value 0 -PropertyType DWord -Force | Out-Null
    } catch { [void]$script:Ask.Show("Could not create the printing account: $($_.Exception.Message)", 'Shop label printer', 'OK', 'Warning'); return }

    $ip = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.PrefixOrigin -ne 'WellKnown' -and $_.IPAddress -notlike '169.254*' -and $_.InterfaceAlias -notmatch 'vEthernet|VMware|VirtualBox|Loopback' } | Select-Object -First 1).IPAddress
    Set-SettingValue 'StickerPrinter' ("\\$env:COMPUTERNAME\$($script:LabelShare)")
    Set-SettingValue 'StickerPrinterIp' ([string]$ip)
    Set-SettingValue 'StickerPrinterUser' $script:LabelUser
    Set-SettingValue 'StickerPrinterPass' $pass
    Save-Settings

    $sleep = Get-SleepValue 'STANDBYIDLE'
    if ($sleep -and $sleep -gt 0) { $notes += "this PC sleeps after $([math]::Round($sleep / 60)) minutes - stickers can't print while it sleeps (Settings > System > Power to change)" }
    $msg = "Done. Bench computers can now print stickers on '$($pr.Name)'.`r`n`r`nPrinter: \\$env:COMPUTERNAME\$($script:LabelShare)"
    if ($ip) { $msg += "  (also $ip)" }
    $msg += "`r`n`r`nOn a bench PC: connect it to the shop network, then Tools > Print service sticker - it connects by itself."
    if ($notes.Count -gt 0) { $msg += "`r`n`r`nNote: " + ($notes -join '; ') }
    [void]$script:Ask.Show($msg, 'Shop label printer', 'OK', 'Information')
    Set-Status 'Shop label printer is shared.'
}

# Connects this PC to the shared shop label printer. Returns the printer name, or $null.
function Connect-ShopLabelPrinter {
    $unc = Get-LabelSetting 'StickerPrinter'
    if (-not $unc) { return $null }
    if ($unc -notmatch '^\\\\([^\\]+)\\(.+)$') { return $null }
    $server = $matches[1]; $share = $matches[2]
    if ($server -eq $env:COMPUTERNAME) {
        $mine = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.ShareName -eq $share } | Select-Object -First 1)
        if ($mine) { return $mine[0].Name }
        return $null
    }
    $targets = @($server)
    $ip = Get-LabelSetting 'StickerPrinterIp'
    if ($ip) { $targets += $ip }
    foreach ($t in $targets) {
        $name = "\\$t\$share"
        $have = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $name })
        if ($have.Count -gt 0) { return $name }
        Set-Status "Looking for the shop label printer on $t..."
        if (-not (Test-TcpPort $t 445)) { continue }
        $user = Get-LabelSetting 'StickerPrinterUser'; $pass = Get-LabelSetting 'StickerPrinterPass'
        if ($user -and $pass) { [void](Invoke-Hidden 'cmdkey.exe' ("/add:{0} /user:{1}\{2} /pass:{3}" -f $t, $server, $user, $pass)) }
        Set-Status "Connecting to the shop label printer on $t (first time installs the driver)..."
        try {
            Add-Printer -ConnectionName $name -ErrorAction Stop
            $script:ShopPrinterAdded = $name
            return $name
        } catch { $script:ShopPrinterError = $_.Exception.Message }
    }
    return $null
}

# Clean exit: remove the shop printer connection and its saved sign-in from a customer's PC
function Remove-ShopLabelPrinter {
    $unc = Get-LabelSetting 'StickerPrinter'
    if ($unc -notmatch '^\\\\([^\\]+)\\(.+)$') { return $false }
    $server = $matches[1]; $share = $matches[2]
    if ($server -eq $env:COMPUTERNAME) { return $false }
    $removed = $false
    foreach ($t in @($server, (Get-LabelSetting 'StickerPrinterIp')) | Where-Object { $_ }) {
        $name = "\\$t\$share"
        if (@(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $name }).Count -gt 0) {
            try { Remove-Printer -Name $name -ErrorAction Stop; $removed = $true } catch {}
        }
        $ck = Invoke-Hidden 'cmdkey.exe' "/delete:$t"
        if ($ck.Output -match 'deleted successfully') { $removed = $true }
    }
    return $removed
}

# ================================================================== UI
$tests = [ordered]@{
    'System information'       = 'Test-SystemInfo'
    'Performance / slowness'   = 'Test-Performance'
    'Speed score (about 40 sec)' = 'Test-SpeedScore'
    'Temperatures'             = 'Test-Temperature'
    'Graphics card (GPU)'      = 'Test-Gpu'
    'Drivers (Device Manager)' = 'Test-Drivers'
    'Network & speed test'     = 'Test-Network'
    'Storage / hard drive'     = 'Test-Storage'
    'Detailed drive health'    = 'Test-DriveDetail'
    'Junk files'               = 'Test-JunkFiles'
    'Bloatware & scam check'   = 'Test-Bloatware'
    'Malware hiding places'    = 'Test-Persistence'
    'Battery health'           = 'Test-Battery'
    'Windows & security'       = 'Test-WindowsSecurity'
    'Windows 11 readiness'     = 'Test-Win11Ready'
    'BitLocker status'         = 'Test-BitLocker'
    'Crash history'            = 'Test-Crashes'
    'Disk speed test (1-2 min)' = 'Test-DiskSpeed'
    'Refurb ready check'       = 'Test-RefurbReady'
}

$cBg     = [System.Drawing.Color]::FromArgb(244, 245, 247)
$cText   = [System.Drawing.Color]::FromArgb(34, 38, 43)
$cMuted  = [System.Drawing.Color]::FromArgb(110, 116, 123)
$cLine   = [System.Drawing.Color]::FromArgb(225, 228, 232)
$cSoft   = [System.Drawing.Color]::FromArgb(241, 242, 244)
$cGreen  = [System.Drawing.Color]::FromArgb(30, 158, 90)
$cWhite  = [System.Drawing.Color]::White

$form = New-Object System.Windows.Forms.Form
$form.Text = "Electronic Fix - PC Checkup v$($script:Version)"
$wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$form.Size = New-Object System.Drawing.Size([int][math]::Min(1200, $wa.Width - 10), [int][math]::Min(900, $wa.Height - 10))
$form.MinimumSize = New-Object System.Drawing.Size(1020, 680)
$form.StartPosition = 'CenterScreen'
$form.BackColor = $cBg
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9.75)
$form.ForeColor = $cText
$form.KeyPreview = $true

function New-EFButton([string]$Text, [scriptblock]$Action) {
    $b = New-Object EFButton
    $b.Text = $Text
    $b.Font = New-Object System.Drawing.Font('Segoe UI', 9.75)
    if ($Action) { $b.Add_Click($Action) }
    return $b
}
function New-Label([string]$Text, [float]$Size = 9.75, [string]$Style = 'Regular', $Color = $null) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $Text
    $l.UseMnemonic = $false
    $l.AutoSize = $true
    $l.BackColor = $cWhite
    $l.Font = New-Object System.Drawing.Font('Segoe UI', $Size, [System.Drawing.FontStyle]$Style)
    if ($Color) { $l.ForeColor = $Color } else { $l.ForeColor = $cText }
    return $l
}
function New-Card {
    $c = New-Object EFCard
    $c.BackColor = $cWhite
    $form.Controls.Add($c)
    return $c
}

# ---------------------------------------------------------------- header
$header = New-Object System.Windows.Forms.Panel
$header.BackColor = $cWhite
$form.Controls.Add($header)
$accent = New-Object System.Windows.Forms.Panel
$accent.BackColor = $EFRed
$header.Controls.Add($accent)

if ($script:LogoPath) {
    $logoBox = New-Object System.Windows.Forms.PictureBox
    $logoBox.Image = [System.Drawing.Image]::FromFile($script:LogoPath)
    $logoBox.SizeMode = 'Zoom'
    $logoBox.Size = New-Object System.Drawing.Size(178, 48)
    $logoBox.Location = New-Object System.Drawing.Point(22, 13)
    $header.Controls.Add($logoBox)
    $titleX = 214
} else {
    $logoText = New-Label 'ELECTRONIC FIX' 17 'Bold' $EFRed
    $logoText.Location = New-Object System.Drawing.Point(20, 18)
    $header.Controls.Add($logoText)
    $titleX = 232
}
$titleLbl = New-Label 'PC Checkup' 15 'Regular' ([System.Drawing.Color]::FromArgb(58, 63, 69))
$titleLbl.Location = New-Object System.Drawing.Point($titleX, 22)
$header.Controls.Add($titleLbl)

# search box (Ctrl+K)
$searchCard = New-Object EFCard
$searchCard.FillColor = $cSoft
$searchCard.BorderColor = $cSoft
$searchCard.BackColor = $cSoft
$searchCard.Radius = 9
$header.Controls.Add($searchCard)
$searchIcon = New-Object System.Windows.Forms.Label
$searchIcon.BackColor = $cSoft
$searchIcon.ForeColor = $cMuted
$searchIcon.TextAlign = 'MiddleCenter'
$iconFont = [EFIcons]::Get(11)
if ($iconFont) { $searchIcon.Font = $iconFont; $searchIcon.Text = [string][char]0xE721 } else { $searchIcon.Text = '' }
$searchCard.Controls.Add($searchIcon)
$searchBox = New-Object System.Windows.Forms.TextBox
$searchBox.BorderStyle = 'None'
$searchBox.BackColor = $cSoft
$searchBox.Font = New-Object System.Drawing.Font('Segoe UI', 10.5)
$searchCard.Controls.Add($searchBox)
$searchList = New-Object System.Windows.Forms.ListBox
$searchList.Font = New-Object System.Drawing.Font('Segoe UI', 10)
$searchList.BorderStyle = 'FixedSingle'
$searchList.IntegralHeight = $true
$searchList.Visible = $false
$form.Controls.Add($searchList)

$netDot = New-Object EFStatusDot
$netDot.Font = New-Object System.Drawing.Font('Segoe UI', 9.75, [System.Drawing.FontStyle]::Bold)
$netDot.SetState([System.Drawing.Color]::FromArgb(176, 181, 187), 'Checking internet...', $cMuted)
$header.Controls.Add($netDot)

# Not shown: kept empty so reports and before/after use the computer name
$customerLabel = New-Object System.Windows.Forms.Label
$ticketBox = New-Object System.Windows.Forms.TextBox

$layoutHeader = {
    $w = $form.ClientSize.Width
    $header.SetBounds(0, 0, $w, 76)
    $accent.SetBounds(0, 73, $w, 3)
    $netDot.SetBounds($w - 24 - 250, 24, 250, 26)
    $sx = $titleLbl.Right + 36
    $sw = [int][math]::Min(420, $netDot.Left - 24 - $sx)
    $searchCard.SetBounds($sx, 19, [math]::Max(200, $sw), 36)
    $searchIcon.SetBounds(8, 6, 22, 24)
    $searchBox.SetBounds(34, 8, $searchCard.Width - 44, 22)
}

# ---------------------------------------------------------------- left navigation
$nav = New-Object EFNav
$nav.Font = $form.Font
$nav.Accent = $EFRed
$script:NavPages = @('Check', 'Fix', 'Hardware', 'Tools', 'Settings')
$nav.AddItem('Check', [string][char]0xE9D9, $false)
$nav.AddItem('Fix', [string][char]0xE90F, $false)
$nav.AddItem('Hardware', [string][char]0xE7F8, $false)
$nav.AddItem('Tools', [string][char]0xE71D, $false)
$nav.AddItem('Settings', [string][char]0xE713, $true)
$form.Controls.Add($nav)

# ---------------------------------------------------------------- step bar
$stepCard = New-Card
$stepBar = New-Object EFStepBar
$stepBar.Font = $form.Font
$stepBar.Steps = [string[]]@('Diagnose', 'Fix', 'Re-check', 'Report')
$stepBar.Hints = [string[]]@('Run the checkup', 'Repairs and clean-up', 'Run it again: before / after', 'Save customer + tech reports')
$stepCard.Controls.Add($stepBar)
$script:StepDone = @($false, $false, $false, $false)
function Update-Steps {
    $st = @(0, 0, 0, 0)
    $cur = -1
    for ($i = 0; $i -lt 4; $i++) {
        if ($script:StepDone[$i]) { $st[$i] = 2 } elseif ($cur -lt 0) { $cur = $i; $st[$i] = 1 }
    }
    $stepBar.SetStates([int[]]$st)
}

# ---------------------------------------------------------------- cards
$leftCard = New-Card
$rightCard = New-Card
$pageTitle = New-Label '' 14 'Bold'
$leftCard.Controls.Add($pageTitle)
$pageSub = New-Label '' 9 'Regular' $cMuted
$leftCard.Controls.Add($pageSub)

function New-Page {
    $p = New-Object System.Windows.Forms.Panel
    $p.BackColor = $cWhite
    $p.AutoScroll = $true
    $p.Visible = $false
    $leftCard.Controls.Add($p)
    return $p
}
$script:Pages = [ordered]@{}
foreach ($pn in 'Check', 'Fix', 'Hardware', 'Tools', 'Malware', 'Settings') { $script:Pages[$pn] = New-Page }
$tabCheck = $script:Pages['Check']

function New-Caption($Parent, [string]$Text, [int]$Y) {
    $l = New-Label $Text.ToUpper() 8.25 'Bold' ([System.Drawing.Color]::FromArgb(138, 144, 151))
    $l.Location = New-Object System.Drawing.Point(4, $Y)
    $Parent.Controls.Add($l)
    return $l
}

# ---------------------------------------------------------------- actions (one list for buttons, pins and search)
$script:ActionMap = [ordered]@{}
$script:ActionKeys = @{}
function Register-Action([string]$Name, [scriptblock]$Action, [string]$Keys = '') {
    $script:ActionMap[$Name] = $Action
    $script:ActionKeys[$Name] = $Keys
}

$hwList = @(
    ,@('Keyboard test', { Show-KeyboardTest }, 'keys typing')
    ,@('Screen / dead pixel test', { Show-ScreenTest }, 'display lcd monitor pixels')
    ,@('Webcam and microphone test', { Show-CamMicTest }, 'camera webcam mic microphone audio')
    ,@('Speaker test (left / right)', { Show-SpeakerTest }, 'sound audio speakers')
    ,@('USB port test', { Show-UsbTest }, 'usb ports')
    ,@('Touchpad / touchscreen test', { Show-TouchTest }, 'mouse touchpad trackpad touch')
    ,@('GPU stress test (graphics card)', { Show-GpuStressTest }, 'video gpu graphics')
    ,@('Battery drain test (laptops)', { try { Show-BatteryDrainTest } catch { [EFPower]::KeepAwake($false); throw } }, 'battery laptop')
    ,@('Stress test (CPU at 100% + temps)', { Show-StressTest }, 'cpu heat overheating fan temperature')
)
foreach ($h in $hwList) { Register-Action $h[0] $h[1] $h[2] }

$script:FixSections = [ordered]@{
    'Start here'         = @('FULL SERVICE (one click)', 'Overnight mode...', 'Create restore point', 'Fix all safe issues (from the checkup)')
    'Speed & clean-up'   = @('Startup apps...', 'Cleaner (temp files, browser cache)...', 'Remove programs / bloatware...', 'Turn off ads, tips and pop-ups...', 'Power plan: Balanced')
    'Malware & browsers' = @('Malware cleanup...', 'Malware hiding places...', 'Remove browser extensions...', 'Reset browsers (hijacked search)')
    'Windows repair'     = @('Install Windows updates', 'Find and install missing drivers', 'Windows repairs (clock, printing, sound...)', 'System file repair (DISM + SFC)', 'Drive repair (errors, optimize, old Windows)', 'Fix Windows Update', 'Explain blue screen crashes')
    'Network'            = @('Network troubleshooter', 'Flush DNS', 'Reset network')
}
$script:ToolSections = [ordered]@{
    'Pickup'        = @('Quality check before pickup', 'Counter screen for the customer', 'Print service sticker...', 'Clean exit (remove our leftovers)')
    'Shop setup'    = @('Set up this PC as the shop label printer...')
    'Customer data' = @('Back up customer data...', 'Restore from backup...')
    'Software'      = @('Install apps...', 'Update everything')
    'Windows'       = @('Before-reinstall rescue...', 'Reset or reinstall Windows...', 'After reinstall: put things back...', 'Memory test (restarts PC)', 'Add Electronic Fix to Windows...')
    'This tool'     = @('Check for tool updates', 'Settings (prices, apps, shop info)')
}

Register-Action 'FULL SERVICE (one click)' { Invoke-FullService } 'everything one click full service tune up'
Register-Action 'Quality check before pickup' { Invoke-QualityCheck } 'quality check qc pickup ready handover'
Register-Action 'Counter screen for the customer' { Show-CounterScreen } 'counter screen customer show summary pickup'
Register-Action 'Print service sticker...' { Show-ServiceSticker } 'sticker label print warranty dymo brother'
Register-Action 'Set up this PC as the shop label printer...' { Show-LabelPrinterSetup } 'dymo label printer share network shop setup sticker'
Register-Action 'Clean exit (remove our leftovers)' { Invoke-CleanExit } 'clean exit leftovers remove tool traces'
Register-Action 'Overnight mode...' { Show-OvernightMode } 'overnight night unattended updates restart memory test defender full scan'
Register-Action 'Before-reinstall rescue...' { Show-RescueSheet } 'rescue reinstall reset product key bitlocker wifi passwords office printers'
Register-Action 'After reinstall: put things back...' { Show-RescueRestore } 'restore reinstall wifi apps programs put back'
Register-Action 'Create restore point' $FixRestorePoint 'restore point backup undo'
Register-Action 'Fix all safe issues (from the checkup)' { Invoke-FixAllSafe } 'fix all safe'
Register-Action 'Startup apps...' { Show-StartupManager } 'slow boot startup'
Register-Action 'Cleaner (temp files, browser cache)...' { Show-Cleaner } 'junk temp space disk clean cache'
Register-Action 'Remove programs / bloatware...' { Show-Uninstaller } 'uninstall bloat programs remove'
Register-Action 'Turn off ads, tips and pop-ups...' { Show-Tweaks } 'ads tips popups notifications'
Register-Action 'Power plan: Balanced' $FixPower 'power plan balanced'
Register-Action 'Malware cleanup...' { Select-Page 'Malware' } 'virus malware adware rkill adwcleaner defender safety scanner'
Register-Action 'Malware hiding places...' { Show-PersistenceCleanup } 'malware persistence scheduled tasks run keys'
Register-Action 'Remove browser extensions...' { Show-ExtensionRemover } 'browser extensions chrome edge addons'
Register-Action 'Reset browsers (hijacked search)' { Invoke-BrowserReset } 'browser hijack search homepage chrome edge'
Register-Action 'Install Windows updates' { Show-WuInstaller 'Software' } 'windows update patch'
Register-Action 'Find and install missing drivers' { Show-WuInstaller 'Driver' } 'driver missing device'
Register-Action 'Windows repairs (clock, printing, sound...)' { Show-RepairsToolkit } 'clock time printer printing sound audio search start menu'
Register-Action 'System file repair (DISM + SFC)' $FixSfc 'sfc dism corrupt system files'
Register-Action 'Drive repair (errors, optimize, old Windows)' { Show-DriveRepair } 'chkdsk disk drive errors optimize windows.old'
Register-Action 'Fix Windows Update' $FixWindowsUpdate 'windows update broken stuck'
Register-Action 'Explain blue screen crashes' { Show-BsodExplainer } 'bsod crash blue screen'
Register-Action 'Network troubleshooter' { Invoke-NetTroubleshooter } 'internet wifi wi-fi no connection dns'
Register-Action 'Flush DNS' $FixDns 'dns internet'
Register-Action 'Reset network' $FixNetwork 'internet winsock tcp ip'
Register-Action 'Back up customer data...' { Show-Backup } 'backup data transfer files'
Register-Action 'Restore from backup...' { Show-Restore } 'restore data transfer files'
Register-Action 'Install apps...' { Show-AppInstaller } 'install chrome apps programs winget'
Register-Action 'Update everything' { Invoke-UpdateEverything } 'update apps programs winget'
Register-Action 'Reset or reinstall Windows...' { Show-ResetHelper } 'reinstall reset fresh windows'
Register-Action 'Memory test (restarts PC)' $FixMemTest 'ram memory test'
Register-Action 'Add Electronic Fix to Windows...' { Show-SupportInfoTool } 'support info shortcut oem about branding'
Register-Action 'Check for tool updates' { Invoke-ToolUpdateCheck $true } 'update tool version'
Register-Action 'Settings (prices, apps, shop info)' { Select-Page 'Settings' } 'settings prices shop phone hours apps'
# malware cleanup steps
Register-Action 'Open RKill page' { Open-RKillPage } 'rkill bleepingcomputer malware'
Register-Action 'Defender quick scan' { Invoke-DefenderQuickScan } 'virus defender scan'
Register-Action 'Defender full scan' { Start-DefenderFullScan } 'virus defender full scan'
Register-Action 'Defender offline scan' { Start-DefenderOfflineScan } 'virus defender offline scan rootkit'
Register-Action 'Microsoft Safety Scanner' { Invoke-SafetyScanner } 'virus microsoft safety scanner second opinion'
Register-Action 'Open AdwCleaner page' { Open-AdwCleanerPage } 'adwcleaner malwarebytes adware'
# main buttons
Register-Action 'Run checkup' { Invoke-Checkup } 'run test scan diagnose'
Register-Action 'Save reports' { Invoke-SaveReports } 'save report customer tech html'
Register-Action 'Copy notes' { Invoke-CopyNotes } 'copy notes clipboard'
Register-Action 'New customer' { Invoke-NewCustomer } 'new clear start over'

# Runs a named action with the busy bar. Returns $true if it finished without an error.
function Invoke-UiAction([string]$Name) {
    if ($script:BusyDepth -gt 0) {
        Set-Status "Please wait - $($script:BusyName) is still running (or press Cancel)."
        return $false
    }
    $sb = $script:ActionMap[$Name]
    if (-not $sb) { return $false }
    Hide-Search
    Start-Busy ($Name.TrimEnd('.'))
    $ok = $true
    try { $null = & $sb }
    catch {
        $ok = $false
        $form.Cursor = [System.Windows.Forms.Cursors]::Default
        if ("$($_.Exception.Message)" -match 'Cancelled') { Add-FixEntry WARN "$($Name.TrimEnd('.')) - cancelled"; Set-Status 'Cancelled.' }
        else { Add-FixEntry WARN "$($Name.TrimEnd('.')) - error: $($_.Exception.Message)" }
    }
    finally { End-Busy }
    return $ok
}

# ---------------------------------------------------------------- pinned favorites
$script:DefaultFavorites = @('FULL SERVICE (one click)', 'Create restore point', 'Fix all safe issues (from the checkup)', 'Malware cleanup...', 'Cleaner (temp files, browser cache)...', 'Startup apps...')
function Get-Favorites {
    $p = $script:Settings.PSObject.Properties['Favorites']
    if ($p) { return @(@($p.Value) | Where-Object { $_ -and $script:ActionMap.Contains([string]$_) }) }
    return $script:DefaultFavorites
}
function Set-SettingValue([string]$Name, $Value) {
    if ($script:Settings.PSObject.Properties[$Name]) { $script:Settings.$Name = $Value }
    else { $script:Settings | Add-Member -NotePropertyName $Name -NotePropertyValue $Value -Force }
}
function Switch-Favorite([string]$Name) {
    $fav = [System.Collections.ArrayList]@(Get-Favorites)
    if ($fav -contains $Name) { $fav.Remove($Name); Set-Status "Unpinned: $Name" } else { [void]$fav.Add($Name); Set-Status "Pinned to the top of Fix: $Name" }
    Set-SettingValue 'Favorites' @($fav)
    Save-Settings
    $rebuildTimer.Start()
}
# rebuild after the right-click menu has closed
$rebuildTimer = New-Object System.Windows.Forms.Timer
$rebuildTimer.Interval = 60
$rebuildTimer.Add_Tick({ $rebuildTimer.Stop(); Build-FixPage; Build-ToolsPage; Build-HardwarePage; Build-SearchIndex })

# ---------------------------------------------------------------- page building
function New-ActionButton($Parent, [string]$Name, [int]$Y, [int]$Width) {
    $b = New-EFButton ($Name.Trim()) $null
    $b.AlignLeft = $true
    $b.Tag = $Name
    $b.SetBounds(2, $Y, $Width, 36)
    if ($Name -eq 'FULL SERVICE (one click)') { $b.SetPrimary($EFRed); $b.AlignLeft = $true }
    $b.Add_Click({ [void](Invoke-UiAction ([string]$this.Tag)) })
    $menu = New-Object System.Windows.Forms.ContextMenuStrip
    $pinned = (Get-Favorites) -contains $Name
    $label = 'Pin to the top of Fix'; if ($pinned) { $label = 'Unpin' }
    $mi = $menu.Items.Add($label)
    $mi.Tag = $Name
    $mi.Add_Click({ Switch-Favorite ([string]$this.Tag) })
    $b.ContextMenuStrip = $menu
    $Parent.Controls.Add($b)
    return $b
}
function Get-PageWidth($Page) { return [math]::Max(220, $Page.Width - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth - 8) }

function Build-SectionPage($Page, $Sections, [switch]$WithPins) {
    $Page.SuspendLayout()
    foreach ($c in @($Page.Controls)) { $Page.Controls.Remove($c); $c.Dispose() }
    $w = Get-PageWidth $Page
    $y = 2
    if ($WithPins) {
        $fav = @(Get-Favorites)
        [void](New-Caption $Page 'Pinned' $y); $y += 24
        if ($fav.Count -eq 0) {
            $l = New-Label 'Right-click any button to pin it here.' 9 'Regular' $cMuted
            $l.Location = New-Object System.Drawing.Point(4, $y); $Page.Controls.Add($l); $y += 30
        }
        foreach ($n in $fav) { [void](New-ActionButton $Page $n $y $w); $y += 42 }
        $y += 8
    }
    foreach ($sec in $Sections.Keys) {
        [void](New-Caption $Page $sec $y); $y += 24
        foreach ($n in $Sections[$sec]) { [void](New-ActionButton $Page $n $y $w); $y += 42 }
        $y += 8
    }
    $Page.ResumeLayout()
}
function Build-FixPage { Build-SectionPage $script:Pages['Fix'] $script:FixSections -WithPins }
function Build-ToolsPage { Build-SectionPage $script:Pages['Tools'] $script:ToolSections }
function Build-HardwarePage {
    $hwSections = [ordered]@{ 'Mark each test pass or fail' = @($hwList | ForEach-Object { $_[0] }) }
    Build-SectionPage $script:Pages['Hardware'] $hwSections
}

# ---- Check page: visit type + tests
$rbIn = New-Object System.Windows.Forms.RadioButton
$rbIn.Checked = $true
$rbOut = New-Object System.Windows.Forms.RadioButton
$rbRefurb = New-Object System.Windows.Forms.RadioButton
[void](New-Caption $tabCheck 'Visit' 2)
$modeButtons = @()
foreach ($m in @(@('Check-in', $rbIn), @('Pickup', $rbOut), @('Refurb', $rbRefurb))) {
    $b = New-EFButton $m[0] $null
    $b.FillColor = $cWhite
    $b.HoverColor = [System.Drawing.Color]::FromArgb(248, 249, 250)
    $b.BorderColor = $cLine
    $b.TextColor = [System.Drawing.Color]::FromArgb(91, 97, 104)
    $b.SelectedFill = [System.Drawing.Color]::FromArgb(253, 241, 241)
    $b.SelectedText = $EFRed
    $b.SelectedBorder = $EFRed
    $b.Tag = $m[1]
    $tabCheck.Controls.Add($b)
    $modeButtons += $b
}
function Set-Mode($Radio) {
    foreach ($r in @($rbIn, $rbOut, $rbRefurb)) { $r.Checked = ($r -eq $Radio) }
    foreach ($b in $modeButtons) { $b.Selected = ($b.Tag -eq $Radio); $b.Invalidate() }
    if ($Radio -eq $rbRefurb) { foreach ($bx in $boxes) { $bx.Checked = $true } }
}
foreach ($b in $modeButtons) { $b.Add_Click({ Set-Mode $this.Tag }) }

[void](New-Caption $tabCheck 'Automatic tests' 72)
$y = 96
$boxes = @()
foreach ($k in $tests.Keys) {
    $cb = New-Object System.Windows.Forms.CheckBox
    $cb.Text = $k
    $cb.UseMnemonic = $false
    $cb.Tag = $tests[$k]
    $cb.Checked = ($tests[$k] -ne 'Test-DiskSpeed' -and $tests[$k] -ne 'Test-RefurbReady')
    $cb.AutoSize = $true
    $cb.BackColor = $cWhite
    $cb.Font = New-Object System.Drawing.Font('Segoe UI', 10)
    $cb.ForeColor = [System.Drawing.Color]::FromArgb(51, 56, 61)
    $cb.Cursor = [System.Windows.Forms.Cursors]::Hand
    $cb.Location = New-Object System.Drawing.Point(4, $y)
    $tabCheck.Controls.Add($cb)
    $boxes += $cb
    $y += 28
}
foreach ($lk in @(@('Select all', 4, $true), @('Select none', 84, $false))) {
    $l = New-Object System.Windows.Forms.LinkLabel
    $l.Text = $lk[0]
    $l.AutoSize = $true
    $l.BackColor = $cWhite
    $l.LinkColor = $EFRed
    $l.ActiveLinkColor = $EFRed
    $l.LinkBehavior = 'HoverUnderline'
    $l.Location = New-Object System.Drawing.Point($lk[1], ($y + 4))
    $l.Tag = $lk[2]
    $l.Add_LinkClicked({ foreach ($b in $boxes) { $b.Checked = [bool]$this.Tag } })
    $tabCheck.Controls.Add($l)
}

# ---- Malware cleanup page: guided steps with ticks
$script:MalwareChecks = @()
function Build-MalwarePage {
    $pg = $script:Pages['Malware']
    $old = @($script:MalwareChecks | ForEach-Object { $_.Checked })
    $pg.SuspendLayout()
    foreach ($c in @($pg.Controls)) { $pg.Controls.Remove($c); $c.Dispose() }
    $w = Get-PageWidth $pg
    $back = New-Object System.Windows.Forms.LinkLabel
    $back.Text = [string][char]0x2039 + ' Back to Fix'
    $back.AutoSize = $true; $back.BackColor = $cWhite
    $back.LinkColor = $EFRed; $back.ActiveLinkColor = $EFRed; $back.LinkBehavior = 'HoverUnderline'
    $back.Location = New-Object System.Drawing.Point(4, 2)
    $back.Add_LinkClicked({ Select-Page 'Fix' })
    $pg.Controls.Add($back)
    $steps = @(
        ,@('RKill (BleepingComputer)', 'Stops malware that is running right now so the scanners can work. Run it, then scan straight away - do not restart.', @(,@('Open RKill page', $false)))
        ,@('Microsoft Defender scan', 'Updates virus definitions, scans and removes threats. Quick scan takes 5-15 minutes.', @(@('Defender quick scan', $true), @('Defender full scan', $true), @('Defender offline scan', $true)))
        ,@('Microsoft Safety Scanner', 'A second opinion from Microsoft. Downloads about 200 MB, then scans for 10-30 minutes.', @(,@('Microsoft Safety Scanner', $true)))
        ,@('Malwarebytes AdwCleaner', 'Adware, junk toolbars and browser hijackers. Run it yourself and review what it finds before cleaning.', @(,@('Open AdwCleaner page', $false)))
        ,@('Hiding places and browsers', 'Removes what brings malware back after a restart, bad browser extensions and hijacked search pages.', @(@('Malware hiding places...', $true), @('Remove browser extensions...', $true), @('Reset browsers (hijacked search)', $true)))
    )
    $short = @{ 'Open RKill page' = 'Open RKill page'; 'Defender quick scan' = 'Quick scan'; 'Defender full scan' = 'Full scan'; 'Defender offline scan' = 'Offline scan'
        'Microsoft Safety Scanner' = 'Run Safety Scanner'; 'Open AdwCleaner page' = 'Open AdwCleaner page'; 'Malware hiding places...' = 'Hiding places'
        'Remove browser extensions...' = 'Extensions'; 'Reset browsers (hijacked search)' = 'Reset browsers' }
    $script:MalwareChecks = @()
    $y = 30
    $btnFont = New-Object System.Drawing.Font('Segoe UI', 9)
    for ($i = 0; $i -lt $steps.Count; $i++) {
        $st = $steps[$i]
        $cb = New-Object System.Windows.Forms.CheckBox
        $cb.Text = "$($i + 1).  $($st[0])"
        $cb.UseMnemonic = $false
        $cb.AutoSize = $true; $cb.BackColor = $cWhite
        $cb.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
        $cb.Location = New-Object System.Drawing.Point(4, $y)
        if ($i -lt $old.Count) { $cb.Checked = [bool]$old[$i] }
        $pg.Controls.Add($cb)
        $script:MalwareChecks += $cb
        $y += 28
        $d = New-Label $st[1] 9 'Regular' $cMuted
        $d.AutoSize = $false
        $hgt = [System.Windows.Forms.TextRenderer]::MeasureText($st[1], $d.Font, (New-Object System.Drawing.Size(($w - 24), 0)), [System.Windows.Forms.TextFormatFlags]::WordBreak).Height
        $d.SetBounds(24, $y, $w - 22, $hgt + 2)
        $pg.Controls.Add($d)
        $y += $hgt + 6
        $x = 24
        foreach ($bt in $st[2]) {
            $txt = $short[$bt[0]]
            $bw = [System.Windows.Forms.TextRenderer]::MeasureText($txt, $btnFont).Width + 26
            if ($x + $bw -gt $w + 2) { $x = 24; $y += 36 }
            $b = New-EFButton $txt $null
            $b.Font = $btnFont
            $b.Tag = [pscustomobject]@{ Name = $bt[0]; Step = $i; Tick = [bool]$bt[1] }
            $b.SetBounds($x, $y, $bw, 30)
            $b.Add_Click({
                $t = $this.Tag
                $res = @(Invoke-UiAction $t.Name)
                $ok = ($res.Count -gt 0 -and $res[-1] -eq $true)
                if ($ok -and $t.Tick -and $t.Step -lt $script:MalwareChecks.Count) { $script:MalwareChecks[$t.Step].Checked = $true }
            })
            $pg.Controls.Add($b)
            $x += $bw + 6
        }
        $y += 46
    }
    $tip = New-Label 'Tick RKill and AdwCleaner yourself once you have run them.' 8.5 'Regular' $cMuted
    $tip.Location = New-Object System.Drawing.Point(4, $y)
    $pg.Controls.Add($tip)
    $pg.ResumeLayout()
}

# ---- Settings page: shop info, report options, prices
$script:SettingsFields = @{}
function Build-SettingsPage {
    $pg = $script:Pages['Settings']
    $pg.SuspendLayout()
    foreach ($c in @($pg.Controls)) { $pg.Controls.Remove($c); $c.Dispose() }
    $w = Get-PageWidth $pg
    $script:SettingsFields = @{}
    $y = 2
    [void](New-Caption $pg 'Shop' $y); $y += 24
    foreach ($f in @(@('ShopName', 'Shop name'), @('ShopPhone', 'Phone'), @('ShopWebsite', 'Website'), @('ShopHours', 'Hours'), @('WarrantyDays', 'Warranty days (for service stickers)'))) {
        $l = New-Label $f[1] 9 'Regular' $cMuted
        $l.Location = New-Object System.Drawing.Point(4, $y); $pg.Controls.Add($l); $y += 20
        $t = New-Object System.Windows.Forms.TextBox
        $t.Font = New-Object System.Drawing.Font('Segoe UI', 10)
        $t.Text = [string]$script:Settings.($f[0])
        $t.SetBounds(4, $y, $w - 4, 26); $pg.Controls.Add($t); $y += 34
        $script:SettingsFields[$f[0]] = $t
    }
    $y += 4
    [void](New-Caption $pg 'Reports and full service' $y); $y += 24
    foreach ($f in @(@('ShowRecommendationsOnCustomerReport', 'Show suggested repairs with prices on the customer report', $false),
                     @('FullServiceAddSupportInfo', 'Full service adds Electronic Fix support info and desktop shortcut', $true))) {
        $cb = New-Object System.Windows.Forms.CheckBox
        $cb.Text = $f[1]; $cb.UseMnemonic = $false; $cb.BackColor = $cWhite
        $cb.AutoSize = $false; $cb.SetBounds(4, $y, $w - 4, 40)
        $cb.CheckAlign = 'TopLeft'; $cb.TextAlign = 'TopLeft'
        $v = $script:Settings.PSObject.Properties[$f[0]]
        if ($v) { $cb.Checked = [bool]$v.Value } else { $cb.Checked = [bool]$f[2] }
        $pg.Controls.Add($cb); $y += 44
        $script:SettingsFields[$f[0]] = $cb
    }
    $y += 4
    [void](New-Caption $pg 'Prices (shown with suggestions)' $y); $y += 24
    $grid = New-Object System.Windows.Forms.DataGridView
    $grid.BackgroundColor = $cWhite
    $grid.BorderStyle = 'FixedSingle'
    $grid.RowHeadersVisible = $false
    $grid.AllowUserToResizeRows = $false
    $grid.AutoSizeColumnsMode = 'Fill'
    $grid.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    [void]$grid.Columns.Add('Item', 'Repair / upgrade')
    [void]$grid.Columns.Add('Price', 'Price')
    $grid.Columns[0].FillWeight = 70; $grid.Columns[1].FillWeight = 30
    if ($script:Settings.Prices) { foreach ($pp in $script:Settings.Prices.PSObject.Properties) { [void]$grid.Rows.Add([string]$pp.Name, [string]$pp.Value) } }
    $grid.SetBounds(4, $y, $w - 4, 230); $pg.Controls.Add($grid); $y += 240
    $script:SettingsFields['Prices'] = $grid
    [void](New-Caption $pg 'Advanced' $y); $y += 24
    $l = New-Label 'Tool update address' 9 'Regular' $cMuted
    $l.Location = New-Object System.Drawing.Point(4, $y); $pg.Controls.Add($l); $y += 20
    $t = New-Object System.Windows.Forms.TextBox
    $t.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $t.Text = [string]$script:Settings.UpdateUrl
    $t.SetBounds(4, $y, $w - 4, 24); $pg.Controls.Add($t); $y += 34
    $script:SettingsFields['UpdateUrl'] = $t
    $l2 = New-Label 'Shop label printer (filled in by the setup on the shop PC)' 9 'Regular' $cMuted
    $l2.Location = New-Object System.Drawing.Point(4, $y); $pg.Controls.Add($l2); $y += 20
    $t2 = New-Object System.Windows.Forms.TextBox
    $t2.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $t2.Text = Get-LabelSetting 'StickerPrinter'
    $t2.SetBounds(4, $y, $w - 4, 24); $pg.Controls.Add($t2); $y += 34
    $script:SettingsFields['StickerPrinter'] = $t2
    $adv = New-EFButton 'Edit app and startup lists (settings file)...' $null
    $adv.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $adv.SetBounds(4, $y, $w - 4, 32)
    $adv.Add_Click({
        Start-Process notepad.exe -ArgumentList ('"' + $script:SettingsPath + '"') -Wait
        Read-Settings; Build-SettingsPage; Set-Status 'Settings reloaded from the file.'
    })
    $pg.Controls.Add($adv); $y += 44
    $save = New-EFButton 'Save settings' $null
    $save.SetPrimary($EFRed)
    $save.SetBounds(4, $y, [int](($w - 10) * 0.6), 38)
    $save.Add_Click({ Save-SettingsPage })
    $pg.Controls.Add($save)
    $undo = New-EFButton 'Undo changes' $null
    $undo.SetBounds($save.Right + 6, $y, $w - $save.Width - 6, 38)
    $undo.Add_Click({ Read-Settings; Build-SettingsPage; Set-Status 'Changes undone.' })
    $pg.Controls.Add($undo)
    $y += 50
    $pad = New-Object System.Windows.Forms.Label
    $pad.SetBounds(0, $y, 10, 10); $pg.Controls.Add($pad)
    $pg.ResumeLayout()
}
function Save-SettingsPage {
    try {
        foreach ($k in 'ShopName', 'ShopPhone', 'ShopWebsite', 'ShopHours', 'UpdateUrl', 'StickerPrinter') { Set-SettingValue $k ($script:SettingsFields[$k].Text.Trim()) }
        $wd = 0
        if ([int]::TryParse($script:SettingsFields['WarrantyDays'].Text.Trim(), [ref]$wd) -and $wd -ge 0) { Set-SettingValue 'WarrantyDays' $wd }
        foreach ($k in 'ShowRecommendationsOnCustomerReport', 'FullServiceAddSupportInfo') { Set-SettingValue $k ([bool]$script:SettingsFields[$k].Checked) }
        $grid = $script:SettingsFields['Prices']
        [void]$grid.EndEdit()
        $prices = [ordered]@{}
        foreach ($r in $grid.Rows) {
            if ($r.IsNewRow) { continue }
            $item = ([string]$r.Cells[0].Value).Trim()
            if ($item) { $prices[$item] = ([string]$r.Cells[1].Value).Trim() }
        }
        Set-SettingValue 'Prices' ([pscustomobject]$prices)
        Save-Settings
        Read-Settings
        Set-Status 'Settings saved.'
    } catch { Set-Status "Could not save settings: $($_.Exception.Message)" }
}

# ---- page switching
$script:PageInfo = @{
    'Check'    = @('Check', 'Pick the visit, tick the tests, then run.')
    'Fix'      = @('Fix', 'Right-click any button to pin it to the top.')
    'Hardware' = @('Hardware', 'Each test asks you to mark it pass or fail.')
    'Tools'    = @('Tools', 'Data, software and Windows tools.')
    'Malware'  = @('Malware cleanup', 'Work down the list. Ticks show what is done.')
    'Settings' = @('Settings', 'Shop details, report options and prices.')
}
$script:CurrentPage = 'Check'
function Select-Page([string]$Name) {
    if (-not $script:Pages.Contains($Name)) { return }
    $script:CurrentPage = $Name
    foreach ($k in $script:Pages.Keys) { $script:Pages[$k].Visible = ($k -eq $Name) }
    $pageTitle.Text = $script:PageInfo[$Name][0]
    $pageSub.Text = $script:PageInfo[$Name][1]
    $navName = $Name; if ($Name -eq 'Malware') { $navName = 'Fix' }
    $nav.SelectItem([array]::IndexOf($script:NavPages, $navName))
    $runBtn.Visible = ($Name -eq 'Check')
    if ($Name -eq 'Settings') { Build-SettingsPage }
    & $layoutLeft
}
function Show-Page([string]$Name) {
    $map = @{ 'Tests' = 'Check'; 'Fixes' = 'Fix' }
    if ($map.ContainsKey($Name)) { $Name = $map[$Name] }
    Select-Page $Name
}
$nav.Add_ItemClicked({ Select-Page $script:NavPages[$nav.ClickedIndex] })

# bottom of the left card
$runBtn = New-EFButton 'Run checkup' $null
$runBtn.SetPrimary($EFRed)
$runBtn.Radius = 10
$runBtn.Font = New-Object System.Drawing.Font('Segoe UI', 11)
$runBtn.Add_Click({ [void](Invoke-UiAction 'Run checkup') })
$leftCard.Controls.Add($runBtn)
$saveBtn = New-EFButton 'Save reports' $null
$saveBtn.Add_Click({ [void](Invoke-UiAction 'Save reports') })
$leftCard.Controls.Add($saveBtn)
$copyBtn = New-EFButton 'Copy notes' $null
$copyBtn.Add_Click({ [void](Invoke-UiAction 'Copy notes') })
$leftCard.Controls.Add($copyBtn)
$newBtn = New-EFButton 'New' $null
$newBtn.Add_Click({ [void](Invoke-UiAction 'New customer') })
$leftCard.Controls.Add($newBtn)

$layoutLeft = {
    $pad = 14; $W = $leftCard.Width; $H = $leftCard.Height; $inner = $W - 2 * $pad
    $pageTitle.Location = New-Object System.Drawing.Point(($pad + 2), 12)
    $pageSub.Location = New-Object System.Drawing.Point(($pad + 3), 42)
    $fTop = $H - $pad - 36
    $w1 = [int](($inner - 12) * 0.38); $w2 = [int](($inner - 12) * 0.36); $w3 = $inner - 12 - $w1 - $w2
    $saveBtn.SetBounds($pad, $fTop, $w1, 36)
    $copyBtn.SetBounds($pad + $w1 + 6, $fTop, $w2, 36)
    $newBtn.SetBounds($pad + $w1 + $w2 + 12, $fTop, $w3, 36)
    $bottom = $fTop - 10
    if ($runBtn.Visible) { $runBtn.SetBounds($pad, $fTop - 54, $inner, 46); $bottom = $fTop - 64 }
    $pageTop = 72
    foreach ($p in $script:Pages.Values) { $p.SetBounds($pad, $pageTop, $inner + 4, $bottom - $pageTop) }
    $mw = [int](((Get-PageWidth $tabCheck) - 12) / 3)
    for ($i = 0; $i -lt 3; $i++) { $modeButtons[$i].SetBounds(2 + $i * ($mw + 6), 26, $mw, 34) }
}

# ---------------------------------------------------------------- right card: counters + results
$chipFail = New-Object EFChip
$chipFail.FillColor = [System.Drawing.Color]::FromArgb(251, 231, 231); $chipFail.TextColor = [System.Drawing.Color]::FromArgb(180, 35, 35); $chipFail.Caption = 'Problems'
$chipWarn = New-Object EFChip
$chipWarn.FillColor = [System.Drawing.Color]::FromArgb(253, 242, 224); $chipWarn.TextColor = [System.Drawing.Color]::FromArgb(168, 100, 0); $chipWarn.Caption = 'To check'
$chipPass = New-Object EFChip
$chipPass.FillColor = [System.Drawing.Color]::FromArgb(231, 246, 238); $chipPass.TextColor = [System.Drawing.Color]::FromArgb(22, 122, 69); $chipPass.Caption = 'Passed'
$chipFix = New-Object EFChip
$chipFix.FillColor = [System.Drawing.Color]::FromArgb(232, 240, 254); $chipFix.TextColor = [System.Drawing.Color]::FromArgb(29, 78, 196); $chipFix.Caption = 'Fixes done'
$chipFail.Tag = 'FAIL'; $chipWarn.Tag = 'WARN'; $chipPass.Tag = 'PASS'; $chipFix.Tag = 'FIX'
foreach ($c in @($chipFail, $chipWarn, $chipPass, $chipFix)) {
    $rightCard.Controls.Add($c)
    $c.Add_Click({ Set-ResultFilter ([string]$this.Tag) })
}
$chipHealth = New-Object EFChip
$chipHealth.Caption = 'Health score'
$chipHealth.Visible = $false
$chipHealth.Cursor = [System.Windows.Forms.Cursors]::Default
$rightCard.Controls.Add($chipHealth)
$resultsLbl = New-Label 'Results' 9 'Bold' $cMuted
$rightCard.Controls.Add($resultsLbl)
$foldLink = New-Object System.Windows.Forms.LinkLabel
$foldLink.Text = 'Collapse all'
$foldLink.AutoSize = $true; $foldLink.BackColor = $cWhite
$foldLink.LinkColor = $EFRed; $foldLink.ActiveLinkColor = $EFRed; $foldLink.LinkBehavior = 'HoverUnderline'
$foldLink.Add_LinkClicked({
    $collapse = ($foldLink.Text -eq 'Collapse all')
    $out.SetAllCollapsed($collapse)
    if ($collapse) { $foldLink.Text = 'Expand all' } else { $foldLink.Text = 'Collapse all' }
    & $layoutRight
})
$rightCard.Controls.Add($foldLink)
$out = New-Object EFResultList
$rightCard.Controls.Add($out)
$out.Add_RowAction({ Invoke-RowActionUi $out.LastAction })

$layoutRight = {
    $RW = $rightCard.Width; $RH = $rightCard.Height
    $x = 20
    $cw2 = [int][math]::Min([double]124, [math]::Floor(($RW - 40 - 40) / 5))
    foreach ($c in @($chipFail, $chipWarn, $chipPass, $chipFix)) { $c.SetBounds($x, 18, $cw2, 62); $x += $cw2 + 10 }
    $chipHealth.SetBounds($RW - 20 - $cw2 - 16, 18, $cw2 + 16, 62)
    $resultsLbl.Location = New-Object System.Drawing.Point(22, 92)
    $foldLink.Location = New-Object System.Drawing.Point(($RW - 22 - $foldLink.PreferredWidth), 92)
    $out.SetBounds(16, 114, $RW - 32, $RH - 130)
}

# ---------------------------------------------------------------- task bar (bottom)
$taskBar = New-Object System.Windows.Forms.Panel
$taskBar.BackColor = $cWhite
$form.Controls.Add($taskBar)
$taskLine = New-Object System.Windows.Forms.Panel
$taskLine.BackColor = $cLine
$taskBar.Controls.Add($taskLine)
$taskName = New-Label '' 9.5 'Bold' $cText
$taskBar.Controls.Add($taskName)
$statusLabel = New-Label 'Ready.' 9.5 'Regular' ([System.Drawing.Color]::FromArgb(91, 97, 104))
$statusLabel.AutoSize = $false
$statusLabel.AutoEllipsis = $true
$statusLabel.TextAlign = 'MiddleLeft'
$taskBar.Controls.Add($statusLabel)
$progress = New-Object EFProgress
$taskBar.Controls.Add($progress)
$cancelBtn = New-EFButton 'Cancel' $null
$cancelBtn.Enabled = $false
$cancelBtn.Add_Click({
    if ($script:BusyDepth -gt 0) {
        $script:CancelReq = $true
        $cancelBtn.Text = 'Stopping...'
        $cancelBtn.Enabled = $false
        Set-Status 'Stopping - this can take a few seconds...'
    }
})
$taskBar.Controls.Add($cancelBtn)
$monLabel = New-Label '' 9.5 'Regular' $cMuted
$monLabel.AutoSize = $false
$monLabel.TextAlign = 'MiddleRight'
$taskBar.Controls.Add($monLabel)

$layoutTask = {
    $w = $taskBar.Width; $h = $taskBar.Height
    $taskLine.SetBounds(0, 0, $w, 1)
    $monLabel.SetBounds($w - 16 - 290, 12, 290, 24)
    $cancelBtn.SetBounds($monLabel.Left - 16 - 92, 7, 92, 34)
    $progress.SetBounds($cancelBtn.Left - 14 - 180, 21, 180, 6)
    $x = 16
    if ($taskName.Text) { $taskName.Location = New-Object System.Drawing.Point(16, 14); $x = 16 + $taskName.PreferredWidth + 6 }
    $taskName.Visible = [bool]$taskName.Text
    $statusLabel.SetBounds($x, 12, [math]::Max(60, $progress.Left - 20 - $x), 24)
}

# ---------------------------------------------------------------- side panel (questions and messages)
$sidePanel = New-Object EFCard
$sidePanel.BackColor = $cWhite
$sidePanel.BorderColor = [System.Drawing.Color]::FromArgb(196, 200, 206)
$sidePanel.Visible = $false
$form.Controls.Add($sidePanel)
$sideBar = New-Object System.Windows.Forms.Panel
$sideBar.BackColor = $EFRed
$sidePanel.Controls.Add($sideBar)
$sideTitle = New-Label '' 12 'Bold'
$sideTitle.AutoSize = $false
$sideTitle.AutoEllipsis = $true
$sidePanel.Controls.Add($sideTitle)
$sideMsgHost = New-Object System.Windows.Forms.Panel
$sideMsgHost.BackColor = $cWhite
$sideMsgHost.AutoScroll = $true
$sidePanel.Controls.Add($sideMsgHost)
$sideMsg = New-Label '' 10 'Regular' ([System.Drawing.Color]::FromArgb(51, 56, 61))
$sideMsgHost.Controls.Add($sideMsg)
$script:SidePanel = $sidePanel
$script:AskResult = $null

function Show-SidePanelAsk([string]$Text, [string]$Caption, [string]$Buttons, [string]$Icon) {
    $btnSet = switch ($Buttons) {
        'YesNo'            { 'Yes', 'No' }
        'YesNoCancel'      { 'Yes', 'No', 'Cancel' }
        'OKCancel'         { 'OK', 'Cancel' }
        'RetryCancel'      { 'Retry', 'Cancel' }
        'AbortRetryIgnore' { 'Abort', 'Retry', 'Ignore' }
        default            { 'OK' }
    }
    $btnSet = @($btnSet)
    $barColor = $EFRed
    if ($Icon -match 'Warning|Exclamation') { $barColor = [System.Drawing.Color]::FromArgb(224, 138, 0) }
    elseif ($Icon -match 'Information|Asterisk') { $barColor = [System.Drawing.Color]::FromArgb(37, 99, 235) }
    $sideBar.BackColor = $barColor
    $cap = $Caption -replace '^Electronic Fix - ', ''
    if (-not $cap) { $cap = 'Electronic Fix' }
    $sideTitle.Text = $cap
    $sideMsg.Text = $Text

    $pw = 420
    $msgW = $pw - 48
    $sideMsg.AutoSize = $false
    $msgH = [System.Windows.Forms.TextRenderer]::MeasureText($Text, $sideMsg.Font, (New-Object System.Drawing.Size(($msgW - 22), 0)), ([System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix)).Height + 6
    $sideMsg.SetBounds(0, 0, $msgW - 18, $msgH)
    $maxMsg = [math]::Max(120, $rightCard.Height - 150)
    $hostH = [int][math]::Min($msgH + 4, $maxMsg)
    $ph = 18 + 30 + 10 + $hostH + 18 + 38 + 18
    $px = $form.ClientSize.Width - 16 - $pw - 8
    $py = $rightCard.Top + 8
    $sidePanel.SetBounds($px, $py, $pw, $ph)
    $sideBar.SetBounds(1, 14, 4, $ph - 28)
    $sideTitle.SetBounds(24, 18, $pw - 48, 28)
    $sideMsgHost.SetBounds(24, 56, $msgW, $hostH)

    foreach ($c in @($sidePanel.Controls | Where-Object { $_ -is [EFButton] })) { $sidePanel.Controls.Remove($c); $c.Dispose() }
    $bx = $pw - 24
    $made = @{}
    for ($i = $btnSet.Count - 1; $i -ge 0; $i--) {
        $b = New-EFButton $btnSet[$i] $null
        $b.Tag = $btnSet[$i]
        $bw = [math]::Max(92, [System.Windows.Forms.TextRenderer]::MeasureText($btnSet[$i], $b.Font).Width + 30)
        $bx -= $bw
        $b.SetBounds($bx, $ph - 18 - 38, $bw, 38)
        $bx -= 8
        if ($i -eq 0) { $b.SetPrimary($EFRed) }
        $b.Add_Click({ $script:AskResult = [string]$this.Tag })
        $sidePanel.Controls.Add($b)
        $made[$btnSet[$i]] = $b
    }
    $cancelKey = 'OK'
    if ($btnSet -contains 'Cancel') { $cancelKey = 'Cancel' } elseif ($btnSet -contains 'No') { $cancelKey = 'No' }

    $locked = @($nav, $leftCard, $rightCard, $stepCard, $searchCard)
    $script:AskResult = $null
    $sidePanel.Visible = $true
    $sidePanel.BringToFront()
    foreach ($c in $locked) { $c.Enabled = $false }
    $form.AcceptButton = $made[$btnSet[0]]
    $form.CancelButton = $made[$cancelKey]
    [void]$made[$btnSet[0]].Focus()
    try {
        while ($null -eq $script:AskResult -and $form.Visible -and -not $form.IsDisposed) {
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 15
        }
    } finally {
        foreach ($c in $locked) { $c.Enabled = $true }
        $sidePanel.Visible = $false
        $form.AcceptButton = $null
        $form.CancelButton = $null
    }
    $res = $script:AskResult
    if (-not $res) { $res = $cancelKey }
    return [System.Windows.Forms.DialogResult]$res
}

# ---------------------------------------------------------------- search (Ctrl+K)
$script:SearchIndex = @()
$script:SearchHits = @()
$script:PageOfAction = @{}
function Build-SearchIndex {
    $idx = New-Object System.Collections.ArrayList
    foreach ($sec in $script:FixSections.Keys) { foreach ($n in $script:FixSections[$sec]) { $script:PageOfAction[$n] = 'Fix' } }
    foreach ($sec in $script:ToolSections.Keys) { foreach ($n in $script:ToolSections[$sec]) { $script:PageOfAction[$n] = 'Tools' } }
    foreach ($h in $hwList) { $script:PageOfAction[$h[0]] = 'Hardware' }
    foreach ($n in 'Open RKill page', 'Defender quick scan', 'Defender full scan', 'Defender offline scan', 'Microsoft Safety Scanner', 'Open AdwCleaner page') { $script:PageOfAction[$n] = 'Malware' }
    $testKeys = @{
        'Network & speed test' = 'internet wifi wi-fi slow speed ping'; 'Performance / slowness' = 'slow cpu ram memory lag'
        'Drivers (Device Manager)' = 'driver missing device'; 'Battery health' = 'laptop battery'
        'Storage / hard drive' = 'disk ssd hdd space'; 'Detailed drive health' = 'smart disk ssd hdd'
        'Temperatures' = 'heat hot fan overheating'; 'Graphics card (GPU)' = 'video gpu graphics'
        'Malware hiding places' = 'virus malware startup'; 'Bloatware & scam check' = 'bloat scam toolbar'
        'Windows & security' = 'antivirus defender firewall updates activation'; 'Crash history' = 'bsod blue screen crash'
        'Speed score (about 40 sec)' = 'benchmark speed fast slow startup boot time'
    }
    foreach ($cb in $boxes) {
        [void]$idx.Add([pscustomobject]@{ Name = $cb.Text; Kind = 'test'; Page = 'Check'; Ref = $cb; Text = ($cb.Text + ' test check ' + [string]$testKeys[$cb.Text]).ToLower() })
    }
    foreach ($n in $script:ActionMap.Keys) {
        $pg = $script:PageOfAction[$n]
        [void]$idx.Add([pscustomobject]@{ Name = $n; Kind = 'action'; Page = $pg; Ref = $null; Text = ($n + ' ' + [string]$script:ActionKeys[$n]).ToLower() })
    }
    foreach ($pn in $script:PageInfo.Keys) {
        [void]$idx.Add([pscustomobject]@{ Name = "$($script:PageInfo[$pn][0]) page"; Kind = 'page'; Page = $pn; Ref = $null; Text = ("$pn page " + $script:PageInfo[$pn][0]).ToLower() })
    }
    $script:SearchIndex = @($idx)
}
function Hide-Search { if ($searchList.Visible) { $searchList.Visible = $false } }
function Update-Search {
    $q = $searchBox.Text.Trim().ToLower()
    if (-not $q) { Hide-Search; return }
    $words = @($q -split '\s+' | Where-Object { $_ })
    $hits = @()
    foreach ($e in $script:SearchIndex) {
        $all = $true
        foreach ($wd in $words) { if (-not $e.Text.Contains($wd)) { $all = $false; break } }
        if ($all) {
            $rank = 2
            if ($e.Name.ToLower().StartsWith($q)) { $rank = 0 } elseif ($e.Name.ToLower().Contains($q)) { $rank = 1 }
            $hits += [pscustomobject]@{ E = $e; R = $rank }
        }
    }
    $script:SearchHits = @($hits | Sort-Object R, @{ Expression = { $_.E.Name } } | Select-Object -First 9 | ForEach-Object { $_.E })
    $searchList.BeginUpdate()
    $searchList.Items.Clear()
    if ($script:SearchHits.Count -eq 0) { [void]$searchList.Items.Add('  No matches') }
    foreach ($e in $script:SearchHits) {
        $where = switch ($e.Kind) { 'test' { 'Check - tick the test' } 'page' { 'Go to page' } default { if ($e.Page) { "$($e.Page)" } else { 'Main' } } }
        [void]$searchList.Items.Add(("  {0}     -  {1}" -f $e.Name.TrimEnd('.'), $where))
    }
    $searchList.EndUpdate()
    $pt = $form.PointToClient($searchCard.PointToScreen((New-Object System.Drawing.Point(0, 0))))
    $rows = [math]::Max(1, $searchList.Items.Count)
    $searchList.SetBounds($pt.X, $pt.Y + $searchCard.Height + 4, [math]::Max(360, $searchCard.Width), $searchList.ItemHeight * $rows + 6)
    $searchList.Visible = $true
    $searchList.BringToFront()
    if ($script:SearchHits.Count -gt 0) { $searchList.SelectedIndex = 0 }
}
function Invoke-SearchHit([int]$Index) {
    if ($Index -lt 0 -or $Index -ge $script:SearchHits.Count) { return }
    $e = $script:SearchHits[$Index]
    Hide-Search
    $searchBox.Text = ''
    switch ($e.Kind) {
        'test' {
            Select-Page 'Check'
            $e.Ref.Checked = $true
            $tabCheck.ScrollControlIntoView($e.Ref)
            [void]$e.Ref.Focus()
            Set-Status "Ticked '$($e.Name)' - click Run checkup when ready."
        }
        'page' { Select-Page $e.Page }
        default {
            if ($e.Page) { Select-Page $e.Page }
            [void](Invoke-UiAction $e.Name)
        }
    }
}
$searchBox.Add_TextChanged({ Update-Search })
$searchBox.Add_KeyDown({
    if ($_.KeyCode -eq 'Down' -and $searchList.Visible -and $script:SearchHits.Count -gt 0) {
        $searchList.SelectedIndex = [math]::Min($searchList.Items.Count - 1, [math]::Max(0, $searchList.SelectedIndex))
        [void]$searchList.Focus(); $_.Handled = $true
    } elseif ($_.KeyCode -eq 'Enter') {
        $i = 0; if ($searchList.SelectedIndex -ge 0) { $i = $searchList.SelectedIndex }
        Invoke-SearchHit $i; $_.Handled = $true; $_.SuppressKeyPress = $true
    } elseif ($_.KeyCode -eq 'Escape') {
        $searchBox.Text = ''; Hide-Search; [void]$out.Focus(); $_.Handled = $true; $_.SuppressKeyPress = $true
    }
})
$searchList.Add_KeyDown({
    if ($_.KeyCode -eq 'Enter') { Invoke-SearchHit $searchList.SelectedIndex; $_.Handled = $true; $_.SuppressKeyPress = $true }
    elseif ($_.KeyCode -eq 'Escape') { Hide-Search; [void]$searchBox.Focus(); $_.Handled = $true }
    elseif ($_.KeyCode -eq 'Up' -and $searchList.SelectedIndex -le 0) { [void]$searchBox.Focus(); $_.Handled = $true }
})
$searchList.Add_MouseClick({ Invoke-SearchHit $searchList.IndexFromPoint($_.Location) })
$searchHideTimer = New-Object System.Windows.Forms.Timer
$searchHideTimer.Interval = 200
$searchHideTimer.Add_Tick({ $searchHideTimer.Stop(); if (-not $searchList.Focused -and -not $searchBox.Focused) { Hide-Search } })
$searchBox.Add_Leave({ $searchHideTimer.Start() })
$searchList.Add_Leave({ $searchHideTimer.Start() })
$form.Add_KeyDown({
    if ($_.Control -and ($_.KeyCode -eq 'K' -or $_.KeyCode -eq 'F')) {
        if ($searchCard.Enabled) { [void]$searchBox.Focus(); $searchBox.SelectAll() }
        $_.Handled = $true; $_.SuppressKeyPress = $true
    }
})

# ---------------------------------------------------------------- whole-window layout
$layoutBody = {
    $cw = $form.ClientSize.Width; $ch = $form.ClientSize.Height
    & $layoutHeader
    $tbH = 48
    $taskBar.SetBounds(0, $ch - $tbH, $cw, $tbH)
    $navW = 88
    $nav.SetBounds(0, 76, $navW, $ch - 76 - $tbH)
    $x0 = $navW + 16
    $stepCard.SetBounds($x0, 76 + 14, $cw - $x0 - 16, 62)
    $stepBar.SetBounds(4, 4, $stepCard.Width - 8, 54)
    $top = $stepCard.Bottom + 12
    $bottom = $ch - $tbH - 12
    $lw = 316
    $leftCard.SetBounds($x0, $top, $lw, $bottom - $top)
    $rightCard.SetBounds($x0 + $lw + 16, $top, $cw - $x0 - $lw - 32, $bottom - $top)
    & $layoutLeft
    & $layoutRight
    & $layoutTask
    if ($sidePanel.Visible) { $sidePanel.Left = $cw - 16 - $sidePanel.Width - 8 }
    Hide-Search
}
$form.Add_Resize({ & $layoutBody; $form.Invalidate($true) })

# ---------------------------------------------------------------- counters
$script:Cnt = @{ F = 0; W = 0; P = 0; X = 0 }
function Update-Chips {
    $chipFail.SetNumber($script:Cnt.F); $chipWarn.SetNumber($script:Cnt.W)
    $chipPass.SetNumber($script:Cnt.P); $chipFix.SetNumber($script:Cnt.X)
}
function Set-ResultFilter([string]$Status) {
    if ($out.Filter -eq $Status) { $Status = $null }
    $out.Filter = $Status
    foreach ($c in @($chipFail, $chipWarn, $chipPass, $chipFix)) { $c.Selected = ($Status -and $c.Tag -eq $Status); $c.Invalidate() }
    $names = @{ FAIL = 'problems'; WARN = 'items to check'; PASS = 'passed items'; FIX = 'fixes done' }
    if ($Status) { Set-Status "Showing $($names[$Status]) only - click the box again to show everything." }
    else { Set-Status 'Showing everything.' }
}

function Update-HealthChip {
    if ($null -eq $script:HealthScore) { $chipHealth.Visible = $false; return }
    $hs = [int]$script:HealthScore
    if ($hs -ge 80) { $chipHealth.FillColor = [System.Drawing.Color]::FromArgb(231, 246, 238); $chipHealth.TextColor = [System.Drawing.Color]::FromArgb(22, 122, 69) }
    elseif ($hs -ge 60) { $chipHealth.FillColor = [System.Drawing.Color]::FromArgb(253, 242, 224); $chipHealth.TextColor = [System.Drawing.Color]::FromArgb(168, 100, 0) }
    else { $chipHealth.FillColor = [System.Drawing.Color]::FromArgb(251, 231, 231); $chipHealth.TextColor = [System.Drawing.Color]::FromArgb(180, 35, 35) }
    $chipHealth.Caption = "Health: $(Get-HealthWord $hs)"
    $chipHealth.SetNumber($hs)
    $chipHealth.Visible = $true
}

function Clear-Results {
    $script:HealthScore = $null
    $chipHealth.Visible = $false
    if ($out.Filter) { Set-ResultFilter $out.Filter }
    $out.Clear()
    $foldLink.Text = 'Collapse all'
    & $layoutRight
    $script:Cnt = @{ F = 0; W = 0; P = 0; X = 0 }
    Update-Chips
}

# ---------------------------------------------------------------- internet status
$script:Online = $false
function Test-Internet {
    if (-not [System.Net.NetworkInformation.NetworkInterface]::GetIsNetworkAvailable()) { return $false }
    $ping = New-Object System.Net.NetworkInformation.Ping
    foreach ($h in '1.1.1.1', '8.8.8.8') {
        try { if ($ping.Send($h, 700).Status -eq 'Success') { return $true } } catch {}
    }
    return $false
}
function Update-NetStatus {
    $was = $script:Online
    $script:Online = Test-Internet
    if ($script:Online) { $netDot.SetState($cGreen, 'Online', [System.Drawing.Color]::FromArgb(22, 122, 69)) }
    else { $netDot.SetState([System.Drawing.Color]::FromArgb(217, 54, 54), 'Offline - please connect to the internet', [System.Drawing.Color]::FromArgb(180, 35, 35)) }
    if ($was -and -not $script:Online) { Set-Status 'Internet connection lost - downloads, updates and lookups need internet.' }
}
function Assert-Online([string]$What) {
    Update-NetStatus
    if ($script:Online) { return $true }
    [void]$script:Ask.Show("This PC is not connected to the internet.`r`n`r`nConnect to Wi-Fi or plug in a network cable to $What.", 'Electronic Fix - Offline', 'OK', 'Warning')
    return $false
}
$monTimer = New-Object System.Windows.Forms.Timer
$monTimer.Interval = 2000
$monTimer.Add_Tick({ Update-LiveMonitor })

$netTimer = New-Object System.Windows.Forms.Timer
$netTimer.Interval = 6000
$netTimer.Add_Tick({ Update-NetStatus })

# ---------------------------------------------------------------- main actions
function Invoke-RowActionUi([string]$Key) {
    if ($script:BusyDepth -gt 0) { Set-Status "Please wait - $($script:BusyName) is still running (or press Cancel)."; return }
    Start-Busy 'Fix from results'
    try { Invoke-RowAction $Key }
    catch {
        if ("$($_.Exception.Message)" -match 'Cancelled') { Add-FixEntry WARN 'Fix - cancelled' } else { Add-FixEntry WARN "Fix error: $($_.Exception.Message)" }
    }
    finally { End-Busy }
}

function Invoke-CopyNotes {
    if ($script:Report.Count -eq 0 -and $script:HwResults.Count -eq 0 -and $script:FixLog.Count -eq 0) { Set-Status 'Nothing to copy yet.'; return }
    try { [System.Windows.Forms.Clipboard]::SetText((Get-TextSummary)); Set-Status 'Notes copied - paste them into your repair notes.' }
    catch { Set-Status "Could not copy: $($_.Exception.Message)" }
}

function Invoke-Checkup {
    $selected = @($boxes | Where-Object { $_.Checked })
    if ($selected.Count -eq 0) { [void]$script:Ask.Show('Pick at least one test on the Check page.', 'PC Checkup'); Select-Page 'Check'; return }
    Start-Busy 'Checkup'
    $script:InCheckup = $true
    $runBtn.Enabled = $false; $saveBtn.Enabled = $false; $newBtn.Enabled = $false
    try {
        Clear-Results; $script:Report.Clear(); $script:Compare.Clear(); $script:Metrics.Clear()
        $script:BatteryReportHtml = $null; $script:LastHead = ''; $script:Facts = @{}
        $sw = [Diagnostics.Stopwatch]::StartNew()

        $visit = 'Check-in'
        if ($rbOut.Checked) { $visit = 'Pickup' }
        if ($rbRefurb.Checked) { $visit = 'Refurb' }
        Write-Result HEAD ("Checkup - {0} - {1} - {2}" -f $env:COMPUTERNAME, $visit, (Get-Date -Format 'MMM d, yyyy h:mm tt'))
        if ($ticketBox.Text.Trim()) { Write-Result INFO "Ticket #: $($ticketBox.Text.Trim())" }
        if (-not $script:IsAdmin) { Write-Result WARN 'Not running as Administrator - some checks are limited. Use Run-Checkup.bat.' }
        if (-not $script:Online) { Write-Result WARN 'Offline - the speed test and virus definition checks will be skipped or fail' }

        $progress.Busy = $false
        $progress.Maximum = $selected.Count
        $progress.Value = 0
        $done = 0
        foreach ($cb in $selected) {
            if ($script:CancelReq) { Write-Result WARN "Checkup cancelled - $($selected.Count - $done) test(s) skipped"; break }
            Set-Status "Running: $($cb.Text)..."
            try { & $cb.Tag }
            catch { Write-Result WARN "$($cb.Text) check hit an error: $($_.Exception.Message)" }
            $done++
            $progress.Value = $done
        }

        $fails = @($script:Report | Where-Object { $_.Status -eq 'FAIL' }).Count
        $warns = @($script:Report | Where-Object { $_.Status -eq 'WARN' }).Count
        Set-Metric 'Problems found' $fails 'lower'
        Set-Metric 'Warnings' $warns 'lower'
        $script:HealthScore = Get-HealthScore
        Set-Metric 'PC Health Score' $script:HealthScore 'higher'
        Update-HealthChip

        if ($rbOut.Checked) { Compare-Snapshot }

        Write-Result HEAD 'Summary'
        if ($fails -eq 0 -and $warns -eq 0) { Write-Result INFO 'Everything checked out!' }
        else { Write-Result INFO "$fails problem(s) and $warns item(s) to check" }
        Write-Result INFO ("PC Health Score: {0}/100 ({1})" -f $script:HealthScore, (Get-HealthWord $script:HealthScore))
        if ($rbIn.Checked) { Save-Snapshot }

        if ($script:HwResults.Count -gt 0) {
            Write-Line HEAD 'Hardware Tests'
            foreach ($h in $script:HwResults) { Write-Line $h.Status $h.Text }
        }
        if ($script:FixLog.Count -gt 0) {
            Write-Line HEAD 'Work Performed'
            foreach ($x in $script:FixLog) { Write-Line $x.Status $x.Text $x.Action }
        }
        $safe = @(Get-SafeActionsFound)
        if ($safe.Count -gt 0) {
            Write-Line HEAD 'Quick fixes'
            Write-Line INFO "Safe fixes ready: $($safe.Count) - click to fix them all" 'fixall'
        }
        Write-Suggestions
        if ($rbOut.Checked) { $script:StepDone[2] = $true } else { $script:StepDone[0] = $true }
        Update-Steps
        if ($script:CancelReq) { Set-Status 'Checkup stopped early.' }
        elseif ($rbOut.Checked) { Set-Status ("Re-check done in {0:m\:ss} - before / after is in the results. Next: Save reports." -f $sw.Elapsed) }
        else { Set-Status ("Done - {0} tests in {1:m\:ss}. Next: fixes, then Re-check." -f $selected.Count, $sw.Elapsed) }
    } finally {
        $script:InCheckup = $false
        $runBtn.Enabled = $true; $saveBtn.Enabled = $true; $newBtn.Enabled = $true
        End-Busy
    }
}

function Invoke-SaveReports {
    if ($script:Report.Count -eq 0 -and $script:HwResults.Count -eq 0 -and $script:FixLog.Count -eq 0) {
        [void]$script:Ask.Show('Nothing to save yet - run a checkup or a test first.', 'PC Checkup'); return
    }
    try { Save-Reports; $script:StepDone[3] = $true; Update-Steps }
    catch { [void]$script:Ask.Show("Could not save the reports: $($_.Exception.Message)", 'PC Checkup', 'OK', 'Warning') }
}

function Invoke-NewCustomer {
    $r = $script:Ask.Show('Clear everything and start a new customer?', 'PC Checkup', 'YesNo')
    if ("$r" -ne 'Yes') { return }
    $ticketBox.Text = ''
    Set-Mode $rbIn
    $script:Report.Clear(); $script:HwResults.Clear(); $script:FixLog.Clear(); $script:Compare.Clear(); $script:Metrics.Clear()
    $script:BatteryReportHtml = $null; $script:LastHead = ''; $script:Model = ''
    $script:Facts = @{}; $script:CustomerName = ''; $script:TicketDevice = ''; $customerLabel.Text = ''
    $script:StepDone = @($false, $false, $false, $false); Update-Steps
    $script:CleanExitDone = $false
    foreach ($c in $script:MalwareChecks) { $c.Checked = $false }
    Clear-Results
    Show-Welcome
    $progress.Value = 0
    Select-Page 'Check'
    Set-Status 'Ready.'
}

$stepBar.Add_StepClicked({
    switch ($stepBar.ClickedIndex) {
        0 { if (-not $rbRefurb.Checked) { Set-Mode $rbIn }; Select-Page 'Check'; Set-Status 'Tick the tests, then click Run checkup.' }
        1 { Select-Page 'Fix' }
        2 {
            Set-Mode $rbOut
            Select-Page 'Check'
            if ($script:BusyDepth -gt 0) { return }
            $r = $script:Ask.Show("Run the checkup again now as a Pickup?`r`n`r`nThe results will show before / after for this computer.", 'Re-check', 'YesNo', 'Question')
            if ("$r" -eq 'Yes') { [void](Invoke-UiAction 'Run checkup') }
        }
        3 { [void](Invoke-UiAction 'Save reports') }
    }
})

function Show-Welcome {
    $rec = Get-ServiceRecord
    if ($rec) {
        $out.AddHeader('Returning computer')
        $out.AddRow('INFO', 'Serviced by Electronic Fix before', $rec)
        $wl = Get-WarrantyLine
        if ($wl) { $out.AddRow($wl.Status, $wl.Text, 'Check whether today''s problem relates to the earlier repair') }
    }
    $out.AddHeader('Getting started')
    $out.AddRow('INFO', '1. Diagnose', 'Check page: pick Check-in, tick the tests, Run checkup')
    $out.AddRow('INFO', '2. Fix', 'Fix page: make a restore point first, then the fixes')
    $out.AddRow('INFO', '3. Re-check', 'Click Re-check at the top to see before / after')
    $out.AddRow('INFO', '4. Report', 'Click Report at the top to save both reports')
    $out.AddRow('INFO', 'Find any tool fast', 'Press Ctrl+K and type, for example "driver" or "battery"')
    if (-not $script:IsAdmin) { $out.AddRow('WARN', 'Not running as Administrator', 'Start the tool with Run-Checkup.bat for full results') }
}

Update-Steps
Set-Mode $rbIn
& $layoutBody
Build-FixPage
Build-ToolsPage
Build-HardwarePage
Build-MalwarePage
Build-SearchIndex
Select-Page 'Check'
Show-Welcome
$form.Add_Shown({
    $form.Activate()
    & $layoutBody
    try { [EFShell]::SetCue($searchBox, 'Search tools and tests   (Ctrl+K)') } catch {}
    Update-NetStatus
    $netTimer.Start()
    $monTimer.Start()
    if ($script:Online -or ([string]$script:Settings.UpdateUrl -notmatch '^https?://')) {
        try { Invoke-ToolUpdateCheck $false } catch {}
    }
    try {
        $ovn = Get-OvernightState
        if ($ovn -and $ovn.Status -eq 'Running') {
            $out.AddHeader('Overnight mode')
            $out.AddRow('INFO', 'Overnight mode is still running', "Now: $($ovn.Current) - Fix > Overnight mode to see progress or stop it")
        } elseif ($ovn -and -not $ovn.Imported) { [void](Import-OvernightResults -AskRecheck) }
    } catch {}
})
$form.Add_FormClosed({ $netTimer.Stop(); $monTimer.Stop(); $script:CancelReq = $true; Invoke-DeleteOnExit })
[void]$form.ShowDialog()
