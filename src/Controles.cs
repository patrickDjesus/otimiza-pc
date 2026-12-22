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
        public static readonly Color Escuro = Color.FromArgb(11, 18, 30), Escuro2 = Color.FromArgb(22, 32, 48), Linha = Color.FromArgb(36, 49, 69),
            Claro = Color.FromArgb(240, 243, 248), Apagado = Color.FromArgb(146, 158, 178), Suave2 = Color.FromArgb(205, 213, 226),
            Azul = Color.FromArgb(0, 78, 146), AzulTexto = Color.FromArgb(188, 212, 238),
            Tinta = Color.FromArgb(18, 28, 45), TintaFraca = Color.FromArgb(95, 106, 124),
            Verde = Color.FromArgb(72, 214, 142), Amarelo = Color.FromArgb(250, 190, 80), Vermelho = Color.FromArgb(255, 122, 116), Ciano = Color.FromArgb(76, 201, 224),
            BarraVerde = Color.FromArgb(38, 168, 108), BarraAmarela = Color.FromArgb(232, 160, 36), BarraVermelha = Color.FromArgb(222, 78, 72),
            LogoAzul = Color.FromArgb(0, 91, 170), LogoTurquesa = Color.FromArgb(0, 165, 180), LogoVerde = Color.FromArgb(0, 165, 90), LogoLimao = Color.FromArgb(165, 200, 40);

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

        // ---- texto
        // Desenhado pelo TextRenderer (GDI, com ClearType), que é o texto nítido do Windows.
        // A Semibold já vem grossa: pedir negrito nela faz o Windows engordar a letra e borrar.
        // Tamanho sempre em pixel inteiro, também por nitidez.
        static readonly Dictionary<string, Font> fontes = new Dictionary<string, Font>();
        static Font Fonte(string nome, float px)
        {
            int p = Math.Max(10, (int)Math.Round(px * K)); string chave = nome + p;
            return fontes.TryGetValue(chave, out var f) ? f : fontes[chave] = new Font(nome, p, FontStyle.Regular, GraphicsUnit.Pixel);
        }
        public static Font F(float px) => Fonte("Segoe UI", px);
        public static Font Forte(float px) => Fonte("Segoe UI Semibold", px);
        public static Font Fina(float px) => Fonte("Segoe UI Semilight", px);
        public static Font Codigo(float px) => Fonte("Consolas", px);

        const TextFormatFlags Base = TextFormatFlags.NoPadding | TextFormatFlags.NoPrefix;
        public static void Escrever(Graphics g, string t, Font f, Color c, RectangleF r, bool quebra = false, StringAlignment h = StringAlignment.Near, StringAlignment v = StringAlignment.Near)
        {
            if (string.IsNullOrEmpty(t)) return;
            var m = Base | (quebra ? TextFormatFlags.WordBreak : TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
            if (h == StringAlignment.Center) m |= TextFormatFlags.HorizontalCenter; else if (h == StringAlignment.Far) m |= TextFormatFlags.Right;
            if (v == StringAlignment.Center) m |= TextFormatFlags.VerticalCenter;
            TextRenderer.DrawText(g, t, f, new Rectangle((int)Math.Round(r.X), (int)Math.Round(r.Y), (int)Math.Ceiling(r.Width), (int)Math.Ceiling(r.Height)), c, m);
        }
        public static SizeF Medir(Graphics g, string t, Font f, float larg = 0) =>
            TextRenderer.MeasureText(g, t, f, new Size(larg > 0 ? (int)larg : 9999, 9999), Base | (larg > 0 ? TextFormatFlags.WordBreak : TextFormatFlags.SingleLine));

        // ---- formas
        public static Graphics Suave(Graphics g) { g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.HighQuality; return g; }
        public static Color Mistura(Color a, Color b, float t) => Color.FromArgb((int)(a.A + (b.A - a.A) * t), (int)(a.R + (b.R - a.R) * t), (int)(a.G + (b.G - a.G) * t), (int)(a.B + (b.B - a.B) * t));
        public static Color CorNota(double v) => v < .5 ? Mistura(Vermelho, Amarelo, (float)Math.Max(0, (v - .2) / .3)) : Mistura(Amarelo, Verde, (float)Math.Min(1, (v - .5) / .3));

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
        /// <summary>Cartão de vidro: claro e transparente, com um fio de luz na borda.</summary>
        public static void Vidro(Graphics g, float x, float y, float w, float h, float raio, float forca = 1)
        { Caixa(g, Color.FromArgb((int)(20 * forca), 255, 255, 255), x, y, w, h, raio); Borda(g, Color.FromArgb((int)(Math.Min(38 * forca, 90)), 255, 255, 255), x, y, w, h, raio, Math.Max(1, K)); }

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

        /// <summary>Ícones de traço, desenhados numa grade de 18 x 18.</summary>
        public static void Icone(Graphics g, string nome, float x, float y, Color c)
        {
            float k = K; PointF P(float a, float b) => new PointF(x + a * k, y + b * k);
            using (var l = new Pen(c, 1.6f * k) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round }) using (var b = new SolidBrush(c))
            {
                void R(float a, float d, float w, float h, float r) { using (var p = Redondo(x + a * k, y + d * k, w * k, h * k, r * k)) g.DrawPath(l, p); }
                void O(float a, float d, float w) => g.DrawEllipse(l, x + a * k, y + d * k, w * k, w * k);
                void L(params float[] v) { var p = new PointF[v.Length / 2]; for (int i = 0; i < p.Length; i++) p[i] = P(v[2 * i], v[2 * i + 1]); g.DrawLines(l, p); }
                void Ponto(float a, float d, float r) => g.FillEllipse(b, x + (a - r) * k, y + (d - r) * k, 2 * r * k, 2 * r * k);
                switch (nome)
                {
                    case "olho": g.DrawBezier(l, P(1, 9), P(5, 2), P(13, 2), P(17, 9)); g.DrawBezier(l, P(1, 9), P(5, 16), P(13, 16), P(17, 9)); Ponto(9, 9, 2.6f); break;
                    case "baixar": L(9, 1, 9, 11); L(5, 7.5f, 9, 11.5f, 13, 7.5f); L(2, 12, 2, 16, 16, 16, 16, 12); break;
                    case "camadas": g.DrawPolygon(l, new[] { P(9, 1), P(17, 5), P(9, 9), P(1, 5) }); L(1, 9, 9, 13, 17, 9); L(1, 13, 9, 17, 17, 13); break;
                    case "pulso": L(0, 9, 4, 9, 7, 2, 11, 16, 14, 9, 18, 9); break;
                    case "volta": g.DrawArc(l, x + 3 * k, y + 4 * k, 13 * k, 12 * k, 200, 290); L(1.5f, 2.5f, 3, 8, 8.5f, 7); break;
                    case "folha": L(11, 1, 3, 1, 3, 17, 15, 17, 15, 5, 11, 1, 11, 5, 15, 5); L(6, 9, 12, 9); L(6, 13, 12, 13); break;
                    case "cpu": R(3.5f, 3.5f, 11, 11, 2); R(6.8f, 6.8f, 4.4f, 4.4f, 1); foreach (float i in new[] { 6.5f, 11.5f }) { L(i, 1, i, 3); L(i, 15, i, 17); L(1, i, 3, i); L(15, i, 17, i); } break;
                    case "gpu": R(3, 4, 14, 8.5f, 1.5f); O(7.6f, 5.8f, 4.8f); L(1, 2, 1, 16); L(1, 6, 3, 6); L(5.5f, 12.5f, 5.5f, 15, 10, 15, 10, 12.5f); break;
                    case "ram": R(1, 5, 16, 7.5f, 1.2f); foreach (float i in new[] { 4.5f, 9, 13.5f }) { L(i, 7.6f, i, 9.8f); L(i, 13, i, 14.8f); } break;
                    case "placa": R(1.5f, 1.5f, 15, 15, 2); R(4.5f, 4.5f, 5, 5, .8f); L(12.6f, 4.5f, 12.6f, 9.5f); L(4.8f, 12.8f, 9.2f, 12.8f); Ponto(12.6f, 12.8f, 1.1f); break;
                    case "disco": R(1, 4.5f, 16, 9, 2); L(4.2f, 9, 8.5f, 9); Ponto(13.4f, 9, 1.2f); break;
                    case "rede": O(1.2f, 1.2f, 15.6f); g.DrawEllipse(l, x + 5.4f * k, y + 1.2f * k, 7.2f * k, 15.6f * k); L(1.4f, 9, 16.6f, 9); break;
                    case "sistema": R(1.5f, 2.5f, 15, 10.5f, 1.6f); L(9, 13, 9, 16); L(5.5f, 16, 12.5f, 16); break;
                    case "inicio": g.DrawArc(l, x + 2.4f * k, y + 3 * k, 13.2f * k, 13.2f * k, -55, 290); L(9, 1.2f, 9, 8.4f); break;
                    case "lampada": g.DrawArc(l, x + 4 * k, y + 1.4f * k, 10 * k, 10 * k, 125, 290); L(6.4f, 10.6f, 6.8f, 13, 11.2f, 13, 11.6f, 10.6f); L(7.4f, 15.8f, 10.6f, 15.8f); break;
                }
            }
        }

        public static Image Logo()
        { using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("logo")) using (var i = Image.FromStream(s)) return new Bitmap(i); }

        public const ControlStyles Pintado = ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw;

        /// <summary>Pinta o que tem atrás do controle: o fundo do palco, ou a cor do pai.</summary>
        public static void Atras(Graphics g, Control c)
        {
            int x = 0, y = 0;
            for (var p = c; p != null; x += p.Left, y += p.Top, p = p.Parent)
            {
                if (p is Palco palco) { g.DrawImage(palco.Fundo, new Rectangle(-x, -y, palco.Fundo.Width, palco.Fundo.Height)); return; }
                if (p != c && p.BackColor != Color.Transparent && !(p is Vidraca)) break;
            }
            g.Clear(c.Parent.BackColor);
        }
    }

    /// <summary>Animações curtas. O relógio só anda enquanto tem alguma coisa se mexendo.</summary>
    static class Anima
    {
        class Item { public object Dono; public DateTime Inicio; public int Ms; public Action<float> Passo; }
        static readonly List<Item> itens = new List<Item>();
        static readonly Timer relogio = new Timer { Interval = 15 };
        static Anima() { relogio.Tick += (s, e) => Andar(); }
        /// <summary>Chama passo com 0 a 1 (desacelerando no fim). Um dono só tem uma animação por vez.</summary>
        public static void Ir(object dono, int ms, Action<float> passo, int atraso = 0)
        {
            itens.RemoveAll(i => Equals(i.Dono, dono));
            if (SystemInformation.TerminalServerSession) { passo(1); return; }   // acesso remoto: vai direto pro fim
            itens.Add(new Item { Dono = dono, Inicio = DateTime.UtcNow.AddMilliseconds(atraso), Ms = ms, Passo = passo }); relogio.Start();
        }
        static void Andar()
        {
            foreach (var i in itens.ToArray())
            {
                double t = (DateTime.UtcNow - i.Inicio).TotalMilliseconds / i.Ms; if (t < 0) continue;
                if (t >= 1) { itens.Remove(i); i.Passo(1); } else i.Passo((float)(1 - Math.Pow(1 - t, 3)));
            }
            if (itens.Count == 0) relogio.Stop();
        }
    }

    abstract class Peca : Control
    {
        protected Peca() { SetStyle(Tema.Pintado, true); SetStyle(ControlStyles.Selectable, false); TabStop = false; }
        protected override void OnPaint(PaintEventArgs e) { Tema.Atras(e.Graphics, this); Pintar(Tema.Suave(e.Graphics)); }
        protected abstract void Pintar(Graphics g);
    }

    /// <summary>Painel sem fundo próprio: mostra o palco atrás dele.</summary>
    class Vidraca : Panel
    {
        public Vidraca() { SetStyle(Tema.Pintado, true); }
        protected override void OnPaint(PaintEventArgs e) => Tema.Atras(e.Graphics, this);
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
            using (var p = Tema.Redondo(0, 0, 34 * k, 34 * k, 9 * k)) using (var b = new LinearGradientBrush(new RectangleF(-1, -1, 36 * k, 36 * k), Tema.LogoAzul, Tema.LogoVerde, 45f)) g.FillPath(b, p);
            Tema.Icone(g, "sistema", 8 * k, 8 * k, Color.White);
            Tema.Escrever(g, "OtimizaPC", Tema.Forte(22), Color.White, new RectangleF(46 * k, 0, Width - 46 * k, 33 * k), false, 0, StringAlignment.Center);
        }
    }

    /// <summary>Linha fina de divisão.</summary>
    class Risco : Peca { protected override void Pintar(Graphics g) { using (var b = new SolidBrush(ForeColor)) g.FillRectangle(b, -1, -1, Width + 2, Height + 2); } }

    /// <summary>Filete com as cores da logo.</summary>
    class Filete : Peca
    {
        protected override void Pintar(Graphics g)
        {
            using (var b = new LinearGradientBrush(new RectangleF(0, -1, 10, Height + 2), Color.Black, Color.Black, 90f)
            { InterpolationColors = new ColorBlend { Colors = new[] { Tema.LogoAzul, Tema.LogoTurquesa, Tema.LogoVerde, Tema.LogoLimao }, Positions = new[] { 0f, .4f, .75f, 1f } } })
                g.FillRectangle(b, -1, -1, Width + 2, Height + 2);
        }
    }

    /// <summary>Fundo arredondado das abas.</summary>
    class Calha : Panel
    {
        public Calha() { SetStyle(Tema.Pintado, true); BackColor = Tema.Escuro2; }
        protected override void OnPaint(PaintEventArgs e) { e.Graphics.Clear(Parent.BackColor); Tema.Caixa(Tema.Suave(e.Graphics), BackColor, 0, 0, Width, Height, 12 * Tema.K); }
    }

    /// <summary>Aba de perfil: fraco, médio ou bom.</summary>
    class Aba : RadioButton
    {
        public int Nivel; public string Titulo, Descricao; bool recomendado; float luz;
        public bool Recomendado { get => recomendado; set { recomendado = value; Invalidate(); } }
        public Aba() { SetStyle(Tema.Pintado, true); Cursor = Cursors.Hand; }
        void Acender(float ate) { float de = luz; Anima.Ir(this, 140, t => { luz = de + (ate - de) * t; Invalidate(); }); }
        protected override void OnMouseEnter(EventArgs e) { Acender(1); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { Acender(0); base.OnMouseLeave(e); }
        protected override void OnCheckedChanged(EventArgs e) { Invalidate(); base.OnCheckedChanged(e); }
        protected override void OnGotFocus(EventArgs e) { Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Invalidate(); base.OnLostFocus(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = Tema.Suave(e.Graphics); float k = Tema.K; g.Clear(Parent.BackColor);
            if (Checked) Tema.Caixa(g, Color.White, 0, 0, Width, Height, 9 * k);
            else if (luz > 0) Tema.Caixa(g, Tema.Mistura(Tema.Escuro2, Tema.Linha, luz), 0, 0, Width, Height, 9 * k);
            var cor = Checked ? Tema.Tinta : Tema.Mistura(Tema.Apagado, Color.White, luz);
            var f = Tema.Forte(14); float w = Tema.Medir(g, Titulo, f).Width, total = 14 * k + 7 * k + w + (recomendado ? 12 * k : 0), x = (Width - total) / 2;
            Tema.Forca(g, x, (Height - 13 * k) / 2, 4 - Nivel, Checked ? Tema.LogoAzul : cor, Color.FromArgb(70, cor));
            Tema.Escrever(g, Titulo, f, cor, new RectangleF(x + 21 * k, 0, w + 4 * k, Height), false, 0, StringAlignment.Center);
            if (recomendado) using (var b = new SolidBrush(Checked ? Tema.BarraVerde : Tema.Verde)) g.FillEllipse(b, x + 21 * k + w + 6 * k, Height / 2f - 3 * k, 6 * k, 6 * k);
            if (Focused && ShowFocusCues) Tema.Borda(g, Tema.Ciano, 0, 0, Width, Height, 9 * k, 2 * k);
        }
    }

    /// <summary>Lista do que o perfil faz. Diminui a letra se não couber.</summary>
    class Itens : Peca
    {
        List<string> itens = new List<string>(); float t = 1;
        public void Definir(List<string> l) { if (l == itens) return; itens = l; Anima.Ir(this, 260, v => { t = v; Invalidate(); }); }
        protected override void Pintar(Graphics g)
        {
            float px = 14; while (px > 11 && Altura(g, px, false) > Height) px--;
            Altura(g, px, true);
        }
        float Altura(Graphics g, float px, bool pinta)
        {
            var f = Tema.F(px); float k = Tema.K, y = 0, w = Width - 15 * k, vao = (px > 12 ? 7 : 5) * k, desliza = (1 - t) * 8 * k;
            foreach (var i in itens)
            {
                float h = Tema.Medir(g, i, f, w).Height;
                if (pinta)
                {
                    using (var b = new SolidBrush(Tema.Mistura(BackColor, Tema.Ciano, t))) g.FillEllipse(b, 1 * k, y + desliza + px * k * .55f, 5 * k, 5 * k);
                    Tema.Escrever(g, i, f, Tema.Mistura(BackColor, Tema.Suave2, t), new RectangleF(15 * k, y + desliza, w, h + 2), true);
                }
                y += h + vao;
            }
            return y - vao;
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
            float k = Tema.K, alt = 28 * k; int cabem = Math.Max(1, (int)(Height / alt)), pula = Math.Max(0, itens.Count - cabem);
            for (int n = pula; n < itens.Count; n++)
            {
                var i = itens[n]; float y = (n - pula) * alt, d = 16 * k, m = (alt - d) / 2;
                if (!i.Fim) Tema.Caixa(g, Tema.Linha, 0, y, Width, alt, 8 * k);
                if (i.Fim) Tema.Marca(g, 7 * k, y + m, d, i.Aviso);
                else using (var l = new Pen(Tema.Ciano, 2 * k)) g.DrawEllipse(l, 8 * k, y + m + k, d - 2 * k, d - 2 * k);
                Tema.Escrever(g, i.Nome, i.Fim ? Tema.F(14) : Tema.Forte(14), i.Fim ? Tema.Suave2 : Color.White, new RectangleF(32 * k, y, Width - 36 * k, alt), false, 0, StringAlignment.Center);
            }
        }
    }

    /// <summary>Liga e desliga um programa pra instalar.</summary>
    class Interruptor : CheckBox
    {
        public string Nota = ""; float pos;
        public Interruptor() { SetStyle(Tema.Pintado, true); Cursor = Cursors.Hand; }
        protected override void OnCheckedChanged(EventArgs e) { float de = pos, ate = Checked ? 1 : 0; Anima.Ir(this, 180, t => { pos = de + (ate - de) * t; Invalidate(); }); base.OnCheckedChanged(e); }
        protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnGotFocus(EventArgs e) { Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Invalidate(); base.OnLostFocus(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = Tema.Suave(e.Graphics); float k = Tema.K, w = 36 * k, h = 20 * k, x = Width - w - 1, y = (Height - h) / 2; g.Clear(Parent.BackColor);
            Tema.Escrever(g, Text, Tema.F(14), Enabled ? Tema.Claro : Tema.Apagado, new RectangleF(0, 0, Width - 60 * k, Height), false, 0, StringAlignment.Center);
            if (Nota != "") { Tema.Escrever(g, Nota, Tema.Forte(13), Tema.Verde, new RectangleF(0, 0, Width, Height), false, StringAlignment.Far, StringAlignment.Center); return; }
            Tema.Caixa(g, !Enabled ? Tema.Escuro2 : Tema.Mistura(Tema.Linha, Tema.BarraVerde, pos), x, y, w, h, h / 2);
            using (var b = new SolidBrush(Enabled ? Color.White : Tema.Linha)) g.FillEllipse(b, x + 3 * k + (w - h) * pos, y + 3 * k, h - 6 * k, h - 6 * k);
            if (Focused && ShowFocusCues) Tema.Borda(g, Tema.Ciano, x, y, w, h, h / 2, 2 * k);
        }
    }

    /// <summary>Botão do palco: branco (principal) ou de vidro.</summary>
    class Botao : Button
    {
        readonly bool principal; protected bool Aperto; protected float Luz;
        public Botao(string t, bool principal = false) { Text = t; this.principal = principal; SetStyle(Tema.Pintado, true); Cursor = Cursors.Hand; }
        void Acender(float ate) { float de = Luz; Anima.Ir(this, 140, t => { Luz = de + (ate - de) * t; Invalidate(); }); }
        protected override void OnMouseEnter(EventArgs e) { Acender(1); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { Acender(0); base.OnMouseLeave(e); }
        protected override void OnMouseDown(MouseEventArgs e) { Aperto = true; Invalidate(); base.OnMouseDown(e); }
        protected override void OnMouseUp(MouseEventArgs e) { Aperto = false; Invalidate(); base.OnMouseUp(e); }
        protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnPaint(PaintEventArgs e)
        {
            Tema.Atras(e.Graphics, this); var g = Tema.Suave(e.Graphics); Desenhar(g, Tema.K);
            if (Focused && ShowFocusCues) Tema.Borda(g, Tema.Ciano, 0, 0, Width, Height, 12 * Tema.K, 2 * Tema.K);
        }
        protected virtual void Desenhar(Graphics g, float k)
        {
            Color cor;
            if (principal && Enabled)
            {
                Tema.Caixa(g, Aperto ? Color.FromArgb(205, 220, 238) : Tema.Mistura(Color.FromArgb(242, 247, 253), Color.White, Luz), 0, 0, Width, Height, 12 * k);
                cor = Tema.LogoAzul;
            }
            else { Tema.Vidro(g, 0, 0, Width, Height, 12 * k, !Enabled ? .5f : Aperto ? .8f : 1 + Luz); cor = Enabled ? Color.White : Color.FromArgb(120, 156, 196); }
            Tema.Escrever(g, Text, Tema.Forte(principal ? 16 : 14), cor, new RectangleF(0, 0, Width, Height - k), false, StringAlignment.Center, StringAlignment.Center);
        }
    }

    /// <summary>Quadradinho de ação com ícone, nome e explicação.</summary>
    class Azulejo : Botao
    {
        readonly string icone, nota;
        public Azulejo(string icone, string t, string nota) : base(t) { this.icone = icone; this.nota = nota; }
        protected override void Desenhar(Graphics g, float k)
        {
            Tema.Vidro(g, 0, 0, Width, Height, 12 * k, !Enabled ? .5f : Aperto ? .8f : 1 + Luz);
            var cor = Enabled ? Color.White : Color.FromArgb(120, 156, 196);
            Tema.Icone(g, icone, 12 * k, 11 * k, Enabled ? Tema.Mistura(Tema.Ciano, Color.White, Luz) : cor);
            var f = Tema.Forte(14); if (Tema.Medir(g, Text, f).Width > Width - 18 * k) f = Tema.Forte(13);
            Tema.Escrever(g, Text, f, cor, new RectangleF(12 * k, 34 * k, Width - 14 * k, 20 * k));
            Tema.Escrever(g, nota, Tema.F(12), Enabled ? Tema.AzulTexto : cor, new RectangleF(12 * k, 53 * k, Width - 16 * k, 34 * k), true);
        }
    }

    /// <summary>Barra de progresso do palco.</summary>
    class Barra : Peca
    {
        double valor; Color cor = Color.White;
        public void Definir(double v, Color c)
        {
            v = Math.Max(0d, Math.Min(1d, v)); cor = c; if (v <= 0) { Anima.Ir(this, 1, t => { }); valor = 0; Invalidate(); return; }
            double de = valor; Anima.Ir(this, 400, t => { valor = de + (v - de) * t; Invalidate(); });
        }
        protected override void Pintar(Graphics g)
        { Tema.Caixa(g, Color.FromArgb(40, 255, 255, 255), 0, 0, Width, Height, Height / 2f); if (valor > 0) Tema.Caixa(g, cor, 0, 0, Math.Max(Height, (float)(Width * valor)), Height, Height / 2f); }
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
        protected override void Pintar(Graphics g) { g.Clear(Color.White); if (alvo != null) Desenhar(g, true, Width); using (var l = new Pen(Color.FromArgb(150, 165, 185))) { g.PixelOffsetMode = PixelOffsetMode.Default; g.DrawRectangle(l, 0, 0, Width - 1, Height - 1); } }
        Size Desenhar(Graphics g, bool pinta, int largura)
        {
            var t = textos[alvo]; float k = Tema.K, m = 14 * k, rec = 14 * k, y = 11 * k, util = largura - 2 * m;
            Font ft = Tema.Forte(15), fi = Tema.F(13); var s = Tema.Medir(g, t.Key, ft); float maior = s.Width;
            if (pinta) Tema.Escrever(g, t.Key, ft, Tema.Tinta, new RectangleF(m, y, util + 4 * k, s.Height + 2));
            y += s.Height + 5 * k;
            foreach (var i in t.Value)
            {
                s = Tema.Medir(g, i, fi, util - rec);
                if (pinta)
                {
                    using (var b = new SolidBrush(Tema.LogoAzul)) g.FillEllipse(b, m, y + 7 * k, 5 * k, 5 * k);
                    Tema.Escrever(g, i, fi, Tema.Tinta, new RectangleF(m + rec, y, util - rec + 2, s.Height + 4), true);
                }
                maior = Math.Max(maior, s.Width + rec); y += s.Height + 4 * k;
            }
            return new Size((int)Math.Ceiling(Math.Min(maior + 3, util) + 2 * m), (int)(y + 8 * k));
        }
    }

    /// <summary>Botão claro pra usar em cima do fundo escuro.</summary>
    class BotaoEscuro : Botao
    {
        public BotaoEscuro(string t) : base(t) { }
        protected override void Desenhar(Graphics g, float k)
        {
            Tema.Caixa(g, Aperto ? Tema.Apagado : Tema.Mistura(Tema.Claro, Color.White, Luz), 0, 0, Width, Height, 9 * k);
            Tema.Escrever(g, Text, Tema.Forte(14), Tema.Tinta, new RectangleF(0, 0, Width, Height - k), false, StringAlignment.Center, StringAlignment.Center);
        }
    }
}
