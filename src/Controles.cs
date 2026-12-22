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
            Texto = Color.FromArgb(27, 31, 36), Fraco = Color.FromArgb(95, 107, 119), Azul = Color.FromArgb(0, 91, 170),
            AzulClaro = Color.FromArgb(238, 245, 252), Cinza = Color.FromArgb(246, 248, 250), Verde = Color.FromArgb(30, 127, 75), Amarelo = Color.FromArgb(154, 98, 0),
            Vermelho = Color.FromArgb(192, 54, 44),
            // tons mais vivos só pras barras; texto usa os de cima, que dão leitura melhor
            BarraVerde = Color.FromArgb(46, 164, 96), BarraAmarela = Color.FromArgb(230, 160, 30), BarraVermelha = Color.FromArgb(222, 78, 66);
        public static Font F(float pt, bool negrito = false) => new Font("Segoe UI", pt, negrito ? FontStyle.Bold : FontStyle.Regular);

        /// <summary>O degradê da logo da prefeitura: roxo, azul, turquesa, verde e limão.</summary>
        public static LinearGradientBrush Degrade(RectangleF r) => new LinearGradientBrush(new RectangleF(r.X - 1, r.Y, r.Width + 2, r.Height), Color.Black, Color.Black, 0f)
        {
            InterpolationColors = new ColorBlend
            {
                Colors = new[] { Color.FromArgb(44, 45, 135), Color.FromArgb(0, 91, 170), Color.FromArgb(0, 150, 170), Color.FromArgb(0, 155, 63), Color.FromArgb(165, 200, 25) },
                Positions = new[] { 0f, .25f, .5f, .75f, 1f }
            }
        };

        public static GraphicsPath Redondo(RectangleF r, float raio)
        {
            var p = new GraphicsPath(); float d = raio * 2;
            p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure(); return p;
        }
    }

    /// <summary>Faixa fina com as cores da logo.</summary>
    class Faixa : Control
    {
        public Faixa() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint, true); }
        protected override void OnPaint(PaintEventArgs e) { using (var b = Tema.Degrade(ClientRectangle)) e.Graphics.FillRectangle(b, ClientRectangle); }
    }

    /// <summary>Quadro cinza claro de cantos redondos.</summary>
    class Quadro : Panel
    {
        public Quadro() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true); BackColor = Tema.Cinza; }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias; g.Clear(Parent.BackColor);
            using (var p = Tema.Redondo(new RectangleF(0, 0, Width - 1, Height - 1), 10 * g.DpiX / 96f)) using (var b = new SolidBrush(Tema.Cinza)) g.FillPath(b, p);
        }
    }

    /// <summary>Os passos da otimização, em duas colunas, com o andamento de cada um.</summary>
    class ListaPassos : Control
    {
        class Item { public string Nome; public bool Fim, Aviso; }
        readonly List<Item> itens = new List<Item>();
        public ListaPassos() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true); Font = Tema.F(9.5f); }
        public void Limpar() { itens.Clear(); Invalidate(); }
        public void Comecar(string nome) { Fechar(); itens.Add(new Item { Nome = nome }); Invalidate(); }
        public void Avisar() { if (itens.Count > 0) { itens[itens.Count - 1].Aviso = true; Invalidate(); } }
        public void Fechar() { if (itens.Count > 0) { itens[itens.Count - 1].Fim = true; Invalidate(); } }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics; float k = g.DpiX / 96f; g.SmoothingMode = SmoothingMode.AntiAlias; g.Clear(BackColor);
            int alt = (int)(27 * k), porColuna = Math.Max(1, Height / alt), larg = Width / 2;
            for (int n = 0; n < itens.Count; n++)
            {
                var i = itens[n]; int x = n / porColuna * larg, y = n % porColuna * alt; float d = 16 * k, m = (alt - d) / 2;
                var c = new RectangleF(x + 1, y + m, d, d);
                if (i.Fim)
                {
                    using (var b = new SolidBrush(i.Aviso ? Tema.BarraAmarela : Tema.BarraVerde)) g.FillEllipse(b, c);
                    using (var l = new Pen(Color.White, 1.8f * k))
                        if (i.Aviso) { g.DrawLine(l, c.X + d / 2, c.Y + 4 * k, c.X + d / 2, c.Y + 9 * k); g.DrawLine(l, c.X + d / 2, c.Y + 10.6f * k, c.X + d / 2, c.Y + 12.4f * k); }
                        else g.DrawLines(l, new[] { new PointF(c.X + 4.3f * k, c.Y + 8.2f * k), new PointF(c.X + 7 * k, c.Y + 11 * k), new PointF(c.X + 11.8f * k, c.Y + 5.4f * k) });
                }
                else using (var l = new Pen(Tema.Azul, 2 * k)) g.DrawEllipse(l, c.X + k, c.Y + k, d - 2 * k, d - 2 * k);
                TextRenderer.DrawText(g, i.Nome, Font, new Rectangle(x + (int)(24 * k), y, larg - (int)(28 * k), alt), i.Fim ? Tema.Fraco : Tema.Texto, TextFormatFlags.VerticalCenter | TextFormatFlags.Left | TextFormatFlags.EndEllipsis);
            }
        }
    }

    /// <summary>Barra de uso ou de progresso.</summary>
    class Medidor : Control
    {
        double valor; Color cor = Tema.Azul;
        /// <summary>Usa as cores da logo em vez de uma cor só.</summary>
        public bool Colorida;
        public Medidor() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true); }
        public void Definir(double v, Color c) { valor = Math.Max(0, Math.Min(1, v)); cor = c; Invalidate(); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias; g.Clear(BackColor);
            float raio = (Height - 1) / 2f;
            using (var p = Tema.Redondo(new RectangleF(0, 0, Width - 1, Height - 1), raio)) using (var b = new SolidBrush(Tema.Trilho)) g.FillPath(b, p);
            float w = (float)((Width - 1) * valor);
            if (w >= 1) using (var p = Tema.Redondo(new RectangleF(0, 0, Math.Max(w, Height - 1), Height - 1), raio)) using (var b = Colorida ? (Brush)Tema.Degrade(ClientRectangle) : new SolidBrush(cor)) g.FillPath(b, p);
        }
    }

    /// <summary>Cartão de perfil: funciona como um botão de opção (mouse, Tab, setas e espaço).</summary>
    class Cartao : RadioButton
    {
        public string Titulo, Resumo, Descricao; public int Nivel;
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
            // sinalzinho de força: 1, 2 ou 3 barras cheias
            int forca = 4 - Nivel; float bx = 18 * k, base_ = 42 * k;
            for (int i = 0; i < 3; i++)
            {
                float h = (8 + i * 6) * k;
                using (var p = Tema.Redondo(new RectangleF(bx + i * 8 * k, base_ - h, 5.5f * k, h), 1.5f * k)) using (var b = new SolidBrush(i < forca ? Tema.Azul : Tema.Borda)) g.FillPath(b, p);
            }
            using (var t = Tema.F(12, true)) using (var n = Tema.F(9))
            {
                TextRenderer.DrawText(g, Titulo, t, new Point((int)(50 * k), (int)(18 * k)), Tema.Texto);
                TextRenderer.DrawText(g, Recomendado ? "Recomendado" : Resumo, n, new Point((int)(15 * k), (int)(54 * k)), Recomendado ? Tema.Azul : Tema.Fraco);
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
            Color fundo = principal ? (!Enabled ? Tema.Trilho : dentro ? Color.FromArgb(0, 72, 138) : Tema.Azul) : dentro && Enabled ? Tema.AzulClaro : Tema.Fundo;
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
