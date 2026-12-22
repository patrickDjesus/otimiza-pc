using System;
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
}
