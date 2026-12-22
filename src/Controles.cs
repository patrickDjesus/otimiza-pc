using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace OtimizaPC
{
    static class Tema
    {
        public static readonly Color Fundo = Color.White, Borda = Color.FromArgb(218, 223, 228), Trilho = Color.FromArgb(233, 236, 240),
            Texto = Color.FromArgb(27, 31, 36), Fraco = Color.FromArgb(95, 107, 119), Azul = Color.FromArgb(11, 102, 194),
            AzulClaro = Color.FromArgb(240, 246, 252), Verde = Color.FromArgb(30, 127, 75), Amarelo = Color.FromArgb(154, 98, 0),
            Vermelho = Color.FromArgb(192, 54, 44),
            // tons mais vivos só pras barras; texto usa os de cima, que dão leitura melhor
            BarraVerde = Color.FromArgb(46, 164, 96), BarraAmarela = Color.FromArgb(230, 160, 30), BarraVermelha = Color.FromArgb(222, 78, 66);
        public static Font F(float pt, bool negrito = false) => new Font("Segoe UI", pt, negrito ? FontStyle.Bold : FontStyle.Regular);

        public static GraphicsPath Redondo(RectangleF r, float raio)
        {
            var p = new GraphicsPath(); float d = raio * 2;
            p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure(); return p;
        }
    }

    /// <summary>Barra de uso ou de progresso.</summary>
    class Medidor : Control
    {
        double valor; Color cor = Tema.Azul;
        public Medidor() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true); }
        public void Definir(double v, Color c) { valor = Math.Max(0, Math.Min(1, v)); cor = c; Invalidate(); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias; g.Clear(BackColor);
            float raio = (Height - 1) / 2f;
            using (var p = Tema.Redondo(new RectangleF(0, 0, Width - 1, Height - 1), raio)) using (var b = new SolidBrush(Tema.Trilho)) g.FillPath(b, p);
            float w = (float)((Width - 1) * valor);
            if (w >= 1) using (var p = Tema.Redondo(new RectangleF(0, 0, Math.Max(w, Height - 1), Height - 1), raio)) using (var b = new SolidBrush(cor)) g.FillPath(b, p);
        }
    }

    /// <summary>Cartão de perfil: funciona como um botão de opção (mouse, Tab, setas e espaço).</summary>
    class Cartao : RadioButton
    {
        public string Titulo, Descricao; public int Nivel;
        bool recomendado, dentro;
        public bool Recomendado { get { return recomendado; } set { recomendado = value; Invalidate(); } }
        public Cartao()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            AutoSize = false; Cursor = Cursors.Hand;
        }
        protected override void OnMouseEnter(EventArgs e) { dentro = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { dentro = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnCheckedChanged(EventArgs e) { Invalidate(); base.OnCheckedChanged(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics; float k = g.DpiX / 96f;
            g.SmoothingMode = SmoothingMode.AntiAlias; g.Clear(Parent.BackColor);
            var r = new RectangleF(k, k, Width - 2 * k - 1, Height - 2 * k - 1);
            using (var p = Tema.Redondo(r, 8 * k))
            using (var b = new SolidBrush(Checked ? Tema.AzulClaro : Tema.Fundo))
            using (var c = new Pen(Checked ? Tema.Azul : dentro || Focused ? Tema.Fraco : Tema.Borda, (Checked ? 2 : 1) * k)) { g.FillPath(b, p); g.DrawPath(c, p); }
            const TextFormatFlags meio = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter;
            using (var t = Tema.F(12, true)) using (var n = Tema.F(8.5f))
            {
                TextRenderer.DrawText(g, Titulo, t, new Rectangle(0, 0, Width, Recomendado ? (int)(50 * k) : Height), Tema.Texto, meio);
                if (Recomendado) TextRenderer.DrawText(g, "Recomendado", n, new Rectangle(0, (int)(40 * k), Width, (int)(20 * k)), Tema.Azul, meio);
            }
        }
    }

    /// <summary>Botão de cantos redondos: cheio (principal) ou só com contorno.</summary>
    class Botao : Button
    {
        readonly bool principal; bool dentro;
        public Botao(string texto, bool principal = false)
        {
            this.principal = principal; Text = texto; Cursor = Cursors.Hand; Font = Tema.F(10.5f, principal);
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
        }
        protected override void OnMouseEnter(EventArgs e) { dentro = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { dentro = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics; float k = g.DpiX / 96f; g.SmoothingMode = SmoothingMode.AntiAlias; g.Clear(Parent.BackColor);
            Color fundo = principal ? (!Enabled ? Tema.Trilho : dentro ? Color.FromArgb(8, 82, 158) : Tema.Azul) : dentro && Enabled ? Tema.AzulClaro : Tema.Fundo;
            Color letra = !Enabled ? Color.FromArgb(140, 150, 160) : principal ? Color.White : Tema.Texto;
            using (var p = Tema.Redondo(new RectangleF(k, k, Width - 2 * k - 1, Height - 2 * k - 1), 6 * k))
            using (var b = new SolidBrush(fundo)) using (var c = new Pen(principal ? fundo : Tema.Borda, k)) { g.FillPath(b, p); g.DrawPath(c, p); }
            // anel de foco pra quem usa o teclado
            if (Focused && ShowFocusCues) using (var p = Tema.Redondo(new RectangleF(4 * k, 4 * k, Width - 8 * k - 1, Height - 8 * k - 1), 4 * k)) using (var c = new Pen(letra, k)) g.DrawPath(c, p);
            TextRenderer.DrawText(g, Text, Font, ClientRectangle, letra, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
        }
    }

    /// <summary>Ação secundária, em forma de link.</summary>
    class Elo : LinkLabel
    {
        public Elo(string texto)
        {
            Text = texto; Font = Tema.F(9.5f); LinkColor = ActiveLinkColor = Tema.Azul; DisabledLinkColor = Color.FromArgb(140, 150, 160);
            LinkBehavior = LinkBehavior.HoverUnderline; AutoSize = true; BackColor = Tema.Fundo;
        }
    }

    /// <summary>Lista que aparece depois de 1 segundo com o mouse parado em cima de um controle.</summary>
    class Dica : Control
    {
        const TextFormatFlags Quebra = TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix;
        readonly Dictionary<Control, KeyValuePair<string, List<string>>> textos = new Dictionary<Control, KeyValuePair<string, List<string>>>();
        readonly Font fTitulo = Tema.F(10, true), fItem = Tema.F(9);
        readonly Timer espera = new Timer { Interval = 1000 };
        Control alvo;
        public Dica()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint, true);
            SetStyle(ControlStyles.Selectable, false);
            Visible = false; BackColor = Tema.Fundo; TabStop = false;
            espera.Tick += (s, e) => { espera.Stop(); Mostrar(); };
        }
        public void Definir(Control c, string titulo, IEnumerable<string> itens)
        {
            var l = new List<string>(itens);
            if (!textos.ContainsKey(c))
            {
                c.MouseEnter += (s, e) => { alvo = c; espera.Stop(); espera.Start(); };
                c.MouseLeave += (s, e) => Sumir();
                c.MouseDown += (s, e) => Sumir();
                c.VisibleChanged += (s, e) => Sumir();
            }
            textos[c] = new KeyValuePair<string, List<string>>(titulo, l);
            c.AccessibleDescription = string.Join(". ", l);   // leitor de tela
        }
        void Sumir() { espera.Stop(); alvo = null; Visible = false; }
        void Mostrar()
        {
            if (alvo == null || !alvo.Visible || Parent == null) return;
            var a = Parent.RectangleToClient(alvo.RectangleToScreen(alvo.ClientRectangle));
            using (var g = CreateGraphics())
            {
                float k = g.DpiX / 96f; int folga = (int)(8 * k), borda = (int)(38 * k);
                Size = Desenhar(g, textos[alvo], false, Parent.ClientSize.Width - 2 * borda);
                int x = Math.Max(borda, Math.Min(a.Left, Parent.ClientSize.Width - borda - Width));
                // embaixo do controle; se não couber, em cima
                int y = a.Bottom + folga + Height <= Parent.ClientSize.Height ? a.Bottom + folga : Math.Max(folga, a.Top - folga - Height);
                Location = new Point(x, y);
            }
            BringToFront(); Visible = true; Invalidate();
        }
        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.Clear(Tema.Fundo);
            using (var c = new Pen(Color.FromArgb(150, 160, 170))) e.Graphics.DrawRectangle(c, 0, 0, Width - 1, Height - 1);
            if (alvo != null) Desenhar(e.Graphics, textos[alvo], true, Width);
        }
        Size Desenhar(Graphics g, KeyValuePair<string, List<string>> t, bool pinta, int largura)
        {
            float k = g.DpiX / 96f; int m = (int)(14 * k), rec = (int)(14 * k), y = (int)(12 * k), util = largura - 2 * m;
            var s = TextRenderer.MeasureText(g, t.Key, fTitulo);
            if (pinta) TextRenderer.DrawText(g, t.Key, fTitulo, new Point(m, y), Tema.Texto);
            int maior = s.Width; y += s.Height + (int)(4 * k);
            foreach (var i in t.Value)
            {
                s = TextRenderer.MeasureText(g, i, fItem, new Size(util - rec, 9999), Quebra);
                if (pinta)
                {
                    TextRenderer.DrawText(g, "•", fItem, new Point(m, y), Tema.Azul);
                    TextRenderer.DrawText(g, i, fItem, new Rectangle(m + rec, y, util - rec, s.Height + 2), Tema.Texto, Quebra);
                }
                maior = Math.Max(maior, s.Width + rec + 4); y += s.Height + (int)(3 * k);
            }
            return new Size(Math.Min(maior, util) + 2 * m, y + (int)(9 * k));
        }
    }
}
