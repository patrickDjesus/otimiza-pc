using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Threading;
using System.Windows.Forms;

namespace OtimizaPC
{
    class Janela : Form
    {
        readonly Panel inicio = new Panel(), execucao = new Panel();
        readonly Label pc = new Label(), ram = new Label(), disco = new Label(), descricao = new Label(), passo = new Label(), titulo = new Label();
        readonly Medidor mRam = new Medidor(), mDisco = new Medidor(), progresso = new Medidor();
        readonly Cartao[] cartoes;
        readonly CheckBox[] progs = new CheckBox[3];
        readonly ListaPassos lista = new ListaPassos();
        readonly Label tempo = new Label();
        readonly System.Windows.Forms.Timer relogio = new System.Windows.Forms.Timer { Interval = 500 };
        DateTime comeco;
        readonly RichTextBox log = new RichTextBox();
        readonly Button otimizar = new Botao("Otimizar", true), simular = new Botao("Simular"), voltar = new Botao("Voltar"),
            reiniciar = new Botao("Reiniciar agora", true);
        readonly Elo instalar = new Elo("Só instalar"), limpeza = new Elo("Limpeza profunda"), diagnostico = new Elo("Diagnóstico"), desfazer = new Elo("Desfazer"),
            relatorios = new Elo("Abrir relatórios"), detalhes = new Elo("Ver detalhes"), atualizar = new Elo("");
        readonly Dictionary<string, string> info = new Dictionary<string, string>();
        readonly List<KeyValuePair<string, Color>> linhas = new List<KeyValuePair<string, Color>>();
        readonly Dica dica = new Dica();
        Atualizacao nova; bool rodando, pronto; string mudancas = "0", avisos = "0";
        static readonly string[] Ids = { "Google.Chrome", "TheDocumentFoundation.LibreOffice", "7zip.7zip" };
        static readonly string[] Nomes = { "Google Chrome", "LibreOffice", "7-Zip" };

        public Janela()
        {
            SuspendLayout();
            AutoScaleDimensions = new SizeF(96, 96); AutoScaleMode = AutoScaleMode.Dpi;
            ClientSize = new Size(720, 600); FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen; BackColor = Tema.Fundo; ForeColor = Tema.Texto; Font = Tema.F(9.5f);
            Text = "OtimizaPC";
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

            Por(this, new Faixa(), 0, 0, 720, 5);
            Rotulo(this, "OtimizaPC", 36, 28, 300, 42, Tema.F(21, true), Tema.Texto);
            Rotulo(this, "Exclusivo Prefeitura de Laguna - Setor de TI", 39, 72, 360, 22, Tema.F(9.5f), Tema.Fraco);
            var logo = new PictureBox { SizeMode = PictureBoxSizeMode.Zoom, AccessibleName = "Prefeitura de Laguna" };
            using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("logo")) using (var i = Image.FromStream(s)) logo.Image = new Bitmap(i);
            Por(this, logo, 468, 26, 212, 72);
            Por(this, inicio, 0, 116, 720, 484); Por(this, execucao, 0, 116, 720, 484); execucao.Visible = false;

            // situação do PC
            var q = new Quadro(); Por(inicio, q, 40, 0, 640, 92);
            Rotulo(q, pc, "Analisando o PC...", 16, 12, 608, 22, Tema.F(9.5f), Tema.Texto);
            Rotulo(q, ram, "Memória", 16, 42, 290, 20, Tema.F(9), Tema.Fraco); Por(q, mRam, 18, 66, 290, 7);
            Rotulo(q, disco, "Disco C", 330, 42, 290, 20, Tema.F(9), Tema.Fraco); Por(q, mDisco, 332, 66, 290, 7);

            // perfis
            cartoes = new[] {
                new Cartao { Nivel = 3, Titulo = "PC fraco", Resumo = "Brutal: corta tudo", Descricao = "Corta tudo que não faz falta: visual no osso, sem indexação, sem notificações e sem OneDrive parado." },
                new Cartao { Nivel = 2, Titulo = "PC médio", Resumo = "Razoável: tira o excesso", Descricao = "Tira o excesso: apps inúteis, widgets, animações, cache dos navegadores e programas que abrem sozinhos." },
                new Cartao { Nivel = 1, Titulo = "PC bom", Resumo = "Só o básico", Descricao = "Só o básico: limpa os temporários e tira telemetria e propaganda." } };
            for (int i = 0; i < 3; i++)
            {
                cartoes[i].AccessibleName = cartoes[i].Text = cartoes[i].Titulo; Por(inicio, cartoes[i], 39 + i * 217, 110, 208, 84);
                cartoes[i].CheckedChanged += (s, e) => descricao.Text = Escolhido.Descricao;
            }
            Rotulo(inicio, descricao, "", 39, 206, 642, 42, Tema.F(9.5f), Tema.Fraco);

            // programas
            Rotulo(inicio, "Instalar junto", 39, 264, 104, 22, Tema.F(9.5f, true), Tema.Texto);
            Rotulo(inicio, "O download soma uns minutos, depende da internet.", 146, 264, 530, 22, Tema.F(9.5f), Tema.Fraco);
            for (int i = 0; i < 3; i++)
            {
                progs[i] = new CheckBox { Text = Nomes[i], Font = Tema.F(9.5f), ForeColor = Tema.Texto, Cursor = Cursors.Hand };
                Por(inicio, progs[i], 42 + i * 217, 292, 208, 26);
                progs[i].CheckedChanged += (s, e) => Liberar();
            }

            Por(inicio, otimizar, 39, 344, 425, 50); Por(inicio, simular, 473, 344, 208, 50);
            Por(inicio, new Label { BackColor = Tema.Trilho }, 40, 416, 640, 1);
            int x = 38;
            foreach (var elo in new[] { instalar, limpeza, diagnostico, desfazer }) { Solto(inicio, elo, x, 434); x += elo.PreferredSize.Width + 18; }
            Solto(inicio, atualizar, 500, 434);
            TextoVersao("Versão " + Atualizacao.Atual); atualizar.Enabled = false; atualizar.DisabledLinkColor = Tema.Fraco;

            otimizar.Click += (s, e) => Comecar("Otimizando", Opcao() + (Marcados() != "" ? " /instalar" : ""));
            simular.Click += (s, e) => Comecar("Simulação", Opcao() + (Marcados() != "" ? " /instalar" : "") + " /simular");
            instalar.LinkClicked += (s, e) => Comecar("Instalando programas", "/instalar");
            limpeza.LinkClicked += (s, e) =>
            {
                if (MessageBox.Show(this, "Apaga sobras de atualizações antigas do Windows. Leva de 5 a 30 minutos, então é bom pra quando o PC estiver parado.\n\nComeçar agora?", "Limpeza profunda", MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes)
                    Comecar("Limpeza profunda", "/limpeza");
            };
            diagnostico.LinkClicked += (s, e) => Comecar("Diagnóstico", "/diagnostico");
            atualizar.LinkClicked += (s, e) => Atualizar();
            desfazer.LinkClicked += (s, e) =>
            {
                if (MessageBox.Show(this, "Voltar as configurações ao que eram antes do OtimizaPC?\n\nApps removidos e arquivos apagados não voltam.", "Desfazer", MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes)
                    Comecar("Desfazendo", "/desfazer");
            };

            // execução
            Rotulo(execucao, titulo, "", 36, 0, 480, 36, Tema.F(16, true), Tema.Texto);
            Rotulo(execucao, tempo, "", 560, 8, 122, 24, Tema.F(11), Tema.Fraco); tempo.TextAlign = ContentAlignment.TopRight;
            Rotulo(execucao, passo, "", 39, 40, 642, 22, Tema.F(9.5f), Tema.Fraco);
            Por(execucao, progresso, 41, 74, 638, 10);
            Por(execucao, lista, 41, 104, 640, 270);
            log.ReadOnly = true; log.BorderStyle = BorderStyle.None; log.BackColor = Tema.Cinza; log.ForeColor = Tema.Texto;
            log.Font = new Font("Consolas", 9); log.DetectUrls = false; log.HideSelection = false; log.TabStop = false;
            Por(execucao, log, 40, 100, 640, 278);
            Solto(execucao, detalhes, 38, 390); Solto(execucao, relatorios, 164, 390);
            Por(execucao, voltar, 39, 420, 140, 44); Por(execucao, reiniciar, 473, 420, 208, 44);
            relogio.Tick += (s, e) => MostrarTempo();
            detalhes.LinkClicked += (s, e) => Detalhar(!log.Visible);
            voltar.Click += (s, e) => { execucao.Visible = false; inicio.Visible = true; Analisar(); };
            relatorios.LinkClicked += (s, e) => Process.Start(Motor.Pasta);
            reiniciar.Click += (s, e) =>
            {
                if (MessageBox.Show(this, "Salva o que tiver aberto. Reiniciar agora?", "Reiniciar", MessageBoxButtons.YesNo, MessageBoxIcon.Warning) == DialogResult.Yes)
                    Process.Start(new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "shutdown.exe"), "/r /t 5") { CreateNoWindow = true, UseShellExecute = false });
            };
            ResumeLayout(false); PerformLayout();

            FormClosing += (s, e) =>
            {
                if (!rodando || e.CloseReason == CloseReason.WindowsShutDown) return;
                e.Cancel = true;
                MessageBox.Show(this, "Ainda tô mexendo no PC. Espera terminar pra não deixar nada pela metade.", "OtimizaPC");
            };
            Controls.Add(dica);
            dica.Definir(simular, "Simular", new[] { "Mostra tudo que o perfil faria, sem mudar nada" });
            dica.Definir(instalar, "Só instalar", new[] { "Instala os programas marcados, sem otimizar" });
            dica.Definir(limpeza, "Limpeza profunda", new[] { "Apaga sobras de atualizações antigas do Windows", "Leva de 5 a 30 minutos, por isso fica separada" });
            dica.Definir(diagnostico, "Diagnóstico", new[] { "Mostra a situação do PC e o que abre junto com o Windows", "Não muda nada" });
            dica.Definir(desfazer, "Desfazer", new[] { "Volta as configurações ao que eram", "Apps removidos e arquivos apagados não voltam" });
            Shown += (s, e) => { Analisar(); ProcurarAtualizacao(); };
            Liberar();
        }

        static void Por(Control pai, Control c, int x, int y, int w, int h) { c.SetBounds(x, y, w, h); pai.Controls.Add(c); }
        static void Solto(Control pai, Control c, int x, int y) { c.Location = new Point(x, y); pai.Controls.Add(c); }
        // encosta na direita, qualquer que seja o tamanho do texto
        void TextoVersao(string t) { atualizar.Text = t; atualizar.Left = simular.Right - atualizar.PreferredSize.Width; }
        void Detalhar(bool sim)
        {
            log.Visible = sim; lista.Visible = !sim; detalhes.Text = sim ? "Esconder detalhes" : "Ver detalhes"; if (!sim) return;
            // escondida, a caixa de texto perde as cores; por isso escreve tudo de novo ao abrir
            log.Clear(); foreach (var l in linhas) Pintar(l.Key, l.Value);
        }
        static void Rotulo(Control pai, string t, int x, int y, int w, int h, Font f, Color c) => Rotulo(pai, new Label(), t, x, y, w, h, f, c);
        static void Rotulo(Control pai, Label l, string t, int x, int y, int w, int h, Font f, Color c)
        { l.Text = t; l.Font = f; l.ForeColor = c; l.UseMnemonic = false; Por(pai, l, x, y, w, h); }

        Cartao Escolhido => cartoes.FirstOrDefault(c => c.Checked) ?? cartoes[1];
        string Opcao() => new[] { "", "/bom", "/medio", "/fraco" }[Escolhido.Nivel];
        string Marcados() => string.Join(",", Ids.Where((id, i) => progs[i].Checked));
        void Liberar()
        {
            foreach (var b in new Control[] { otimizar, simular, limpeza, diagnostico, desfazer }) b.Enabled = pronto;
            instalar.Enabled = pronto && Marcados() != "";
        }
        // as linhas chegam de outra thread; se a janela já fechou, ignora
        void NaTela(Action a) { try { if (!IsDisposed) BeginInvoke(a); } catch (InvalidOperationException) { } }

        double Num(string k) => info.TryGetValue(k, out var v) && double.TryParse(v.Replace(',', '.'), NumberStyles.Any, CultureInfo.InvariantCulture, out var n) ? n : 0;
        string Txt(string k) => info.TryGetValue(k, out var v) ? v : "?";

        void Analisar()
        {
            pronto = false; Liberar(); info.Clear(); pc.Text = "Analisando o PC..."; pc.ForeColor = Tema.Texto;
            var tem = new Dictionary<string, bool>(); var faz = new Dictionary<int, List<string>>(); string falou = "";
            Motor.Rodar("/pc", null, l => NaTela(() =>
            {
                if (l[0] == "I" && l.Length > 2) info[l[1]] = l[2];
                else if (l[0] == "D" && l.Length > 2 && int.TryParse(l[1], out var nv)) { if (!faz.ContainsKey(nv)) faz[nv] = new List<string>(); faz[nv].Add(l[2]); }
                else if (l[0] == "A" && l.Length > 3) tem[l[1]] = l[3] == "True";
                else if (l[0] == "L" && l.Length > 2 && l[1] == "Red") falou = l[2].Trim();
            }), (cod, erro) => NaTela(() =>
            {
                if (cod != 0 || !info.ContainsKey("Recomendado"))
                {
                    pc.Text = falou != "" ? falou : "Não consegui analisar esse PC. " + erro.Split('\n')[0];
                    pc.ForeColor = Tema.Vermelho; return;
                }
                int corte = Txt("Windows").IndexOf(" (", StringComparison.Ordinal);
                pc.Text = (corte > 0 ? Txt("Windows").Substring(0, corte) : Txt("Windows")) + "  ·  " + Txt("Cpu") + "  ·  " + (Txt("Notebook") == "True" ? "notebook" : "desktop") + (Txt("Dominio") == "True" ? ", no domínio" : "");
                double r = Num("RamGB") > 0 ? Num("RamUsoMB") / 1024 / Num("RamGB") : 0, d = Num("TotalGB") > 0 ? 1 - Num("LivreGB") / Num("TotalGB") : 0;
                ram.Text = string.Format("Memória: {0:0}% de {1} GB", r * 100, Txt("RamGB"));
                disco.Text = string.Format("Disco ({0}): {1:0}% de {2} GB", Txt("Disco"), d * 100, Txt("TotalGB"));
                mRam.Definir(r, Cor(r, .7, .85)); mDisco.Definir(d, Cor(d, .8, .9));
                foreach (var c in cartoes) { if (faz.TryGetValue(c.Nivel, out var itens)) dica.Definir(c, "O que o " + c.Titulo + " faz", itens); c.Recomendado = c.Nivel == (int)Num("Recomendado"); if (c.Recomendado) c.Checked = true; }
                for (int i = 0; i < 3; i++)
                {
                    bool ja = tem.TryGetValue(Ids[i], out var t) && t;
                    progs[i].Text = Nomes[i] + (ja ? " (já tem)" : ""); progs[i].Enabled = !ja; progs[i].Checked = !ja;
                }
                pronto = true; Liberar(); otimizar.Focus();
            }));
        }
        static Color Cor(double v, double amarelo, double vermelho) => v > vermelho ? Tema.BarraVermelha : v > amarelo ? Tema.BarraAmarela : Tema.BarraVerde;

        void MostrarTempo() { var t = DateTime.Now - comeco; tempo.Text = string.Format("{0}:{1:00}", (int)t.TotalMinutes, t.Seconds); }
        void Comecar(string nome, string opcoes)
        {
            bool mexe = !opcoes.Contains("/simular") && !opcoes.Contains("/diagnostico");
            rodando = true; mudancas = avisos = "0"; titulo.Text = nome; passo.Text = "Começando..."; linhas.Clear(); log.Clear(); lista.Limpar(); progresso.Colorida = true; progresso.Definir(0, Tema.Azul);
            comeco = DateTime.Now; MostrarTempo(); relogio.Start();
            voltar.Enabled = false; reiniciar.Visible = false; relatorios.Visible = false; Detalhar(!mexe);
            detalhes.Visible = mexe;
            inicio.Visible = false; execucao.Visible = true;
            Motor.Rodar(opcoes, Marcados(), l => NaTela(() => Receber(l)), (cod, erro) => NaTela(() =>
            {
                rodando = false; voltar.Enabled = true; relogio.Stop(); MostrarTempo(); lista.Fechar();
                relatorios.Visible = mexe && Directory.Exists(Motor.Pasta);
                if (erro != "") Escrever(erro, Tema.Vermelho);
                bool ok = cod == 0;
                progresso.Colorida = ok && avisos == "0"; progresso.Definir(1, !ok ? Tema.BarraVermelha : avisos != "0" ? Tema.BarraAmarela : Tema.BarraVerde);
                if (!ok || erro != "") Detalhar(true);
                if (!ok) { titulo.Text = "Deu problema"; passo.Text = "Dá uma olhada no texto abaixo pra ver o que houve."; }
                else if (!mexe) { titulo.Text = nome; passo.Text = opcoes.Contains("/simular") ? mudancas + " ações seriam feitas. Nada foi alterado." : "Nada foi alterado."; }
                else
                {
                    titulo.Text = "Pronto!";
                    bool volta = opcoes.Contains("/desfazer"), nada = volta && mudancas == "0";
                    string n = nada ? "Nada foi restaurado" : mudancas + (volta ? " configurações restauradas" : mudancas == "1" ? " ação feita" : " ações feitas");
                    passo.Text = n + (avisos == "0" ? "." : ", " + avisos + (avisos == "1" ? " aviso." : " avisos.")) + (avisos != "0" ? " Vê os avisos nos detalhes." : "") + (opcoes == "/instalar" || opcoes == "/limpeza" || nada ? "" : " Reinicia o PC pra valer tudo.");
                    reiniciar.Visible = opcoes != "/instalar" && opcoes != "/limpeza" && !nada;
                }
                voltar.Focus();
            }));
        }

        void Receber(string[] l)
        {
            if (l[0] == "P" && l.Length > 3 && int.TryParse(l[1], out var n) && int.TryParse(l[2], out var t) && t > 0)
            { lista.Comecar(l[3]); passo.Text = l[3] + "  ·  " + n + " de " + t; progresso.Definir((n - 1) / (double)t, Tema.Azul); }
            else if (l[0] == "R" && l.Length > 2) { mudancas = l[1]; avisos = l[2]; }
            else if (l[0] == "L" && l.Length > 2) { if (l[2].StartsWith("   ! ")) lista.Avisar(); Escrever(l[2], CorDe(l[1])); }
        }
        static Color CorDe(string c)
        {
            switch (c)
            {
                case "Red": return Tema.Vermelho;
                case "Yellow": return Tema.Amarelo;
                case "Green": return Tema.Verde;
                case "Cyan": case "DarkCyan": return Tema.Azul;
                case "DarkGray": return Tema.Fraco;
                default: return Tema.Texto;
            }
        }
        void Escrever(string t, Color c) { linhas.Add(new KeyValuePair<string, Color>(t, c)); if (log.Visible) Pintar(t, c); }
        void Pintar(string t, Color c)
        {
            log.SelectionStart = log.TextLength; log.SelectionLength = 0; log.SelectionColor = c;
            log.AppendText(t + "\n"); log.ScrollToCaret();
        }

        void ProcurarAtualizacao()
        {
            ThreadPool.QueueUserWorkItem(_ =>
            {
                try { File.Delete(Application.ExecutablePath + ".antigo"); } catch { }
                var a = Atualizacao.Procurar();
                if (a != null) NaTela(() => { nova = a; TextoVersao("Atualizar pra versão " + a.Versao); atualizar.Enabled = true; });
            });
        }
        void Atualizar()
        {
            if (rodando || nova == null) return;
            if (MessageBox.Show(this, "Tem versão nova: " + nova.Versao + "\n\n" + nova.Novidades + "\n\nAtualizar agora?", "Atualização", MessageBoxButtons.YesNo, MessageBoxIcon.Information) != DialogResult.Yes) return;
            rodando = true; Enabled = false; TextoVersao("Baixando...");
            string eu = Application.ExecutablePath;
            ThreadPool.QueueUserWorkItem(_ =>
            {
                string novo = null, erro = null;
                try { novo = nova.Aplicar(eu); } catch (Exception ex) { erro = ex.Message; }
                NaTela(() =>
                {
                    rodando = false; Enabled = true; TextoVersao("Atualizar pra versão " + nova.Versao);
                    if (erro != null) { MessageBox.Show(this, "Não deu pra atualizar: " + erro, "Atualização"); return; }
                    if (novo != eu) MessageBox.Show(this, "Não deu pra trocar o arquivo original. A versão nova ficou em:\n" + novo, "Atualização");
                    Programa.Soltar();
                    Process.Start(novo); Close();
                });
            });
        }
    }

    static class Programa
    {
        static Mutex unico;
        public static void Soltar() { if (unico != null) { unico.ReleaseMutex(); unico.Dispose(); unico = null; } }

        [STAThread]
        static void Main()
        {
            Application.EnableVisualStyles(); Application.SetCompatibleTextRenderingDefault(false);
            unico = new Mutex(true, "OtimizaPC-janela", out bool primeiro);
            if (!primeiro) { MessageBox.Show("O OtimizaPC já tá aberto.", "OtimizaPC"); return; }
            Application.Run(new Janela());
        }
    }
}
