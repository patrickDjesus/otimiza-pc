using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Threading;
using System.Windows.Forms;

namespace OtimizaPC
{
    class Janela : Form
    {
        readonly Panel inicio = new Panel(), execucao = new Panel();
        readonly Label pc = new Label(), ram = new Label(), disco = new Label(), passo = new Label(), titulo = new Label(), estado = new Label();
        readonly Medidor mRam = new Medidor(), mDisco = new Medidor(), progresso = new Medidor();
        readonly Cartao[] cartoes;
        readonly CheckBox[] progs = new CheckBox[3];
        readonly RichTextBox log = new RichTextBox();
        readonly Button otimizar = new Botao("Otimizar", true), simular = new Botao("Simular"), instalar = new Botao("Só instalar"),
            diagnostico = new Botao("Diagnóstico"), desfazer = new Botao("Desfazer"), voltar = new Botao("Voltar"),
            reiniciar = new Botao("Reiniciar agora", true), relatorios = new Botao("Abrir relatórios"), atualizar = new Botao("");
        readonly Dictionary<string, string> info = new Dictionary<string, string>();
        Atualizacao nova; bool rodando, pronto; string mudancas = "0", avisos = "0";
        static readonly string[] Ids = { "Google.Chrome", "TheDocumentFoundation.LibreOffice", "7zip.7zip" };
        static readonly string[] Nomes = { "Google Chrome", "LibreOffice", "7-Zip" };

        public Janela()
        {
            SuspendLayout();
            AutoScaleDimensions = new SizeF(96, 96); AutoScaleMode = AutoScaleMode.Dpi;
            ClientSize = new Size(880, 640); FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen; BackColor = Tema.Fundo; ForeColor = Tema.Texto; Font = Tema.F(9.5f);
            Text = "OtimizaPC";
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

            Rotulo(this, "OtimizaPC", 24, 14, 300, 44, Tema.F(22, true), Tema.Texto);
            Rotulo(this, "Exclusivo Prefeitura de Laguna - Setor de TI  ·  versão " + Atualizacao.Atual, 27, 58, 500, 22, Tema.F(9.5f), Tema.Fraco);
            Por(this, atualizar, 616, 26, 240, 36); atualizar.Visible = false; atualizar.ForeColor = Tema.Amarelo; atualizar.Click += (s, e) => Atualizar();

            Por(this, inicio, 0, 92, 880, 548); Por(this, execucao, 0, 92, 880, 548); execucao.Visible = false;

            // situação do PC
            var cx = new Panel { BackColor = Tema.Painel }; Por(inicio, cx, 24, 0, 832, 112);
            Rotulo(cx, pc, "Analisando o PC...", 16, 12, 800, 40, Tema.F(9.5f), Tema.Texto);
            Rotulo(cx, ram, "Memória", 16, 58, 384, 20, Tema.F(9), Tema.Fraco); Por(cx, mRam, 18, 84, 380, 10);
            Rotulo(cx, disco, "Disco C", 430, 58, 384, 20, Tema.F(9), Tema.Fraco); Por(cx, mDisco, 432, 84, 380, 10);
            mRam.BackColor = mDisco.BackColor = Tema.Painel;

            // perfis
            Rotulo(inicio, "Qual o tipo desse PC?", 22, 128, 400, 26, Tema.F(11, true), Tema.Texto);
            cartoes = new[] {
                new Cartao { Nivel = 3, Titulo = "Fraco", Resumo = "Brutal: corta tudo que não faz falta", Itens = new[] { "Tudo do médio", "Visual no osso", "Sem indexação nem notificações", "Tira o OneDrive sem uso", "Limpeza profunda (demora mais)" } },
                new Cartao { Nivel = 2, Titulo = "Médio", Resumo = "Razoável: tira o excesso", Itens = new[] { "Tudo do bom", "Remove apps inúteis e widgets", "Menos programas ao ligar", "Sem animações e transparência", "Limpa cache dos navegadores" } },
                new Cartao { Nivel = 1, Titulo = "Bom", Resumo = "Só o básico", Itens = new[] { "Ponto de restauração", "Limpa arquivos temporários", "Sem telemetria e propaganda", "Navegador não fica escondido", "Cuida do disco" } } };
            for (int i = 0; i < 3; i++) { cartoes[i].AccessibleName = "PC " + cartoes[i].Titulo; cartoes[i].Text = cartoes[i].Titulo; Por(inicio, cartoes[i], 24 + i * 282, 160, 268, 180); }

            // programas
            Rotulo(inicio, "Instalar junto", 22, 356, 200, 26, Tema.F(11, true), Tema.Texto);
            for (int i = 0; i < 3; i++)
            {
                progs[i] = new CheckBox { Text = Nomes[i], Font = Tema.F(10), ForeColor = Tema.Texto, Cursor = Cursors.Hand };
                Por(inicio, progs[i], 28 + i * 230, 386, 224, 28);
                progs[i].CheckedChanged += (s, e) => Liberar();
            }
            Por(inicio, instalar, 736, 382, 120, 34);

            Por(inicio, otimizar, 24, 440, 260, 52); Por(inicio, simular, 300, 440, 172, 52);
            Por(inicio, diagnostico, 488, 440, 176, 52); Por(inicio, desfazer, 680, 440, 176, 52);
            Rotulo(inicio, estado, "", 22, 504, 834, 24, Tema.F(9), Tema.Fraco);

            otimizar.Click += (s, e) => Comecar("Otimizando: PC " + Escolhido.Titulo.ToLower(), Opcao() + (Marcados() != "" ? " /instalar" : ""));
            simular.Click += (s, e) => Comecar("Simulação: nada é alterado", Opcao() + (Marcados() != "" ? " /instalar" : "") + " /simular");
            instalar.Click += (s, e) => Comecar("Instalando programas", "/instalar");
            diagnostico.Click += (s, e) => Comecar("Diagnóstico", "/diagnostico");
            desfazer.Click += (s, e) =>
            {
                if (MessageBox.Show(this, "Voltar as configurações ao que eram antes do OtimizaPC?\n\nApps removidos e arquivos apagados não voltam.", "Desfazer", MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes)
                    Comecar("Desfazendo", "/desfazer");
            };

            // execução
            Rotulo(execucao, titulo, "", 22, 0, 834, 32, Tema.F(14, true), Tema.Texto);
            Rotulo(execucao, passo, "", 24, 36, 834, 22, Tema.F(9.5f), Tema.Fraco);
            Por(execucao, progresso, 26, 64, 828, 10); progresso.BackColor = Tema.Fundo;
            log.ReadOnly = true; log.BorderStyle = BorderStyle.None; log.BackColor = Tema.Painel; log.ForeColor = Tema.Texto;
            log.Font = new Font("Consolas", 9.5f); log.DetectUrls = false; log.HideSelection = false; log.TabStop = false;
            Por(execucao, log, 24, 90, 832, 384);
            Por(execucao, voltar, 24, 488, 140, 44); Por(execucao, relatorios, 180, 488, 170, 44); Por(execucao, reiniciar, 656, 488, 200, 44);
            voltar.Click += (s, e) => { execucao.Visible = false; inicio.Visible = true; Analisar(); };
            relatorios.Click += (s, e) => Process.Start(Motor.Pasta);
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
            Shown += (s, e) => { Analisar(); ProcurarAtualizacao(); };
            Liberar();
        }

        static void Por(Control pai, Control c, int x, int y, int w, int h) { c.SetBounds(x, y, w, h); pai.Controls.Add(c); }
        static void Rotulo(Control pai, string t, int x, int y, int w, int h, Font f, Color c) => Rotulo(pai, new Label(), t, x, y, w, h, f, c);
        static void Rotulo(Control pai, Label l, string t, int x, int y, int w, int h, Font f, Color c)
        { l.Text = t; l.Font = f; l.ForeColor = c; l.UseMnemonic = false; Por(pai, l, x, y, w, h); }

        Cartao Escolhido => cartoes.FirstOrDefault(c => c.Checked) ?? cartoes[1];
        string Opcao() => new[] { "", "/bom", "/medio", "/fraco" }[Escolhido.Nivel];
        string Marcados() => string.Join(",", Ids.Where((id, i) => progs[i].Checked));
        void Liberar()
        {
            foreach (var b in new Control[] { otimizar, simular, diagnostico, desfazer }) b.Enabled = pronto;
            instalar.Enabled = pronto && Marcados() != "";
        }
        // as linhas chegam de outra thread; se a janela já fechou, ignora
        void NaTela(Action a) { try { if (!IsDisposed) BeginInvoke(a); } catch (InvalidOperationException) { } }

        double Num(string k) => info.TryGetValue(k, out var v) && double.TryParse(v.Replace(',', '.'), NumberStyles.Any, CultureInfo.InvariantCulture, out var n) ? n : 0;
        string Txt(string k) => info.TryGetValue(k, out var v) ? v : "?";

        void Analisar()
        {
            pronto = false; Liberar(); info.Clear(); estado.Text = "Analisando o PC..."; estado.ForeColor = Tema.Fraco;
            var tem = new Dictionary<string, bool>(); string falou = "";
            Motor.Rodar("/pc", null, l => NaTela(() =>
            {
                if (l[0] == "I" && l.Length > 2) info[l[1]] = l[2];
                else if (l[0] == "A" && l.Length > 3) tem[l[1]] = l[3] == "True";
                else if (l[0] == "L" && l.Length > 2 && l[1] == "Red") falou = l[2].Trim();
            }), (cod, erro) => NaTela(() =>
            {
                if (cod != 0 || !info.ContainsKey("Recomendado"))
                {
                    pc.Text = falou != "" ? falou : "Não consegui analisar esse PC.";
                    estado.Text = erro.Split('\n')[0]; estado.ForeColor = Tema.Vermelho; return;
                }
                pc.Text = Txt("Windows") + "\n" + Txt("Cpu") + "  ·  " + (Txt("Notebook") == "True" ? "notebook" : "desktop") + (Txt("Dominio") == "True" ? ", no domínio" : "");
                double r = Num("RamGB") > 0 ? Num("RamUsoMB") / 1024 / Num("RamGB") : 0, d = Num("TotalGB") > 0 ? 1 - Num("LivreGB") / Num("TotalGB") : 0;
                ram.Text = string.Format("Memória: {0:P0} de {1} GB em uso", r, Txt("RamGB"));
                disco.Text = string.Format("Disco C ({0}): {1:P0} de {2} GB em uso", Txt("Disco"), d, Txt("TotalGB"));
                mRam.Definir(r, Cor(r, .7, .85)); mDisco.Definir(d, Cor(d, .8, .9));
                foreach (var c in cartoes) { c.Recomendado = c.Nivel == (int)Num("Recomendado"); if (c.Recomendado) c.Checked = true; }
                for (int i = 0; i < 3; i++)
                {
                    bool ja = tem.TryGetValue(Ids[i], out var t) && t;
                    progs[i].Text = Nomes[i] + (ja ? " (já tem)" : ""); progs[i].Enabled = !ja; progs[i].Checked = !ja;
                }
                estado.Text = "Quer ver antes o que vai ser feito? Clica em Simular, que não muda nada.";
                pronto = true; Liberar(); otimizar.Focus();
            }));
        }
        static Color Cor(double v, double amarelo, double vermelho) => v > vermelho ? Tema.Vermelho : v > amarelo ? Tema.Amarelo : Tema.Verde;

        void Comecar(string nome, string opcoes)
        {
            bool mexe = !opcoes.Contains("/simular") && !opcoes.Contains("/diagnostico");
            rodando = true; mudancas = avisos = "0"; titulo.Text = nome; passo.Text = "Começando..."; log.Clear(); progresso.Definir(0, Tema.Azul);
            voltar.Enabled = false; reiniciar.Visible = false; relatorios.Visible = false; atualizar.Enabled = false;
            inicio.Visible = false; execucao.Visible = true;
            Motor.Rodar(opcoes, Marcados(), l => NaTela(() => Receber(l)), (cod, erro) => NaTela(() =>
            {
                rodando = false; voltar.Enabled = true; atualizar.Enabled = true;
                relatorios.Visible = Directory.Exists(Motor.Pasta);
                if (erro != "") Escrever(erro, Tema.Vermelho);
                bool ok = cod == 0;
                progresso.Definir(1, !ok ? Tema.Vermelho : avisos != "0" ? Tema.Amarelo : Tema.Verde);
                if (!ok) { titulo.Text = "Deu problema"; passo.Text = "Dá uma olhada no texto abaixo pra ver o que houve."; }
                else if (!mexe) { titulo.Text = nome + " - pronto"; passo.Text = opcoes.Contains("/simular") ? mudancas + " ações seriam feitas. Nada foi alterado." : "Nada foi alterado."; }
                else
                {
                    titulo.Text = "Pronto!";
                    bool volta = opcoes.Contains("/desfazer"), nada = volta && mudancas == "0";
                    string n = nada ? "Nada foi restaurado" : mudancas + (volta ? " configurações restauradas" : " ações feitas");
                    passo.Text = n + ", " + avisos + " avisos." + (opcoes == "/instalar" || nada ? "" : " Reinicia o PC pra valer tudo.");
                    reiniciar.Visible = opcoes != "/instalar" && !nada;
                }
                voltar.Focus();
            }));
        }

        void Receber(string[] l)
        {
            if (l[0] == "P" && l.Length > 3 && int.TryParse(l[1], out var n) && int.TryParse(l[2], out var t) && t > 0)
            { passo.Text = "Passo " + n + " de " + t + ": " + l[3]; progresso.Definir((n - 1) / (double)t, Tema.Azul); }
            else if (l[0] == "R" && l.Length > 2) { mudancas = l[1]; avisos = l[2]; }
            else if (l[0] == "L" && l.Length > 2) Escrever(l[2], CorDe(l[1]));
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
        void Escrever(string t, Color c)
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
                if (a != null) NaTela(() => { nova = a; atualizar.Text = "Atualizar pra versão " + a.Versao; atualizar.Visible = true; });
            });
        }
        void Atualizar()
        {
            if (rodando || nova == null) return;
            if (MessageBox.Show(this, "Tem versão nova: " + nova.Versao + "\n\n" + nova.Novidades + "\n\nAtualizar agora?", "Atualização", MessageBoxButtons.YesNo, MessageBoxIcon.Information) != DialogResult.Yes) return;
            rodando = true; Enabled = false; atualizar.Text = "Baixando...";
            string eu = Application.ExecutablePath;
            ThreadPool.QueueUserWorkItem(_ =>
            {
                string novo = null, erro = null;
                try { novo = nova.Aplicar(eu); } catch (Exception ex) { erro = ex.Message; }
                NaTela(() =>
                {
                    rodando = false; Enabled = true; atualizar.Text = "Atualizar pra versão " + nova.Versao;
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
