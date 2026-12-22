using System;
using System.Drawing;
using System.Windows.Forms;

namespace OtimizaPC
{
    /// <summary>Janelinha que avisa da versão nova e pergunta se quer atualizar.</summary>
    class Aviso : Form
    {
        const int Larg = 460;
        readonly string versoes, novidades; readonly int altTexto;

        public Aviso(Atualizacao a)
        {
            versoes = "Da " + Atualizacao.Atual + " pra " + a.Versao; novidades = a.Novidades;
            using (var g = CreateGraphics()) altTexto = novidades == "" ? 0 : (int)Math.Ceiling(Tema.Medir(g, novidades, Tema.F(14), Tema.E(Larg - 56)).Height);
            Text = "Atualização do OtimizaPC"; AccessibleDescription = versoes + ". " + novidades;
            SetStyle(Tema.Pintado, true); AutoScaleMode = AutoScaleMode.None; FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.CenterParent; ShowInTaskbar = false; BackColor = Tema.Escuro;

            int topo = Tema.E(106) + (altTexto > 0 ? altTexto + Tema.E(24) : 0);
            Button sim = new Botao("Atualizar agora", true) { DialogResult = DialogResult.Yes }, nao = new Botao("Depois") { DialogResult = DialogResult.No };
            sim.SetBounds(Tema.E(28), topo, Tema.E(256), Tema.E(48)); nao.SetBounds(Tema.E(294), topo, Tema.E(138), Tema.E(48));
            Controls.Add(sim); Controls.Add(nao); AcceptButton = sim; CancelButton = nao;
            ClientSize = new Size(Tema.E(Larg), topo + Tema.E(76));
        }

        // sombra do próprio Windows em volta
        protected override CreateParams CreateParams { get { var p = base.CreateParams; p.ClassStyle |= 0x20000; return p; } }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = Tema.Suave(e.Graphics); float k = Tema.K; g.Clear(BackColor);
            Tema.Borda(g, Color.FromArgb(70, 98, 134), 0, 0, Width, Height, .1f, Math.Max(1, k));
            using (var b = new System.Drawing.Drawing2D.LinearGradientBrush(new RectangleF(-1, 0, Width + 2, 10), Color.Black, Color.Black, 0f)
            { InterpolationColors = new System.Drawing.Drawing2D.ColorBlend { Colors = new[] { Tema.LogoAzul, Tema.LogoTurquesa, Tema.LogoVerde, Tema.LogoLimao }, Positions = new[] { 0f, .4f, .75f, 1f } } })
                g.FillRectangle(b, 0, 0, Width, 4 * k);
            Tema.Caixa(g, Tema.Escuro2, 28 * k, 32 * k, 50 * k, 50 * k, 14 * k);
            Tema.Icone(g, "baixar", 44 * k, 48 * k, Tema.Verde);
            Tema.Escrever(g, "Tem versão nova!", Tema.Forte(22), Color.White, new RectangleF(94 * k, 28 * k, 340 * k, 34 * k));
            Tema.Escrever(g, versoes, Tema.F(14), Tema.Apagado, new RectangleF(94 * k, 60 * k, 340 * k, 22 * k));
            if (altTexto > 0) Tema.Escrever(g, novidades, Tema.F(14), Tema.Suave2, new RectangleF(28 * k, 104 * k, (Larg - 56) * k, altTexto + 4), true);
        }
    }
}
