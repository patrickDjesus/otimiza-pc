using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Linq;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace OtimizaPC
{
    /// <summary>As peças do PC em cartões, que aparecem conforme são lidas, e as dicas embaixo.</summary>
    class PainelPecas : Vidraca
    {
        class Cartao { public string Id, Nome, Valor, Estado = ""; public string[] Detalhes = new string[0]; public double Uso = -1; public float T; }
        readonly List<Cartao> cartoes = new List<Cartao>(); readonly List<string> dicas = new List<string>();
        readonly Timer brilho = new Timer { Interval = 40 }; DateTime inicio, proximo; bool acabou; float tDicas;
        public string Subtitulo = "";

        public PainelPecas()
        {
            brilho.Tick += (s, e) => { if (acabou || !Visible) brilho.Stop(); foreach (var c in cartoes) if (c.Valor == null) Invalidate(Lugar(cartoes.IndexOf(c))); };
        }
        public void Comecar()
        {
            cartoes.Clear(); dicas.Clear(); acabou = false; tDicas = 0; inicio = proximo = DateTime.UtcNow; Subtitulo = "Olhando as peças...";
            foreach (var p in new[] { "cpu|Processador", "gpu|Placa de vídeo", "ram|Memória", "placa|Placa-mãe", "disco|Disco", "rede|Rede", "sistema|Sistema", "inicio|Abre sozinho" })
                cartoes.Add(new Cartao { Id = p.Split('|')[0], Nome = p.Split('|')[1] });
            brilho.Start(); Invalidate();
        }
        public void Chegou(string id, string valor, string detalhes, double uso, string estado)
        {
            var c = cartoes.FirstOrDefault(x => x.Id == id); if (c == null) return;
            c.Valor = valor; c.Detalhes = detalhes.Split(new[] { '|' }, StringSplitOptions.RemoveEmptyEntries); c.Uso = uso; c.Estado = estado; c.T = 0;
            var l = Lugar(cartoes.IndexOf(c));
            // se vier tudo junto, entra um de cada vez
            var agora = DateTime.UtcNow; if (proximo < agora) proximo = agora;
            Anima.Ir(c, 450, t => { c.T = t; Invalidate(l); }, (int)(proximo - agora).TotalMilliseconds); proximo = proximo.AddMilliseconds(110);
        }
        public void Dica(string t) => dicas.Add(t);
        public void Terminar() { acabou = true; foreach (var c in cartoes) if (c.Valor == null) { c.Valor = "Não consegui ler"; c.T = 1; } Anima.Ir(dicas, 500, t => { tDicas = t; Invalidate(); }, Math.Max(0, (int)(proximo - DateTime.UtcNow).TotalMilliseconds)); }

        static Rectangle Lugar(int i) => new Rectangle(Tema.E(20 + i % 2 * 304), Tema.E(78 + i / 2 * 106), Tema.E(296), Tema.E(99));

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e); var g = Tema.Suave(e.Graphics); float k = Tema.K;
            Tema.Escrever(g, "Diagnóstico", Tema.Forte(26), Color.White, new RectangleF(20 * k, 14 * k, 260 * k, 36 * k));
            Tema.Escrever(g, Subtitulo, Tema.F(13), Tema.AzulTexto, new RectangleF(21 * k, 48 * k, 290 * k, 20 * k));
            for (int i = 0; i < cartoes.Count; i++) { var l = Lugar(i); if (e.ClipRectangle.IntersectsWith(l)) Pintar(g, k, cartoes[i], l); }
            if (tDicas > 0) Dicas(g, k);
        }

        void Pintar(Graphics g, float k, Cartao c, Rectangle l)
        {
            float x = l.X, y = l.Y, t = c.T; Tema.Vidro(g, x, y, l.Width, l.Height, 13 * k);
            // cor de trás do texto, pra ele surgir sem transparência (que tiraria a nitidez)
            var atras = Color.FromArgb(38, 98, 156); var cor = c.Estado == "ruim" ? Tema.Vermelho : c.Estado == "atencao" ? Tema.Amarelo : Tema.Ciano;
            Tema.Caixa(g, Color.FromArgb(c.Valor == null ? 18 : 18 + (int)(24 * t), c.Valor == null ? Color.White : cor), x + 12 * k, y + 12 * k, 34 * k, 34 * k, 10 * k);
            Tema.Icone(g, c.Id, x + 20 * k, y + 20 * k, c.Valor == null ? Color.FromArgb(150, 255, 255, 255) : Tema.Mistura(Color.White, cor, t));
            Tema.Escrever(g, c.Nome, Tema.F(12), Tema.AzulTexto, new RectangleF(x + 56 * k, y + 9 * k, 200 * k, 17 * k));
            if (c.Valor == null || t <= 0)
            {
                // enquanto não chega, uma luz passando
                double f = (DateTime.UtcNow - inicio).TotalSeconds * 1.1 % 1.6 - .3;
                Luz(g, k, x + 56 * k, y + 32 * k, 170 * k, x, l.Width, f); Luz(g, k, x + 56 * k, y + 56 * k, 214 * k, x, l.Width, f); Luz(g, k, x + 56 * k, y + 74 * k, 130 * k, x, l.Width, f);
                return;
            }
            float dy = (1 - t) * 9 * k, w = l.Width - 66 * k;
            var fv = Tema.Forte(16); if (Tema.Medir(g, c.Valor, fv).Width > w) fv = Tema.Forte(14);
            Tema.Escrever(g, c.Valor, fv, Tema.Mistura(atras, Color.White, t), new RectangleF(x + 56 * k, y + 25 * k + dy, w, 24 * k));
            bool barra = c.Uso >= 0;
            if (c.Detalhes.Length == 1) Tema.Escrever(g, c.Detalhes[0], Tema.F(12), Tema.Mistura(atras, Tema.AzulTexto, t), new RectangleF(x + 56 * k, y + 51 * k + dy, w, 36 * k), true);
            else for (int i = 0; i < Math.Min(2, c.Detalhes.Length); i++)
                Tema.Escrever(g, c.Detalhes[i], Tema.F(12), Tema.Mistura(atras, Tema.AzulTexto, t), new RectangleF(x + 56 * k, y + ((barra ? 48 : 52) + i * 18) * k + dy, w, 18 * k));
            if (barra)
            {
                Tema.Caixa(g, Color.FromArgb(36, 255, 255, 255), x + 56 * k, y + 86 * k, w, 5 * k, 2.5f * k);
                Tema.Caixa(g, cor, x + 56 * k, y + 86 * k, Math.Max(5 * k, w * (float)Math.Min(1, c.Uso) * t), 5 * k, 2.5f * k);
            }
            if (c.Estado == "ruim" || c.Estado == "atencao") using (var b = new SolidBrush(cor)) { float d = 8 * k * t; g.FillEllipse(b, x + l.Width - 18 * k - d / 2 + 2 * k, y + 18 * k - d / 2, d, d); }
        }
        static void Luz(Graphics g, float k, float x, float y, float w, float x0, float larg, double f)
        {
            Tema.Caixa(g, Color.FromArgb(22, 255, 255, 255), x, y, w, 9 * k, 4.5f * k);
            float c = x0 + (float)f * larg, m = 46 * k, a = Math.Max(x, c - m), b = Math.Min(x + w, c + m); if (b - a < 9 * k) return;
            Tema.Caixa(g, Color.FromArgb(34, 255, 255, 255), a, y, b - a, 9 * k, 4.5f * k);
        }
        void Dicas(Graphics g, float k)
        {
            float x = 20 * k, y = 502 * k, w = Tema.E(600), h = 140 * k, t = tDicas; var atras = Color.FromArgb(38, 98, 156);
            Tema.Vidro(g, x, y, w, h, 13 * k); Tema.Icone(g, "lampada", x + 20 * k, y + 14 * k, dicas.Count > 0 ? Tema.Amarelo : Tema.Verde);
            Tema.Escrever(g, dicas.Count > 0 ? "O que fazer nesse PC" : "Tudo certo por aqui", Tema.Forte(14), Tema.Mistura(atras, Color.White, t), new RectangleF(x + 50 * k, y + 12 * k, 400 * k, 22 * k));
            if (dicas.Count == 0) { Tema.Escrever(g, "Nada pedindo atenção. Esse PC tá redondo.", Tema.F(13), Tema.Mistura(atras, Tema.AzulTexto, t), new RectangleF(x + 50 * k, y + 36 * k, w - 64 * k, 20 * k)); return; }
            int cabem = dicas.Count > 5 ? 4 : dicas.Count;
            for (int i = 0; i < cabem; i++) Linha(dicas[i], i);
            if (dicas.Count > cabem) Linha("E mais " + (dicas.Count - cabem) + " em Ver texto", cabem);
            void Linha(string s, int i)
            {
                float yy = y + (36 + i * 19) * k; using (var b = new SolidBrush(Tema.Mistura(atras, Tema.Amarelo, t))) g.FillEllipse(b, x + 50 * k, yy + 7 * k, 4 * k, 4 * k);
                Tema.Escrever(g, s, Tema.F(13), Tema.Mistura(atras, Tema.Claro, t), new RectangleF(x + 62 * k, yy, w - 74 * k, 19 * k));
            }
        }
    }

    /// <summary>Nota do PC num mostrador, com processador e memória ao vivo embaixo.</summary>
    class Saude : Peca
    {
        const int N = 60; readonly List<float> cpu = new List<float>(), ram = new List<float>();
        readonly Timer giro = new Timer { Interval = 40 }, segundo = new Timer { Interval = 1000 };
        bool lendo; double nota; int alvo; string veredito = "", motivo = ""; float volta; long ocioso, total;

        [StructLayout(LayoutKind.Sequential)] class Memoria { public uint Tamanho = 64, Carga; public ulong Total, Livre, A, B, C, D, E; }
        [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx([In, Out] Memoria m);
        [DllImport("kernel32.dll")] static extern bool GetSystemTimes(out long ocioso, out long nucleo, out long usuario);

        public Saude() { giro.Tick += (s, e) => { volta += 9; Invalidate(new Rectangle(0, 0, Width, Tema.E(250))); }; segundo.Tick += (s, e) => Medir(); }
        public void Comecar() { lendo = true; nota = 0; veredito = "Analisando..."; motivo = "Leva uns segundinhos"; cpu.Clear(); ram.Clear(); total = 0; Medir(); giro.Start(); segundo.Start(); Invalidate(); }
        public void Terminar(int n)
        {
            lendo = false; giro.Stop(); alvo = n;
            veredito = n >= 85 ? "Tá em forma" : n >= 65 ? "Dá pro gasto" : n >= 45 ? "Tá sofrendo" : "Pede socorro";
            motivo = n >= 85 ? "Pouca coisa pra melhorar" : n >= 65 ? "Dá pra dar um gás" : "Olha as dicas ali do lado";
            Anima.Ir(this, 1300, t => { nota = alvo * t; Invalidate(new Rectangle(0, 0, Width, Tema.E(250))); });
        }
        public void Falhar() { lendo = false; giro.Stop(); alvo = 0; veredito = "Deu problema"; motivo = "Vê o texto pra saber o que houve"; Invalidate(); }
        public void Parar() { giro.Stop(); segundo.Stop(); }

        void Medir()
        {
            try
            {
                var m = new Memoria(); GlobalMemoryStatusEx(m); GetSystemTimes(out var o, out var n, out var u);
                long t = n + u; if (total > 0 && t > total) Por(cpu, 1f - (o - ocioso) / (float)(t - total)); ocioso = o; total = t; Por(ram, m.Carga / 100f);
            }
            catch (Exception)
            {
#if TESTE
                double s = cpu.Count; Por(cpu, (float)(.35 + .25 * Math.Sin(s * .5) + .1 * Math.Sin(s * 1.9))); Por(ram, (float)(.72 + .02 * Math.Sin(s * .4)));
#else
                segundo.Stop();
#endif
            }
            Invalidate(new Rectangle(0, Tema.E(250), Width, Height));
        }
        static void Por(List<float> l, float v) { l.Add(Math.Max(0, Math.Min(1, v))); if (l.Count > N) l.RemoveAt(0); }

        protected override void Pintar(Graphics g)
        {
            float k = Tema.K, cx = Width / 2f, cy = 98 * k, r = 74 * k; var cor = Tema.CorNota(nota / 100);
            // marquinhas em volta, como num velocímetro
            for (int i = 0; i <= 45; i++)
            {
                double a = (135 + i * 6) * Math.PI / 180; bool aceso = !lendo && nota / 100 * 45 >= i && nota > 0;
                using (var p = new Pen(aceso ? cor : Tema.Linha, 1.6f * k)) g.DrawLine(p, cx + (float)Math.Cos(a) * (r + 13 * k), cy + (float)Math.Sin(a) * (r + 13 * k), cx + (float)Math.Cos(a) * (r + 18 * k), cy + (float)Math.Sin(a) * (r + 18 * k));
            }
            using (var p = new Pen(Tema.Escuro2, 11 * k) { StartCap = LineCap.Round, EndCap = LineCap.Round }) g.DrawArc(p, cx - r, cy - r, 2 * r, 2 * r, 135, 270);
            using (var p = new Pen(lendo ? Tema.Ciano : cor, 11 * k) { StartCap = LineCap.Round, EndCap = LineCap.Round })
                if (lendo) { float v = (float)(.5 - .5 * Math.Cos(volta * Math.PI / 180)); g.DrawArc(p, cx - r, cy - r, 2 * r, 2 * r, 135 + v * 210, 60); }
                else if (nota > 0) g.DrawArc(p, cx - r, cy - r, 2 * r, 2 * r, 135, (float)(270 * nota / 100));
            if (!lendo && alvo > 0)
            {
                Tema.Escrever(g, ((int)Math.Round(nota)).ToString(), Tema.Fina(56), Color.White, new RectangleF(cx - 70 * k, cy - 46 * k, 140 * k, 76 * k), false, StringAlignment.Center, StringAlignment.Center);
                Tema.Escrever(g, "de 100", Tema.F(13), Tema.Apagado, new RectangleF(cx - 60 * k, cy + 30 * k, 120 * k, 20 * k), false, StringAlignment.Center);
            }
            Tema.Escrever(g, veredito, Tema.Forte(20), Color.White, new RectangleF(0, 186 * k, Width, 30 * k), false, StringAlignment.Center);
            Tema.Escrever(g, motivo, Tema.F(13), Tema.Apagado, new RectangleF(0, 215 * k, Width, 20 * k), false, StringAlignment.Center);

            using (var b = new SolidBrush(Tema.Linha)) g.FillRectangle(b, 24 * k, 252 * k, Width - 48 * k, k);
            Tema.Escrever(g, "Agora mesmo", Tema.Forte(14), Color.White, new RectangleF(24 * k, 264 * k, 200 * k, 22 * k));
            using (var b = new SolidBrush(Tema.Verde)) g.FillEllipse(b, Width - 35 * k - Tema.Medir(g, "ao vivo", Tema.F(12)).Width, 272 * k, 6 * k, 6 * k);
            Tema.Escrever(g, "ao vivo", Tema.F(12), Tema.Apagado, new RectangleF(24 * k, 266 * k, Width - 48 * k, 18 * k), false, StringAlignment.Far);
            Grafico(g, k, 294, "Processador", cpu, Tema.Ciano); Grafico(g, k, 406, "Memória", ram, Tema.Verde);
        }

        void Grafico(Graphics g, float k, float topo, string rotulo, List<float> v, Color c)
        {
            float x = 24 * k, w = Width - 48 * k, y = (topo + 24) * k, h = 72 * k;
            Tema.Escrever(g, rotulo, Tema.F(13), Tema.Suave2, new RectangleF(x, topo * k, 200 * k, 20 * k));
            Tema.Escrever(g, v.Count > 0 ? (int)Math.Round(v[v.Count - 1] * 100) + "%" : "...", Tema.Forte(14), c, new RectangleF(x, (topo - 1) * k, w, 20 * k), false, StringAlignment.Far);
            Tema.Caixa(g, Tema.Escuro2, x, y, w, h, 9 * k);
            using (var p = new Pen(Color.FromArgb(120, Tema.Linha), k)) for (int i = 1; i < 4; i++) g.DrawLine(p, x + 6 * k, y + h * i / 4, x + w - 6 * k, y + h * i / 4);
            if (v.Count < 2) return;
            float a = 8 * k, larg = w - 2 * a, passo = larg / (N - 1); var pts = new PointF[v.Count];
            for (int i = 0; i < v.Count; i++) pts[i] = new PointF(x + a + larg - (v.Count - 1 - i) * passo, y + h - 6 * k - v[i] * (h - 12 * k));
            var area = new List<PointF>(pts) { new PointF(pts[pts.Length - 1].X, y + h - 5 * k), new PointF(pts[0].X, y + h - 5 * k) };
            using (var b = new LinearGradientBrush(new RectangleF(0, y - 1, 10, h + 2), Color.FromArgb(110, c), Color.FromArgb(6, c), 90f)) g.FillPolygon(b, area.ToArray());
            using (var p = new Pen(c, 2 * k) { LineJoin = LineJoin.Round }) g.DrawLines(p, pts);
            using (var b = new SolidBrush(Color.White)) { var u = pts[pts.Length - 1]; g.FillEllipse(b, u.X - 2.5f * k, u.Y - 2.5f * k, 5 * k, 5 * k); }
        }
    }
}
