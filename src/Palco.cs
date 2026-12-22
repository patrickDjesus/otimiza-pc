using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace OtimizaPC
{
    /// <summary>Fundo azul com um monitor que mostra os dados do PC e, durante o trabalho, o andamento.</summary>
    class Palco : Panel
    {
        public string Sistema = "Analisando...", Detalhe = "", Situacao = "Só um instante", TxtRam = "", TxtDisco = "", RotuloDisco = "Disco C";
        public double Ram, Disco; public Color CorRam = Tema.BarraVerde, CorDisco = Tema.BarraVerde, CorSituacao = Tema.BarraAmarela;
        readonly string nome = Environment.MachineName.ToUpperInvariant();
        Bitmap logo, fundo; bool ligado, fim; double feito, cresce; string passo = ""; Color cor = Color.White; float mare, sopro = 1;

        public Palco() { SetStyle(Tema.Pintado, true); BackColor = Tema.Azul; }
        Rectangle Area => new Rectangle(0, 0, Tema.E(338), Tema.E(606));

        public void MostrarPC() { ligado = false; Anima.Ir(this, 900, t => { cresce = t; Invalidate(Area); }); }
        public void MostrarAndamento(double v, string texto)
        {
            if (!ligado || fim || v <= 0) feito = 0;
            ligado = true; fim = false; passo = texto; double de = feito; Anima.Ir(this, 450, t => { feito = de + (v - de) * t; Invalidate(Area); });
        }
        public void MostrarFim(string texto, Color c) { ligado = fim = true; passo = texto; cor = c; double de = feito; Anima.Ir(this, 600, t => { feito = de + (1 - de) * t; sopro = t; Invalidate(Area); }); }
        /// <summary>As ondas entram balançando e param. Paradas, não gastam nada.</summary>
        public void Ondular() => Anima.Ir("mare", 3500, t => { mare = t * 3; Invalidate(new Rectangle(0, Tema.E(606), Width, Height)); });

        /// <summary>Degradê com uma luz atrás do monitor. Fica pronto na memória pra não redesenhar toda hora.</summary>
        public Bitmap Fundo
        {
            get
            {
                if (fundo != null && fundo.Size == Size) return fundo;
                if (fundo != null) fundo.Dispose();
                float k = Tema.K; fundo = new Bitmap(Math.Max(1, Width), Math.Max(1, Height), System.Drawing.Imaging.PixelFormat.Format32bppPArgb);
                using (var g = Graphics.FromImage(fundo))
                {
                    fundo.SetResolution(g.DpiX, g.DpiY);
                    using (var b = new LinearGradientBrush(new Rectangle(-1, -1, Width + 2, Height + 2), Color.FromArgb(6, 40, 92), Color.FromArgb(0, 92, 152), 62f)) g.FillRectangle(b, 0, 0, Width, Height);
                    using (var p = new GraphicsPath())
                    {
                        p.AddEllipse(-230 * k, -120 * k, 800 * k, 800 * k);
                        using (var b = new PathGradientBrush(p) { CenterPoint = new PointF(171 * k, 280 * k), CenterColor = Color.FromArgb(120, 60, 160, 226), SurroundColors = new[] { Color.FromArgb(0, 60, 160, 226) } }) g.FillPath(b, p);
                    }
                }
                return fundo;
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Tema.Atras(e.Graphics, this); var g = Tema.Suave(e.Graphics); float k = Tema.K;
            if (e.ClipRectangle.Bottom > Tema.E(604))
            {
                Onda(g, k, 624, 8, mare, Color.FromArgb(90, Tema.LogoTurquesa)); Onda(g, k, 635, 7, 2.1 - mare * .7, Color.FromArgb(120, Tema.LogoVerde)); Onda(g, k, 647, 5, 4.2 + mare * .5, Color.FromArgb(170, Tema.LogoLimao));
            }
            if (!e.ClipRectangle.IntersectsWith(Area)) return;

            // pé e base
            using (var b = new LinearGradientBrush(new RectangleF(0, 450 * k, 10, 84 * k), Color.FromArgb(96, 106, 124), Color.FromArgb(216, 222, 232), 90f))
                g.FillPolygon(b, new[] { new PointF(147 * k, 452 * k), new PointF(195 * k, 452 * k), new PointF(201 * k, 526 * k), new PointF(141 * k, 526 * k) });
            for (int i = 0; i < 8; i++) Tema.Caixa(g, Color.FromArgb(12, 0, 0, 20), (76 + i * 3) * k, (529 + i * .6f) * k, (190 - i * 6) * k, 16 * k, 8 * k);
            using (var p = Tema.Redondo(99 * k, 523 * k, 144 * k, 9 * k, 4.5f * k)) using (var b = new LinearGradientBrush(new RectangleF(0, 522 * k, 10, 11 * k), Color.White, Color.FromArgb(176, 185, 200), 90f)) g.FillPath(b, p);
            // moldura fininha
            for (int i = 0; i < 12; i++) Tema.Caixa(g, Color.FromArgb(9, 0, 0, 20), (8 + i) * k, (124 + i) * k, (326 - 2 * i) * k, (348 - 2 * i) * k, (28 - i) * k);
            using (var p = Tema.Redondo(18 * k, 124 * k, 306 * k, 332 * k, 16 * k)) using (var b = new LinearGradientBrush(new RectangleF(0, 123 * k, 10, 334 * k), Color.FromArgb(44, 54, 72), Color.FromArgb(14, 20, 32), 90f)) g.FillPath(b, p);
            Tema.Borda(g, Color.FromArgb(70, 255, 255, 255), 18 * k, 124 * k, 306 * k, 332 * k, 16 * k, k);
            using (var b = new SolidBrush(ligado && !fim ? Tema.Amarelo : Tema.Verde)) g.FillEllipse(b, 169 * k, 446.5f * k, 4 * k, 4 * k);
            Tema.Caixa(g, ligado ? Color.FromArgb(14, 26, 44) : Color.White, 25 * k, 131 * k, 292 * k, 310 * k, 10 * k);
            if (ligado) Trabalho(g, k); else Dados(g, k);
        }

        void Onda(Graphics g, float k, float y, float alt, double fase, Color c)
        {
            if (Width < 2) return; int n = 41; var p = new PointF[n + 2];
            for (int i = 0; i < n; i++) p[i] = new PointF(Width * i / (n - 1f), (float)(y + alt * Math.Sin(fase + i * .3)) * k);
            p[n] = new PointF(Width, Height + 2); p[n + 1] = new PointF(0, Height + 2);
            using (var b = new SolidBrush(c)) g.FillPolygon(b, p);
        }

        static RectangleF R(float k, float x, float y, float w, float h) => new RectangleF(x * k, y * k, w * k, h * k);

        void Dados(Graphics g, float k)
        {
            const float x = 46, w = 250;
            if (logo == null)
                using (var i = Tema.Logo())
                {
                    logo = new Bitmap(Tema.E(150), Tema.E(150f * i.Height / i.Width));
                    using (var q = Graphics.FromImage(logo)) { q.Clear(Color.White); q.InterpolationMode = InterpolationMode.HighQualityBicubic; q.PixelOffsetMode = PixelOffsetMode.HighQuality; q.DrawImage(i, new Rectangle(0, 0, logo.Width, logo.Height)); }
                }
            g.DrawImage(logo, new Rectangle(Tema.E(x - 2), Tema.E(148), logo.Width, logo.Height));
            float px = 24; while (px > 13 && Tema.Medir(g, nome, Tema.Forte(px)).Width > w * k) px--;
            Tema.Escrever(g, nome, Tema.Forte(px), Tema.Tinta, R(k, x, 207, w + 6, 34));
            Tema.Escrever(g, Sistema, Tema.Forte(14), Tema.Tinta, R(k, x, 241, w + 6, 20));
            Tema.Escrever(g, Detalhe, Tema.F(13), Tema.TintaFraca, R(k, x, 261, w + 4, 20));
            Uso(g, k, x, 292, w, "Memória", TxtRam, Ram * cresce, CorRam); Uso(g, k, x, 335, w, RotuloDisco, TxtDisco, Disco * cresce, CorDisco);
            Tema.Caixa(g, Color.FromArgb(241, 244, 249), x * k, 386 * k, w * k, 38 * k, 10 * k);
            using (var b = new SolidBrush(CorSituacao)) g.FillEllipse(b, R(k, x + 14, 401, 8, 8));
            Tema.Escrever(g, Situacao, Tema.Forte(14), Tema.Tinta, R(k, x + 32, 385, w - 40, 38), false, 0, StringAlignment.Center);
        }

        static void Uso(Graphics g, float k, float x, float y, float w, string rotulo, string texto, double v, Color c)
        {
            Tema.Escrever(g, rotulo, Tema.F(13), Tema.TintaFraca, R(k, x, y, w, 18));
            Tema.Escrever(g, texto, Tema.Forte(13), Tema.Tinta, R(k, x, y, w, 18), false, StringAlignment.Far);
            Tema.Caixa(g, Color.FromArgb(230, 234, 241), x * k, (y + 22) * k, w * k, 7 * k, 3.5f * k);
            if (v > 0) Tema.Caixa(g, c, x * k, (y + 22) * k, Math.Max(7, w * (float)Math.Min(1d, v)) * k, 7 * k, 3.5f * k);
        }

        void Trabalho(Graphics g, float k)
        {
            var a = R(k, 96, 158, 150, 150);
            using (var p = new Pen(Color.FromArgb(30, 46, 70), 10 * k)) g.DrawEllipse(p, a);
            using (var p = new Pen(fim ? cor : Tema.Ciano, 10 * k) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                if (feito >= .999) g.DrawEllipse(p, a); else if (feito > .003) g.DrawArc(p, a, -90, (float)(360 * feito));
            if (fim)
            {
                var antes = g.Save(); g.TranslateTransform(171 * k, 233 * k); g.ScaleTransform(sopro, sopro); g.TranslateTransform(-171 * k, -233 * k);
                using (var p = new Pen(cor, 11 * k) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round })
                    if (cor == Tema.Verde) g.DrawLines(p, new[] { new PointF(144 * k, 235 * k), new PointF(163 * k, 254 * k), new PointF(199 * k, 214 * k) });
                    else { g.DrawLine(p, 171 * k, 202 * k, 171 * k, 239 * k); g.DrawLine(p, 171 * k, 261 * k, 171 * k, 261.5f * k); }
                g.Restore(antes);
            }
            else Tema.Escrever(g, (int)Math.Round(feito * 100) + "%", Tema.Fina(42), Color.White, a, false, StringAlignment.Center, StringAlignment.Center);
            Tema.Escrever(g, passo, Tema.Forte(18), Color.White, R(k, 42, 330, 258, 54), true, StringAlignment.Center);
            Tema.Escrever(g, nome, Tema.F(13), Tema.Apagado, R(k, 42, 408, 258, 20), false, StringAlignment.Center);
        }
    }
}
