using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Reflection;
using System.Windows.Forms;

namespace OtimizaPC
{
    /// <summary>Cores, fontes e escala. Toda medida do programa é pensada em 96 dpi e multiplicada por K.</summary>
    static class Tema
    {
        public static readonly Color Escuro = Color.FromArgb(13, 21, 33), Escuro2 = Color.FromArgb(24, 35, 51), Linha = Color.FromArgb(43, 57, 77),
            Claro = Color.FromArgb(237, 238, 241), Apagado = Color.FromArgb(155, 158, 168),
            Azul = Color.FromArgb(0, 78, 146), AzulTopo = Color.FromArgb(18, 94, 162), AzulMouse = Color.FromArgb(32, 110, 180), AzulLinha = Color.FromArgb(98, 156, 208), AzulTexto = Color.FromArgb(207, 226, 243),
            Papel = Color.FromArgb(251, 251, 248), Tinta = Color.FromArgb(20, 21, 26), TintaFraca = Color.FromArgb(98, 100, 110),
            Verde = Color.FromArgb(74, 222, 128), Amarelo = Color.FromArgb(245, 180, 70), Vermelho = Color.FromArgb(255, 128, 118), Ciano = Color.FromArgb(70, 200, 215),
            BarraVerde = Color.FromArgb(46, 164, 96), BarraAmarela = Color.FromArgb(230, 160, 30), BarraVermelha = Color.FromArgb(222, 78, 66);

        public static float K = 1;
        public static int E(float v) => (int)Math.Round(v * K);
        /// <summary>Escala do Windows, diminuída se a janela não couber na tela.</summary>
        public static void Escalar(int larg, int alt)
        {
            using (var g = Graphics.FromHwnd(IntPtr.Zero)) K = g.DpiX / 96f;
#if TESTE
            if (float.TryParse(Environment.GetEnvironmentVariable("OTM_K"), out var z)) K = z;
#endif
            var t = Screen.PrimaryScreen.WorkingArea;
            K = Math.Max(.6f, Math.Min(K, Math.Min((t.Width - 16f) / larg, (t.Height - 40f) / alt)));
        }

        static readonly Dictionary<string, Font> fontes = new Dictionary<string, Font>();
        static Font Fonte(string nome, FontStyle estilo, float px)
        {
            string chave = nome + px;
            return fontes.TryGetValue(chave, out var f) ? f : fontes[chave] = new Font(nome, px * K, estilo, GraphicsUnit.Pixel);
        }
        public static Font F(float px) => Fonte("Segoe UI", FontStyle.Regular, px);
        public static Font Forte(float px) => Fonte("Segoe UI Semibold", FontStyle.Bold, px);
        public static Font Mono(float px) => Fonte("Consolas", FontStyle.Bold, px);

        public static Graphics Suave(Graphics g) { g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.HighQuality; g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit; return g; }
        static StringFormat Formato(bool quebra, StringAlignment h, StringAlignment v)
        {
            var s = new StringFormat(StringFormat.GenericTypographic) { Alignment = h, LineAlignment = v, Trimming = quebra ? StringTrimming.Word : StringTrimming.EllipsisCharacter };
            s.FormatFlags = quebra ? 0 : StringFormatFlags.NoWrap; return s;
        }
        public static void Escrever(Graphics g, string t, Font f, Color c, RectangleF r, bool quebra = false, StringAlignment h = StringAlignment.Near, StringAlignment v = StringAlignment.Near)
        { using (var b = new SolidBrush(c)) using (var s = Formato(quebra, h, v)) g.DrawString(t, f, b, r, s); }
        public static SizeF Medir(Graphics g, string t, Font f, float larg = 0)
        { using (var s = Formato(larg > 0, 0, 0)) return g.MeasureString(t, f, new SizeF(larg > 0 ? larg : 9999, 9999), s); }

        public static GraphicsPath Redondo(float x, float y, float w, float h, float raio)
        {
            var p = new GraphicsPath(); float d = Math.Max(.1f, Math.Min(raio * 2, Math.Min(w, h)));
            p.AddArc(x, y, d, d, 180, 90); p.AddArc(x + w - d, y, d, d, 270, 90);
            p.AddArc(x + w - d, y + h - d, d, d, 0, 90); p.AddArc(x, y + h - d, d, d, 90, 90);
            p.CloseFigure(); return p;
        }
        public static void Caixa(Graphics g, Color c, float x, float y, float w, float h, float raio)
        { using (var p = Redondo(x, y, w, h, raio)) using (var b = new SolidBrush(c)) g.FillPath(b, p); }
        public static void Borda(Graphics g, Color c, float x, float y, float w, float h, float raio, float grossura)
        { float m = grossura / 2; using (var p = Redondo(x + m, y + m, w - grossura, h - grossura, raio)) using (var l = new Pen(c, grossura)) g.DrawPath(l, p); }

        /// <summary>Três barrinhas de força: 1, 2 ou 3 cheias.</summary>
        public static void Forca(Graphics g, float x, float y, int cheias, Color sim, Color nao)
        { for (int i = 0; i < 3; i++) { float h = (5 + i * 4) * K; Caixa(g, i < cheias ? sim : nao, x + i * 5 * K, y + 13 * K - h, 3.6f * K, h, 1.2f * K); } }

        /// <summary>Marca de feito (✓) ou de aviso (!).</summary>
        public static void Marca(Graphics g, float x, float y, float d, bool aviso)
        {
            using (var b = new SolidBrush(aviso ? Amarelo : Verde)) g.FillEllipse(b, x, y, d, d);
            using (var l = new Pen(Escuro, d * .12f) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                if (aviso) { g.DrawLine(l, x + d / 2, y + d * .26f, x + d / 2, y + d * .54f); g.DrawLine(l, x + d / 2, y + d * .73f, x + d / 2, y + d * .74f); }
                else g.DrawLines(l, new[] { new PointF(x + d * .29f, y + d * .52f), new PointF(x + d * .44f, y + d * .67f), new PointF(x + d * .72f, y + d * .36f) });
        }

        public static Image Logo()
        { using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("logo")) using (var i = Image.FromStream(s)) return new Bitmap(i); }

        public const ControlStyles Pintado = ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw;
    }

    abstract class Peca : Control
    {
        protected Peca() { SetStyle(Tema.Pintado, true); SetStyle(ControlStyles.Selectable, false); TabStop = false; }
        protected override void OnPaint(PaintEventArgs e) { e.Graphics.Clear(BackColor); Pintar(Tema.Suave(e.Graphics)); }
        protected abstract void Pintar(Graphics g);
    }

    /// <summary>Um texto. Quebra linha quando a altura permite.</summary>
    class Texto : Peca
    {
        public bool Quebra, Direita; readonly Font fonte;
        public Texto(string t, Font f, Color c) { Text = t; fonte = f; ForeColor = c; }
        protected override void OnTextChanged(EventArgs e) { base.OnTextChanged(e); Invalidate(); }
        protected override void Pintar(Graphics g) => Tema.Escrever(g, Text, fonte, ForeColor, ClientRectangle, Quebra, Direita ? StringAlignment.Far : StringAlignment.Near);
    }

    /// <summary>Nome do programa com o monitorzinho do lado.</summary>
    class Marca : Peca
    {
        protected override void Pintar(Graphics g)
        {
            float k = Tema.K;
            Tema.Caixa(g, Tema.Apagado, 9 * k, 20 * k, 6 * k, 6 * k, 1 * k); Tema.Caixa(g, Tema.Claro, 5 * k, 24.5f * k, 14 * k, 2.6f * k, 1.3f * k); Tema.Caixa(g, Tema.Claro, 0, 3 * k, 24 * k, 18 * k, 4 * k);
            Tema.Caixa(g, Tema.Azul, 2 * k, 5 * k, 20 * k, 14 * k, 2.5f * k); Tema.Forca(g, 5 * k, 4.5f * k, 3, Tema.Verde, Color.White);
            Tema.Escrever(g, "OtimizaPC", Tema.Forte(21), Color.White, new RectangleF(34 * k, 0, Width - 34 * k, 30 * k), false, 0, StringAlignment.Center);
        }
    }

    class Risco : Peca { protected override void Pintar(Graphics g) { } }

    /// <summary>Fundo arredondado das abas.</summary>
    class Calha : Panel
    {
        public Calha() { SetStyle(Tema.Pintado, true); BackColor = Tema.Escuro2; }
        protected override void OnPaint(PaintEventArgs e) { e.Graphics.Clear(Parent.BackColor); Tema.Caixa(Tema.Suave(e.Graphics), BackColor, 0, 0, Width, Height, 12 * Tema.K); }
    }

    /// <summary>Aba de perfil: fraco, médio ou bom.</summary>
    class Aba : RadioButton
    {
        public int Nivel; public string Titulo, Descricao; bool recomendado, dentro;
        public bool Recomendado { get => recomendado; set { recomendado = value; Invalidate(); } }
        public Aba() { SetStyle(Tema.Pintado, true); Cursor = Cursors.Hand; }
        protected override void OnMouseEnter(EventArgs e) { dentro = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { dentro = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnCheckedChanged(EventArgs e) { Invalidate(); base.OnCheckedChanged(e); }
        protected override void OnGotFocus(EventArgs e) { Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Invalidate(); base.OnLostFocus(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = Tema.Suave(e.Graphics); float k = Tema.K; g.Clear(Parent.BackColor);
            if (Checked) Tema.Caixa(g, Tema.Claro, 0, 0, Width, Height, 9 * k);
            else if (dentro) Tema.Caixa(g, Tema.Linha, 0, 0, Width, Height, 9 * k);
            var cor = Checked ? Tema.Tinta : dentro ? Color.White : Tema.Apagado;
            var f = Tema.Forte(13); float w = Tema.Medir(g, Titulo, f).Width, total = 14 * k + 7 * k + w + (recomendado ? 12 * k : 0), x = (Width - total) / 2;
            Tema.Forca(g, x, (Height - 13 * k) / 2, 4 - Nivel, cor, Color.FromArgb(70, cor));
            Tema.Escrever(g, Titulo, f, cor, new RectangleF(x + 21 * k, 0, w + 4 * k, Height), false, 0, StringAlignment.Center);
            if (recomendado) using (var b = new SolidBrush(Checked ? Tema.BarraVerde : Tema.Verde)) g.FillEllipse(b, x + 21 * k + w + 6 * k, Height / 2f - 3 * k, 6 * k, 6 * k);
            if (Focused && ShowFocusCues) Tema.Borda(g, Tema.Ciano, 0, 0, Width, Height, 9 * k, 2 * k);
        }
    }

    /// <summary>Lista do que o perfil faz. Diminui a letra se não couber.</summary>
    class Itens : Peca
    {
        List<string> itens = new List<string>();
        public void Definir(List<string> l) { itens = l; Invalidate(); }
        protected override void Pintar(Graphics g)
        {
            float px = 13; while (px > 9.5f && Altura(g, px, false) > Height) px -= .5f;
            Altura(g, px, true);
        }
        float Altura(Graphics g, float px, bool pinta)
        {
            var f = Tema.F(px); float k = Tema.K, y = 0, w = Width - 16 * k;
            foreach (var i in itens)
            {
                float h = Tema.Medir(g, i, f, w).Height;
                if (pinta)
                {
                    using (var b = new SolidBrush(Tema.AzulLinha)) g.FillEllipse(b, 1 * k, y + px * k * .45f, 5 * k, 5 * k);
                    Tema.Escrever(g, i, f, Color.FromArgb(212, 214, 222), new RectangleF(16 * k, y, w, h + 4 * k), true);
                }
                y += h + 7 * k;
            }
            return y - 7 * k;
        }
    }

    /// <summary>Os passos da otimização com o andamento de cada um.</summary>
    class ListaPassos : Peca
    {
        class Item { public string Nome; public bool Fim, Aviso; }
        readonly List<Item> itens = new List<Item>();
        public void Limpar() { itens.Clear(); Invalidate(); }
        public void Comecar(string nome) { Fechar(); itens.Add(new Item { Nome = nome }); Invalidate(); }
        public void Avisar() { if (itens.Count > 0) { itens[itens.Count - 1].Aviso = true; Invalidate(); } }
        public void Fechar() { if (itens.Count > 0) { itens[itens.Count - 1].Fim = true; Invalidate(); } }
        protected override void Pintar(Graphics g)
        {
            float k = Tema.K, alt = 27 * k; int cabem = Math.Max(1, (int)(Height / alt)), pula = Math.Max(0, itens.Count - cabem);
            for (int n = pula; n < itens.Count; n++)
            {
                var i = itens[n]; float y = (n - pula) * alt, d = 16 * k, m = (alt - d) / 2;
                if (!i.Fim) Tema.Caixa(g, Color.FromArgb(18, 58, 92), 0, y, Width, alt, 7 * k);
                if (i.Fim) Tema.Marca(g, 7 * k, y + m, d, i.Aviso);
                else using (var l = new Pen(Tema.Ciano, 2 * k)) g.DrawEllipse(l, 8 * k, y + m + k, d - 2 * k, d - 2 * k);
                Tema.Escrever(g, i.Nome, i.Fim ? Tema.F(13) : Tema.Forte(13), i.Fim ? Color.FromArgb(200, 203, 212) : Color.White, new RectangleF(32 * k, y, Width - 36 * k, alt), false, 0, StringAlignment.Center);
            }
        }
    }

    /// <summary>Liga e desliga um programa pra instalar.</summary>
    class Interruptor : CheckBox
    {
        public string Nota = "";
        public Interruptor() { SetStyle(Tema.Pintado, true); Cursor = Cursors.Hand; }
        protected override void OnCheckedChanged(EventArgs e) { Invalidate(); base.OnCheckedChanged(e); }
        protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnGotFocus(EventArgs e) { Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Invalidate(); base.OnLostFocus(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = Tema.Suave(e.Graphics); float k = Tema.K, w = 34 * k, h = 20 * k, x = Width - w - 1, y = (Height - h) / 2; g.Clear(Parent.BackColor);
            Tema.Escrever(g, Text, Tema.Forte(13), Enabled ? Color.White : Tema.Apagado, new RectangleF(0, 0, Width - 60 * k, Height), false, 0, StringAlignment.Center);
            if (Nota != "") { Tema.Escrever(g, Nota, Tema.Forte(12), Tema.Verde, new RectangleF(0, 0, Width, Height), false, StringAlignment.Far, StringAlignment.Center); return; }
            Tema.Caixa(g, !Enabled ? Tema.Escuro2 : Checked ? Color.FromArgb(0, 150, 100) : Tema.Linha, x, y, w, h, h / 2);
            using (var b = new SolidBrush(Enabled ? Color.White : Tema.Linha)) g.FillEllipse(b, Checked ? x + w - h + 3 * k : x + 3 * k, y + 3 * k, h - 6 * k, h - 6 * k);
            if (Focused && ShowFocusCues) Tema.Borda(g, Tema.Ciano, x, y, w, h, h / 2, 2 * k);
        }
    }

    /// <summary>Botão do palco azul: branco (principal) ou só com borda.</summary>
    class Botao : Button
    {
        readonly bool principal; protected bool Dentro, Aperto;
        public Botao(string t, bool principal = false) { Text = t; this.principal = principal; SetStyle(Tema.Pintado, true); Cursor = Cursors.Hand; }
        protected override void OnMouseEnter(EventArgs e) { Dentro = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { Dentro = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnMouseDown(MouseEventArgs e) { Aperto = true; Invalidate(); base.OnMouseDown(e); }
        protected override void OnMouseUp(MouseEventArgs e) { Aperto = false; Invalidate(); base.OnMouseUp(e); }
        protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = Tema.Suave(e.Graphics); g.Clear(Parent.BackColor); Desenhar(g, Tema.K);
            if (Focused && ShowFocusCues) Tema.Borda(g, Tema.Ciano, 0, 0, Width, Height, 12 * Tema.K, 2 * Tema.K);
        }
        protected virtual void Desenhar(Graphics g, float k)
        {
            Color cor;
            if (principal)
            {
                Tema.Caixa(g, !Enabled ? Tema.AzulTopo : Aperto ? Color.FromArgb(214, 217, 246) : Dentro ? Color.FromArgb(232, 234, 251) : Color.White, 0, 0, Width, Height, 12 * k);
                cor = Enabled ? Tema.Tinta : Tema.AzulLinha;
            }
            else
            {
                if (Dentro && Enabled) Tema.Caixa(g, Aperto ? Tema.AzulTopo : Tema.AzulMouse, 0, 0, Width, Height, 12 * k);
                Tema.Borda(g, Enabled ? Tema.AzulLinha : Tema.AzulTopo, 0, 0, Width, Height, 12 * k, k);
                cor = Enabled ? Color.White : Tema.AzulLinha;
            }
            Tema.Escrever(g, Text, Tema.Forte(principal ? 15 : 13.5f), cor, new RectangleF(0, 0, Width, Height), false, StringAlignment.Center, StringAlignment.Center);
        }
    }

    /// <summary>Botão claro pra usar em cima do fundo escuro.</summary>
    class BotaoEscuro : Botao
    {
        public BotaoEscuro(string t) : base(t) { }
        protected override void Desenhar(Graphics g, float k)
        {
            Tema.Caixa(g, Aperto ? Tema.Apagado : Dentro ? Color.White : Tema.Claro, 0, 0, Width, Height, 9 * k);
            Tema.Escrever(g, Text, Tema.Forte(13), Tema.Tinta, new RectangleF(0, 0, Width, Height), false, StringAlignment.Center, StringAlignment.Center);
        }
    }

    /// <summary>Quadradinho de ação com ícone, nome e explicação.</summary>
    class Azulejo : Botao
    {
        readonly string icone, nota;
        public Azulejo(string icone, string t, string nota) : base(t) { this.icone = icone; this.nota = nota; }
        protected override void Desenhar(Graphics g, float k)
        {
            Tema.Caixa(g, !Enabled ? Tema.Azul : Aperto ? Tema.Azul : Dentro ? Tema.AzulMouse : Tema.AzulTopo, 0, 0, Width, Height, 12 * k);
            Tema.Borda(g, Enabled ? Tema.AzulLinha : Tema.AzulTopo, 0, 0, Width, Height, 12 * k, k);
            var cor = Enabled ? Color.White : Tema.AzulLinha;
            Icone(g, 11 * k, 10 * k, k, cor);
            Tema.Escrever(g, Text, Tema.Forte(13), cor, new RectangleF(11 * k, 34 * k, Width - 14 * k, 18 * k));
            Tema.Escrever(g, nota, Tema.F(11), Enabled ? Tema.AzulTexto : Tema.AzulLinha, new RectangleF(11 * k, 51 * k, Width - 16 * k, 32 * k), true);
        }
        void Icone(Graphics g, float x, float y, float k, Color c)
        {
            PointF P(float a, float b) => new PointF(x + a * k, y + b * k);
            using (var l = new Pen(c, 1.8f * k) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round }) using (var b = new SolidBrush(c))
                switch (icone)
                {
                    case "olho": g.DrawBezier(l, P(1, 9), P(5, 2), P(13, 2), P(17, 9)); g.DrawBezier(l, P(1, 9), P(5, 16), P(13, 16), P(17, 9)); g.FillEllipse(b, x + 6.3f * k, y + 6.3f * k, 5.4f * k, 5.4f * k); break;
                    case "baixar": g.DrawLine(l, P(9, 1), P(9, 11)); g.DrawLines(l, new[] { P(5, 7.5f), P(9, 11.5f), P(13, 7.5f) }); g.DrawLines(l, new[] { P(2, 12), P(2, 16), P(16, 16), P(16, 12) }); break;
                    case "camadas": g.DrawPolygon(l, new[] { P(9, 1), P(17, 5), P(9, 9), P(1, 5) }); g.DrawLines(l, new[] { P(1, 9), P(9, 13), P(17, 9) }); g.DrawLines(l, new[] { P(1, 13), P(9, 17), P(17, 13) }); break;
                    case "pulso": g.DrawLines(l, new[] { P(0, 9), P(4, 9), P(7, 2), P(11, 16), P(14, 9), P(18, 9) }); break;
                    case "volta": g.DrawArc(l, x + 3 * k, y + 4 * k, 13 * k, 12 * k, 200, 290); g.DrawLines(l, new[] { P(1.5f, 2.5f), P(3, 8), P(8.5f, 7) }); break;
                    case "folha": g.DrawLines(l, new[] { P(11, 1), P(3, 1), P(3, 17), P(15, 17), P(15, 5), P(11, 1), P(11, 5), P(15, 5) }); g.DrawLine(l, P(6, 9), P(12, 9)); g.DrawLine(l, P(6, 13), P(12, 13)); break;
                }
        }
    }

    /// <summary>Barra de progresso do palco.</summary>
    class Barra : Peca
    {
        double valor; Color cor = Color.White;
        public void Definir(double v, Color c) { valor = Math.Max(0d, Math.Min(1d, v)); cor = c; Invalidate(); }
        protected override void Pintar(Graphics g)
        { Tema.Caixa(g, Tema.AzulMouse, 0, 0, Width, Height, Height / 2f); if (valor > 0) Tema.Caixa(g, cor, 0, 0, Math.Max(Height, (float)(Width * valor)), Height, Height / 2f); }
    }

    /// <summary>Lista que aparece depois de 1 segundo com o mouse parado em cima de um controle.</summary>
    class Dica : Peca
    {
        readonly Dictionary<Control, KeyValuePair<string, List<string>>> textos = new Dictionary<Control, KeyValuePair<string, List<string>>>();
        readonly Timer espera = new Timer { Interval = 1000 };
        Control alvo;
        public Dica() { Visible = false; BackColor = Color.White; espera.Tick += (s, e) => { espera.Stop(); Mostrar(); }; }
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
            var a = Parent.RectangleToClient(alvo.RectangleToScreen(alvo.ClientRectangle)); int folga = Tema.E(8), borda = Tema.E(20);
            using (var g = CreateGraphics()) Size = Desenhar(Tema.Suave(g), false, Tema.E(400));
            int x = Math.Max(borda, Math.Min(a.Left, Parent.ClientSize.Width - borda - Width));
            // embaixo do controle; se não couber, em cima
            int y = a.Bottom + folga + Height <= Parent.ClientSize.Height ? a.Bottom + folga : Math.Max(folga, a.Top - folga - Height);
            Location = new Point(x, y); BringToFront(); Visible = true; Invalidate();
        }
        protected override void Pintar(Graphics g) { if (alvo != null) Desenhar(g, true, Width); using (var l = new Pen(Color.FromArgb(150, 155, 185))) { g.PixelOffsetMode = PixelOffsetMode.Default; g.DrawRectangle(l, 0, 0, Width - 1, Height - 1); } }
        Size Desenhar(Graphics g, bool pinta, int largura)
        {
            var t = textos[alvo]; float k = Tema.K, m = 14 * k, rec = 14 * k, y = 12 * k, util = largura - 2 * m;
            Font ft = Tema.Forte(14), fi = Tema.F(12.5f); var s = Tema.Medir(g, t.Key, ft); float maior = s.Width;
            if (pinta) Tema.Escrever(g, t.Key, ft, Tema.Tinta, new RectangleF(m, y, util + 4 * k, s.Height + 2));
            y += s.Height + 6 * k;
            foreach (var i in t.Value)
            {
                s = Tema.Medir(g, i, fi, util - rec);
                if (pinta)
                {
                    using (var b = new SolidBrush(Tema.Azul)) g.FillEllipse(b, m, y + 5.5f * k, 5 * k, 5 * k);
                    Tema.Escrever(g, i, fi, Tema.Tinta, new RectangleF(m + rec, y, util - rec + 2, s.Height + 4), true);
                }
                maior = Math.Max(maior, s.Width + rec); y += s.Height + 5 * k;
            }
            return new Size((int)Math.Ceiling(Math.Min(maior + 3, util) + 2 * m), (int)(y + 8 * k));
        }
    }
}
