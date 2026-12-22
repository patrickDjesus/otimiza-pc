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
        readonly Image logo = Tema.Logo(); readonly string nome = Environment.MachineName.ToUpperInvariant();
        bool ligado, fim; double feito; string passo = ""; Color cor = Color.White;

        public Palco() { SetStyle(Tema.Pintado, true); BackColor = Tema.Azul; }
        Rectangle Area => new Rectangle(0, 0, Tema.E(334), Height);

        public void MostrarPC() { ligado = false; Invalidate(Area); }
        public void MostrarAndamento(double v, string texto) { ligado = true; fim = false; feito = v; passo = texto; Invalidate(Area); }
        public void MostrarFim(string texto, Color c) { ligado = fim = true; feito = 1; passo = texto; cor = c; Invalidate(Area); }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = Tema.Suave(e.Graphics); float k = Tema.K; g.Clear(BackColor);
            // ondinhas da lagoa, com as cores da logo
            Onda(g, k, 622, 9, 0, Color.FromArgb(0, 130, 165)); Onda(g, k, 634, 8, 2.1, Color.FromArgb(0, 155, 110)); Onda(g, k, 646, 6, 4.2, Color.FromArgb(150, 190, 40));
            if (!e.ClipRectangle.IntersectsWith(Area)) return;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;

            // pé e base
            using (var b = new LinearGradientBrush(new RectangleF(0, 462 * k, 10, 72 * k), Color.FromArgb(150, 158, 172), Color.FromArgb(214, 219, 228), 90f))
                g.FillPolygon(b, new[] { new PointF(143 * k, 462 * k), new PointF(199 * k, 462 * k), new PointF(207 * k, 532 * k), new PointF(135 * k, 532 * k) });
            for (int i = 0; i < 6; i++) Tema.Caixa(g, Color.FromArgb(14, 0, 0, 30), (84 + i * 2) * k, (536 + i) * k, (174 - i * 4) * k, 14 * k, 7 * k);
            Tema.Caixa(g, Color.FromArgb(226, 230, 237), 96 * k, 528 * k, 150 * k, 11 * k, 5.5f * k);
            // moldura
            for (int i = 0; i < 10; i++) Tema.Caixa(g, Color.FromArgb(9, 0, 0, 30), (12 + i) * k, (136 + i) * k, (318 - 2 * i) * k, (344 - 2 * i) * k, (26 - i) * k);
            Tema.Caixa(g, Tema.Escuro, 18 * k, 130 * k, 306 * k, 334 * k, 20 * k);
            using (var b = new SolidBrush(ligado && !fim ? Tema.Amarelo : Tema.Verde)) g.FillEllipse(b, 168.5f * k, 452 * k, 5 * k, 5 * k);
            Tema.Caixa(g, ligado ? Color.FromArgb(18, 32, 52) : Color.White, 27 * k, 139 * k, 288 * k, 306 * k, 11 * k);
            if (ligado) Trabalho(g, k); else Dados(g, k);
        }

        void Onda(Graphics g, float k, float y, float alt, double fase, Color c)
        {
            if (Width < 2) return; int n = 41; var p = new PointF[n + 2];
            for (int i = 0; i < n; i++) p[i] = new PointF(Width * i / (n - 1f), (float)(y + alt * Math.Sin(fase + i * .42)) * k);
            p[n] = new PointF(Width, Height + 2); p[n + 1] = new PointF(0, Height + 2);
            using (var b = new SolidBrush(c)) g.FillPolygon(b, p);
        }

        static RectangleF R(float k, float x, float y, float w, float h) => new RectangleF(x * k, y * k, w * k, h * k);

        void Dados(Graphics g, float k)
        {
            const float x = 46, w = 250;
            g.DrawImage(logo, R(k, x - 2, 152, 150, 150f * logo.Height / logo.Width));
            float px = 23; while (px > 12 && Tema.Medir(g, nome, Tema.Mono(px)).Width > w * k) px--;
            Tema.Escrever(g, nome, Tema.Mono(px), Tema.Tinta, R(k, x, 216, w + 6, 30));
            px = 14; while (px > 10 && Tema.Medir(g, Sistema, Tema.Forte(px)).Width > w * k) px--;
            Tema.Escrever(g, Sistema, Tema.Forte(px), Tema.Tinta, R(k, x, 245, w + 6, 20));
            Tema.Escrever(g, Detalhe, Tema.F(12.5f), Tema.TintaFraca, R(k, x, 263, w + 4, 20));
            Uso(g, k, x, 292, w, "Memória", TxtRam, Ram, CorRam); Uso(g, k, x, 334, w, RotuloDisco, TxtDisco, Disco, CorDisco);
            Tema.Caixa(g, Color.FromArgb(238, 240, 244), x * k, 390 * k, w * k, 38 * k, 10 * k);
            using (var b = new SolidBrush(CorSituacao)) g.FillEllipse(b, R(k, x + 14, 405, 8, 8));
            Tema.Escrever(g, Situacao, Tema.Forte(13.5f), Tema.Tinta, R(k, x + 32, 390, w - 40, 38), false, 0, StringAlignment.Center);
        }

        static void Uso(Graphics g, float k, float x, float y, float w, string rotulo, string texto, double v, Color c)
        {
            Tema.Escrever(g, rotulo, Tema.Forte(12.5f), Tema.TintaFraca, R(k, x, y, w, 18));
            Tema.Escrever(g, texto, Tema.Mono(12), Tema.Tinta, R(k, x, y, w, 18), false, StringAlignment.Far);
            Tema.Caixa(g, Color.FromArgb(226, 229, 235), x * k, (y + 22) * k, w * k, 9 * k, 4.5f * k);
            if (v > 0) Tema.Caixa(g, c, x * k, (y + 22) * k, Math.Max(9, w * (float)Math.Min(1d, v)) * k, 9 * k, 4.5f * k);
        }

        void Trabalho(Graphics g, float k)
        {
            // anel de progresso
            var a = R(k, 101, 164, 140, 140);
            using (var p = new Pen(Color.FromArgb(38, 56, 82), 13 * k)) g.DrawEllipse(p, a);
            using (var p = new Pen(fim ? cor : Tema.Ciano, 13 * k) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                if (fim) g.DrawEllipse(p, a); else if (feito > 0) g.DrawArc(p, a, -90, (float)(360 * feito));
            if (fim)
                using (var p = new Pen(cor, 13 * k) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round })
                {
                    if (cor == Tema.Verde) g.DrawLines(p, new[] { new PointF(146 * k, 236 * k), new PointF(164 * k, 254 * k), new PointF(198 * k, 215 * k) });
                    else { g.DrawLine(p, 171 * k, 203 * k, 171 * k, 239 * k); g.DrawLine(p, 171 * k, 261 * k, 171 * k, 261.5f * k); }
                }
            else Tema.Escrever(g, (int)(feito * 100) + "%", Tema.Mono(32), Color.White, a, false, StringAlignment.Center, StringAlignment.Center);
            Tema.Escrever(g, passo, Tema.Forte(17), Color.White, R(k, 44, 326, 254, 52), true, StringAlignment.Center);
            Tema.Escrever(g, nome, Tema.Mono(12), Tema.Apagado, R(k, 44, 416, 254, 20), false, StringAlignment.Center);
        }
    }
}
