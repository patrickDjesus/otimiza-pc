using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace OtimizaPC
{
    static class Tema
    {
        public static readonly Color Fundo = Color.FromArgb(17, 24, 32), Painel = Color.FromArgb(27, 37, 48),
            Borda = Color.FromArgb(52, 68, 84), Texto = Color.FromArgb(236, 241, 245), Fraco = Color.FromArgb(157, 172, 186),
            Azul = Color.FromArgb(56, 163, 235), Verde = Color.FromArgb(74, 199, 128), Amarelo = Color.FromArgb(240, 190, 70),
            Vermelho = Color.FromArgb(238, 104, 94);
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
            using (var p = Tema.Redondo(new RectangleF(0, 0, Width - 1, Height - 1), raio)) using (var b = new SolidBrush(Tema.Borda)) g.FillPath(b, p);
            float w = (float)((Width - 1) * valor);
            if (w >= 1) using (var p = Tema.Redondo(new RectangleF(0, 0, Math.Max(w, Height - 1), Height - 1), raio)) using (var b = new SolidBrush(cor)) g.FillPath(b, p);
        }
    }

    /// <summary>Cartão de perfil: funciona como um botão de opção (mouse, Tab, setas e espaço).</summary>
    class Cartao : RadioButton
    {
        public string Titulo, Resumo; public string[] Itens; public int Nivel;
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
            using (var b = new SolidBrush(Tema.Painel))
            using (var c = new Pen(Checked ? Tema.Azul : dentro || Focused ? Tema.Fraco : Tema.Borda, (Checked ? 2 : 1) * k)) { g.FillPath(b, p); g.DrawPath(c, p); }
            using (var t = Tema.F(13, true)) using (var n = Tema.F(9))
            {
                int x = (int)(16 * k), w = Width - 2 * x;
                TextRenderer.DrawText(g, Titulo, t, new Point(x, (int)(12 * k)), Tema.Texto);
                TextRenderer.DrawText(g, Resumo, n, new Point(x, (int)(40 * k)), Checked ? Tema.Azul : Tema.Fraco);
                for (int i = 0; i < Itens.Length; i++)
                    TextRenderer.DrawText(g, Itens[i], n, new Rectangle(x, (int)((66 + i * 20) * k), w, (int)(20 * k)), Tema.Texto, TextFormatFlags.Left | TextFormatFlags.EndEllipsis);
                if (Recomendado)
                    TextRenderer.DrawText(g, "Recomendado", n, new Rectangle(x, (int)(16 * k), w, (int)(20 * k)), Tema.Verde, TextFormatFlags.Right);
            }
        }
    }

    class Botao : Button
    {
        public Botao(string texto, bool principal = false)
        {
            Text = texto; FlatStyle = FlatStyle.Flat; Cursor = Cursors.Hand; Font = Tema.F(principal ? 12 : 10, principal);
            BackColor = principal ? Tema.Azul : Tema.Painel; ForeColor = principal ? Color.FromArgb(8, 20, 30) : Tema.Texto;
            FlatAppearance.BorderColor = principal ? Tema.Azul : Tema.Borda;
            FlatAppearance.MouseOverBackColor = principal ? Color.FromArgb(98, 187, 243) : Tema.Borda;
        }
    }
}
