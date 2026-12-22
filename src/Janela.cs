using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace OtimizaPC
{
    class Janela : Form
    {
        const int Larg = 1000, Alt = 660, Lado = 360;
        readonly Panel lado = new Panel { BackColor = Tema.Escuro }, inicio = new Panel(), andamento = new Panel(), acoes = new Vidraca(), execucao = new Vidraca(), detalhe = new Panel { BackColor = Tema.Escuro };
        readonly Palco palco = new Palco(); readonly PainelPecas pecas = new PainelPecas(); readonly Saude saude = new Saude();
        readonly Button pecasTexto = new Botao("Ver texto"), pecasCopiar = new Botao("Copiar"), pecasFechar = new Botao("Fechar", true);
        readonly Texto fazTitulo = new Texto("Analisando o PC...", Tema.Forte(14), Color.White), perfil = new Texto("", Tema.Forte(30), Color.White), descricao = new Texto("", Tema.F(14), Tema.AzulTexto) { Quebra = true },
            tempoTotal = new Texto("até uns 2 min", Tema.Forte(14), Color.White), programas = new Texto("", Tema.Forte(14), Color.White),
            titulo = new Texto("", Tema.Forte(30), Color.White), passo = new Texto("", Tema.F(14), Tema.AzulTexto) { Quebra = true }, tempo = new Texto("0:00", Tema.Fina(54), Color.White),
            situacao = new Texto("", Tema.Forte(13), Tema.Apagado), detalheTitulo = new Texto("", Tema.Forte(18), Color.White);
        readonly Itens faz = new Itens(); readonly ListaPassos lista = new ListaPassos(); readonly Barra progresso = new Barra();
        readonly Aba[] abas; readonly Interruptor[] progs = new Interruptor[3];
        readonly RichTextBox log = new RichTextBox();
        readonly Button otimizar = new Botao("Otimizar agora", true), reiniciar = new Botao("Reiniciar agora", true), detalhes = new Botao("Ver detalhes"), voltar = new Botao("Voltar"), fechar = new BotaoEscuro("Fechar"),
            simular = new Azulejo("olho", "Simular", "Mostra sem mudar nada"), instalar = new Azulejo("baixar", "Só instalar", "Programas, sem otimizar"),
            limpeza = new Azulejo("camadas", "Limpeza profunda", "Demora de 5 a 30 min"), diagnostico = new Azulejo("pulso", "Diagnóstico", "Peças, nota e o que melhorar"),
            desfazer = new Azulejo("volta", "Desfazer", "Volta os ajustes ao que eram"), relatorios = new Azulejo("folha", "Relatórios", "Abre a pasta com o que foi feito");
        readonly LinkLabel atualizar = new LinkLabel { AutoSize = true, BackColor = Tema.Escuro, LinkBehavior = LinkBehavior.HoverUnderline, LinkColor = Tema.Verde, ActiveLinkColor = Color.White, ForeColor = Tema.Apagado };
        readonly System.Windows.Forms.Timer relogio = new System.Windows.Forms.Timer { Interval = 500 };
        DateTime comeco;
        readonly Dictionary<string, string> info = new Dictionary<string, string>();
        readonly Dictionary<int, List<string>> resumos = new Dictionary<int, List<string>>();
        readonly List<KeyValuePair<string, Color>> linhas = new List<KeyValuePair<string, Color>>();
        readonly Dica dica = new Dica();
        Atualizacao nova; bool avisou, rodando, pronto, soTexto; string mudancas = "0", avisos = "0";
        static readonly string[] Ids = { "Google.Chrome", "TheDocumentFoundation.LibreOffice", "7zip.7zip" };
        static readonly string[] Nomes = { "Google Chrome", "LibreOffice", "7-Zip" };

        [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int t);
        [DllImport("uxtheme.dll", CharSet = CharSet.Unicode)] static extern int SetWindowTheme(IntPtr h, string a, string b);

        public Janela()
        {
            SuspendLayout();
            // a escala é por conta de Tema.K: assim cabe até em tela pequena com zoom
            AutoScaleMode = AutoScaleMode.None;
            ClientSize = new Size(Tema.E(Larg), Tema.E(Alt)); FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen; BackColor = Tema.Escuro; ForeColor = Color.White;
            Text = "OtimizaPC";
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }
            Controls.Add(dica);
            Por(this, lado, 0, 0, Lado, Alt); Por(this, palco, Lado, 0, Larg - Lado, Alt);

            // ---- lado escuro
            Por(lado, new Filete(), 0, 0, 3, Alt);
            Por(lado, new Marca(), 24, 18, 300, 34);
            Por(lado, new Texto("Exclusivo Prefeitura de Laguna - Setor de TI", Tema.F(13), Tema.Apagado), 24, 59, 330, 20);
            Por(lado, inicio, 0, 90, Lado, 526); Por(lado, andamento, 0, 90, Lado, 526); andamento.Visible = false;
            Por(lado, new Risco { ForeColor = Tema.Linha }, 3, 617, Lado - 3, 1);
            Por(lado, situacao, 24, 631, 180, 20);
            atualizar.Font = Tema.Forte(13); atualizar.Top = Tema.E(630); lado.Controls.Add(atualizar);
            TextoVersao("Versão " + Atualizacao.Atual);

            var calha = new Calha(); Por(inicio, calha, 24, 0, 312, 46);
            abas = new[] {
                new Aba { Nivel = 3, Titulo = "Fraco", Text = "PC fraco", Descricao = "Brutal: corta tudo que não faz falta pra máquina velha respirar." },
                new Aba { Nivel = 2, Titulo = "Médio", Text = "PC médio", Descricao = "Razoável: tira o excesso e deixa o Windows com cara de normal." },
                new Aba { Nivel = 1, Titulo = "Bom", Text = "PC bom", Descricao = "Só o básico: limpa os temporários e tira telemetria e propaganda." } };
            for (int i = 0; i < 3; i++) { Por(calha, abas[i], 4 + i * 102, 4, 100, 38); abas[i].CheckedChanged += (s, e) => { if (((Aba)s).Checked) MostrarPerfil(); }; }
            Por(inicio, fazTitulo, 24, 60, 312, 22); Por(inicio, faz, 24, 87, 318, 290);
            Por(inicio, new Risco { ForeColor = Tema.Linha }, 24, 386, 312, 1);
            Por(inicio, new Texto("Instalar junto", Tema.Forte(14), Color.White), 24, 397, 120, 22);
            Por(inicio, new Texto("o download soma uns minutos", Tema.F(13), Tema.Apagado) { Direita = true }, 140, 398, 196, 20);
            for (int i = 0; i < 3; i++) { progs[i] = new Interruptor { Text = Nomes[i], Enabled = false }; Por(inicio, progs[i], 24, 424 + i * 31, 312, 30); progs[i].CheckedChanged += (s, e) => Liberar(); }

            Por(andamento, new Texto("Andamento", Tema.Forte(14), Color.White), 24, 2, 200, 22); Por(andamento, lista, 17, 32, 326, 490);

            // ---- palco azul
            Por(palco, acoes, 344, 0, 276, 608); Por(palco, execucao, 344, 0, 276, 608); execucao.Visible = false;
            Por(acoes, perfil, 0, 32, 276, 42); Por(acoes, descricao, 0, 78, 276, 42);
            Por(acoes, new Risco { ForeColor = Color.FromArgb(46, 255, 255, 255) }, 0, 132, 276, 1);
            Por(acoes, new Texto("Tempo", Tema.F(14), Tema.AzulTexto), 0, 142, 90, 20); Por(acoes, tempoTotal, 92, 143, 184, 20);
            Por(acoes, new Texto("Programas", Tema.F(14), Tema.AzulTexto), 0, 167, 90, 20); Por(acoes, programas, 92, 167, 184, 20);
            Por(acoes, new Risco { ForeColor = Color.FromArgb(46, 255, 255, 255) }, 0, 197, 276, 1);
            Por(acoes, otimizar, 0, 214, 276, 54);
            Por(acoes, new Texto("Outras ações", Tema.Forte(14), Tema.AzulTexto), 0, 286, 276, 20);
            var azulejos = new Control[] { simular, diagnostico, instalar, limpeza, desfazer, relatorios };
            for (int i = 0; i < 6; i++) Por(acoes, azulejos[i], i % 2 * 141, 313 + i / 2 * 97, 135, 91);

            Por(execucao, titulo, 0, 116, 276, 42); Por(execucao, passo, 0, 162, 276, 62);
            Por(execucao, tempo, -2, 226, 278, 72); Por(execucao, progresso, 0, 308, 276, 6);
            Por(execucao, reiniciar, 0, 336, 276, 54); Por(execucao, detalhes, 0, 398, 276, 46); Por(execucao, voltar, 0, 452, 276, 46);

            // diagnóstico: peças no palco, nota e gráficos ao vivo do lado
            Por(palco, pecas, 0, 0, Larg - Lado, Alt); pecas.Visible = false; Por(lado, saude, 3, 90, Lado - 3, 526); saude.Visible = false;
            Por(pecas, pecasTexto, 325, 22, 97, 38); Por(pecas, pecasCopiar, 430, 22, 87, 38); Por(pecas, pecasFechar, 525, 22, 95, 38);
            pecasTexto.Click += (s, e) => Detalhar(true);
            pecasCopiar.Click += (s, e) => { try { Clipboard.SetText(string.Join(Environment.NewLine, linhas.Select(l => l.Key))); Situar("Copiado, é só colar", Tema.Verde); } catch (ExternalException) { Situar("Não deu pra copiar", Tema.Vermelho); } };
            pecasFechar.Click += (s, e) => Voltar();

            Por(palco, detalhe, 20, 20, 600, 620); detalhe.Visible = false; detalhe.BringToFront();
            Por(detalhe, detalheTitulo, 20, 20, 440, 28); Por(detalhe, fechar, 484, 14, 100, 36);
            log.ReadOnly = true; log.BorderStyle = BorderStyle.None; log.BackColor = Tema.Escuro; log.ForeColor = Tema.Claro;
            log.Font = Tema.Codigo(13); log.DetectUrls = false; log.HideSelection = false; log.TabStop = false;
            Por(detalhe, log, 20, 62, 572, 546);
            // barra de título e rolagem escuras; em Windows antigo só não muda
            HandleCreated += (s, e) => { try { int sim = 1; DwmSetWindowAttribute(Handle, 20, ref sim, 4); } catch { } };
            log.HandleCreated += (s, e) => { try { SetWindowTheme(log.Handle, "DarkMode_Explorer", null); } catch { } };

            otimizar.Click += (s, e) => Comecar("Otimizando", Opcao() + (Marcados() != "" ? " /instalar" : ""));
            simular.Click += (s, e) => Comecar("Simulação", Opcao() + (Marcados() != "" ? " /instalar" : "") + " /simular");
            instalar.Click += (s, e) => Comecar("Instalando", "/instalar");
            limpeza.Click += (s, e) =>
            {
                if (MessageBox.Show(this, "Apaga sobras de atualizações antigas do Windows. Leva de 5 a 30 minutos, então é bom pra quando o PC estiver parado.\n\nComeçar agora?", "Limpeza profunda", MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes)
                    Comecar("Limpando", "/limpeza");
            };
            diagnostico.Click += (s, e) => Diagnosticar();
            desfazer.Click += (s, e) =>
            {
                if (MessageBox.Show(this, "Voltar as configurações ao que eram antes do OtimizaPC?\n\nApps removidos e arquivos apagados não voltam.", "Desfazer", MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes)
                    Comecar("Desfazendo", "/desfazer");
            };
            relatorios.Click += (s, e) => Process.Start(Motor.Pasta);
            atualizar.LinkClicked += (s, e) => Atualizar();
            detalhes.Click += (s, e) => Detalhar(true);
            fechar.Click += (s, e) => { if (soTexto && !rodando) Voltar(); else Detalhar(false); };
            voltar.Click += (s, e) => Voltar();
            relogio.Tick += (s, e) => MostrarTempo();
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
            dica.Definir(simular, "Simular", new[] { "Mostra tudo que o perfil faria, sem mudar nada" });
            dica.Definir(instalar, "Só instalar", new[] { "Instala os programas ligados, sem otimizar" });
            dica.Definir(limpeza, "Limpeza profunda", new[] { "Apaga sobras de atualizações antigas do Windows", "Leva de 5 a 30 minutos, por isso fica separada" });
            dica.Definir(diagnostico, "Diagnóstico", new[] { "Mostra processador, vídeo, memória, placa-mãe, disco e rede", "Dá uma nota pro PC e diz o que fazer pra melhorar", "Não muda nada" });
            dica.Definir(desfazer, "Desfazer", new[] { "Volta as configurações ao que eram", "Apps removidos e arquivos apagados não voltam" });
            dica.Definir(relatorios, "Relatórios", new[] { "Abre a pasta com o registro de tudo que o OtimizaPC fez nesse PC" });
            Shown += (s, e) => { palco.Ondular(); Analisar(); ProcurarAtualizacao(); };
            Liberar();
        }

        static void Por(Control pai, Control c, int x, int y, int w, int h)
        { int l = Tema.E(x), t = Tema.E(y); c.SetBounds(l, t, Tema.E(x + w) - l, Math.Max(1, Tema.E(y + h) - t)); pai.Controls.Add(c); }
        // encosta na direita, qualquer que seja o tamanho do texto
        void TextoVersao(string t, bool clica = false) { atualizar.Text = t; atualizar.LinkArea = new LinkArea(0, clica ? t.Length : 0); atualizar.TabStop = clica; atualizar.Left = Tema.E(Lado - 22) - atualizar.PreferredSize.Width; }
        void Situar(string t, Color c) { situacao.Text = t; situacao.ForeColor = c; }
        void MostrarPerfil()
        {
            var a = Escolhido; perfil.Text = a.Text; descricao.Text = a.Descricao;
            if (resumos.TryGetValue(a.Nivel, out var l)) { fazTitulo.Text = "O que o " + a.Text + " faz"; faz.Definir(l); }
        }
        void Voltar() { Detalhar(false); saude.Parar(); execucao.Visible = andamento.Visible = pecas.Visible = saude.Visible = false; acoes.Visible = inicio.Visible = true; palco.MostrarPC(); Analisar(); Avisar(); }
        void Detalhar(bool sim)
        {
            detalhe.Visible = sim; if (!sim) return;
            // escondida, a caixa de texto perde as cores; por isso escreve tudo de novo ao abrir
            detalhe.BringToFront(); log.Clear(); foreach (var l in linhas) Pintar(l.Key, l.Value);
        }

        Aba Escolhido => abas.FirstOrDefault(c => c.Checked) ?? abas[1];
        string Opcao() => new[] { "", "/bom", "/medio", "/fraco" }[Escolhido.Nivel];
        string Marcados() => string.Join(",", Ids.Where((id, i) => progs[i].Checked));
        void Liberar()
        {
            foreach (var b in new Control[] { otimizar, simular, limpeza, diagnostico, desfazer }) b.Enabled = pronto;
            int n = progs.Count(p => p.Checked);
            instalar.Enabled = pronto && n > 0; relatorios.Enabled = pronto && Directory.Exists(Motor.Pasta);
            programas.Text = n == 0 ? "nenhum" : n == 1 ? "1 pra instalar" : n + " pra instalar"; tempoTotal.Text = "até uns 2 min" + (n > 0 ? " + downloads" : "");
        }
        // as linhas chegam de outra thread; se a janela já fechou, ignora
        void NaTela(Action a) { try { if (!IsDisposed) BeginInvoke(a); } catch (InvalidOperationException) { } }

        double Num(string k) => info.TryGetValue(k, out var v) && double.TryParse(v.Replace(',', '.'), NumberStyles.Any, CultureInfo.InvariantCulture, out var n) ? n : 0;
        string Txt(string k) => info.TryGetValue(k, out var v) ? v : "?";

        void Analisar()
        {
            pronto = false; Liberar(); info.Clear(); Situar("Analisando o PC...", Tema.Apagado);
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
                    palco.Sistema = "Não deu"; palco.Situacao = "PC não analisado"; palco.CorSituacao = Tema.BarraVermelha; palco.MostrarPC();
                    perfil.Text = "Não deu"; descricao.Text = ""; fazTitulo.Text = "Não consegui analisar esse PC";
                    this.faz.Definir(new List<string> { falou != "" ? falou : erro.Split('\n')[0] }); Situar("Deu problema", Tema.Vermelho); return;
                }
                int corte = Txt("Windows").IndexOf(" (", StringComparison.Ordinal), rec = (int)Num("Recomendado");
                double r = Num("RamGB") > 0 ? Num("RamUsoMB") / 1024 / Num("RamGB") : 0, d = Num("TotalGB") > 0 ? 1 - Num("LivreGB") / Num("TotalGB") : 0;
                palco.Sistema = corte > 0 ? Txt("Windows").Substring(0, corte) : Txt("Windows");
                palco.Detalhe = Txt("Cpu") + "  ·  " + (Txt("Notebook") == "True" ? "notebook" : "desktop") + (Txt("Dominio") == "True" ? ", no domínio" : "");
                palco.TxtRam = string.Format("{0:0}% de {1} GB", r * 100, Txt("RamGB")); palco.Ram = r; palco.CorRam = Cor(r, .7, .85);
                palco.RotuloDisco = "Disco (" + Txt("Disco") + ")"; palco.TxtDisco = string.Format("{0:0}% de {1} GB", d * 100, Txt("TotalGB")); palco.Disco = d; palco.CorDisco = Cor(d, .8, .9);
                resumos.Clear(); foreach (var f in faz) resumos[f.Key] = f.Value;
                foreach (var c in abas)
                {
                    if (faz.TryGetValue(c.Nivel, out var itens)) dica.Definir(c, "O que o " + c.Text + " faz", itens);
                    c.Recomendado = c.Nivel == rec; if (!c.Recomendado) continue;
                    c.Checked = true; palco.Situacao = "Esse é um " + c.Text; palco.CorSituacao = Tema.BarraVerde;
                }
                MostrarPerfil(); palco.MostrarPC();
                for (int i = 0; i < 3; i++)
                {
                    bool ja = tem.TryGetValue(Ids[i], out var t) && t;
                    progs[i].Nota = ja ? "Já tem" : ""; progs[i].Enabled = !ja; progs[i].Checked = !ja; progs[i].Invalidate();
                }
                int h = DateTime.Now.Hour; Situar((h < 5 || h > 17 ? "Boa noite" : h < 12 ? "Bom dia" : "Boa tarde") + "! PC analisado", Tema.Verde); pronto = true; Liberar(); if (OwnedForms.Length == 0) otimizar.Focus();
            }));
        }
        static Color Cor(double v, double amarelo, double vermelho) => v > vermelho ? Tema.BarraVermelha : v > amarelo ? Tema.BarraAmarela : Tema.BarraVerde;

        void MostrarTempo() { var t = DateTime.Now - comeco; tempo.Text = string.Format("{0}:{1:00}", (int)t.TotalMinutes, t.Seconds); }
        void Diagnosticar()
        {
            rodando = true; soTexto = false; linhas.Clear(); log.Clear(); detalheTitulo.Text = "Diagnóstico"; Situar("Olhando o PC...", Tema.Amarelo);
            acoes.Visible = inicio.Visible = false; pecas.Comecar(); saude.Comecar(); saude.Visible = pecas.Visible = true; pecas.BringToFront();
            pecasTexto.Enabled = pecasCopiar.Enabled = pecasFechar.Enabled = false; int nota = 0;
            Motor.Rodar("/diagnostico", null, l => NaTela(() =>
            {
                if (l[0] == "H" && l.Length > 6) pecas.Chegou(l[1], l[3], l[4], double.TryParse(l[5], NumberStyles.Any, CultureInfo.InvariantCulture, out var uso) ? uso : -1, l[6]);
                else if (l[0] == "T" && l.Length > 1) pecas.Dica(l[1]);
                else if (l[0] == "I" && l.Length > 2 && l[1] == "Nota") int.TryParse(l[2], out nota);
                else if (l[0] == "L" && l.Length > 2) Escrever(l[2], CorDe(l[1]));
            }), (cod, erro) => NaTela(() =>
            {
                rodando = false; pecasTexto.Enabled = pecasCopiar.Enabled = pecasFechar.Enabled = true; if (erro != "") Escrever(erro, Tema.Vermelho);
                bool ok = cod == 0 && nota > 0; pecas.Subtitulo = ok ? "Só olhei, não mudei nada" : "Não consegui terminar"; pecas.Terminar();
                if (ok) saude.Terminar(nota); else { saude.Falhar(); Detalhar(true); }
                Situar(ok ? "Diagnóstico pronto" : "Deu problema", ok ? Tema.Verde : Tema.Vermelho); (detalhe.Visible ? fechar : pecasFechar).Focus();
            }));
        }
        void Comecar(string nome, string opcoes)
        {
            bool mexe = !opcoes.Contains("/simular");
            rodando = true; mudancas = avisos = "0"; titulo.Text = nome; passo.Text = "Começando..."; linhas.Clear(); log.Clear(); lista.Limpar(); progresso.Definir(0, Color.White);
            comeco = DateTime.Now; MostrarTempo(); relogio.Start();
            soTexto = !mexe; voltar.Enabled = reiniciar.Visible = false; detalheTitulo.Text = nome; palco.MostrarAndamento(0, "Começando...");
            acoes.Visible = inicio.Visible = false; execucao.Visible = andamento.Visible = true; Detalhar(!mexe); Situar("Trabalhando...", Tema.Amarelo);
            Motor.Rodar(opcoes, Marcados(), l => NaTela(() => Receber(l)), (cod, erro) => NaTela(() =>
            {
                rodando = false; voltar.Enabled = true; relogio.Stop(); MostrarTempo(); lista.Fechar();
                if (erro != "") Escrever(erro, Tema.Vermelho);
                bool ok = cod == 0;
                progresso.Definir(1, !ok ? Tema.Vermelho : avisos != "0" ? Tema.Amarelo : Tema.Verde);
                Situar(!ok ? "Deu problema" : "Terminou", !ok ? Tema.Vermelho : Tema.Verde);
                palco.MostrarFim(!ok ? "Deu problema" : opcoes.Contains("/simular") ? "Simulado, nada mudou" : avisos != "0" ? "Pronto, com avisos" : "Tudo pronto!", !ok ? Tema.Vermelho : avisos != "0" ? Tema.Amarelo : Tema.Verde);
                if (!ok || erro != "") Detalhar(true);
                if (detalhe.Visible) detalheTitulo.Text = !ok ? "Deu problema" : opcoes.Contains("/simular") ? "Simulação: " + mudancas + " ações, nada foi alterado" : nome;
                if (!ok) { titulo.Text = "Deu problema"; passo.Text = "Dá uma olhada nos detalhes pra ver o que houve."; }
                else if (!mexe) { titulo.Text = nome; passo.Text = opcoes.Contains("/simular") ? mudancas + " ações seriam feitas. Nada foi alterado." : "Nada foi alterado."; }
                else
                {
                    titulo.Text = "Pronto!";
                    bool volta = opcoes.Contains("/desfazer"), nada = volta && mudancas == "0";
                    string n = nada ? "Nada foi restaurado" : mudancas + (volta ? " configurações restauradas" : mudancas == "1" ? " ação feita" : " ações feitas");
                    passo.Text = n + (avisos == "0" ? "." : ", " + avisos + (avisos == "1" ? " aviso." : " avisos.")) + (avisos != "0" ? " Vê os avisos nos detalhes." : "") + (opcoes == "/instalar" || opcoes == "/limpeza" || nada ? "" : " Reinicia o PC pra valer tudo.");
                    reiniciar.Visible = opcoes != "/instalar" && opcoes != "/limpeza" && !nada;
                }
                if (detalhe.Visible) fechar.Focus(); else if (reiniciar.Visible) reiniciar.Focus(); else voltar.Focus();
            }));
        }

        void Receber(string[] l)
        {
            if (l[0] == "P" && l.Length > 3 && int.TryParse(l[1], out var n) && int.TryParse(l[2], out var t) && t > 0)
            { lista.Comecar(l[3]); passo.Text = l[3] + "  ·  " + n + " de " + t; progresso.Definir((n - 1) / (double)t, Color.White); palco.MostrarAndamento((n - 1) / (double)t, l[3]); }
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
                case "Cyan": case "DarkCyan": return Tema.Ciano;
                case "DarkGray": return Tema.Apagado;
                default: return Tema.Claro;
            }
        }
        void Escrever(string t, Color c) { linhas.Add(new KeyValuePair<string, Color>(t, c)); if (detalhe.Visible) Pintar(t, c); }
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
                if (a != null) NaTela(() => { nova = a; TextoVersao("Atualizar pra " + a.Versao, true); Avisar(); });
            });
        }
        // avisa uma vez só; se estiver no meio de um serviço, espera voltar pro começo
        void Avisar() { if (nova != null && !avisou && !rodando) Atualizar(); }
        void Atualizar()
        {
            if (rodando || nova == null) return;
            avisou = true;
            using (var a = new Aviso(nova)) if (a.ShowDialog(this) != DialogResult.Yes) return;
            rodando = true; Enabled = false; TextoVersao("Baixando...");
            string eu = Application.ExecutablePath;
            ThreadPool.QueueUserWorkItem(_ =>
            {
                string novo = null, erro = null;
                try { novo = nova.Aplicar(eu); } catch (Exception ex) { erro = ex.Message; }
                NaTela(() =>
                {
                    rodando = false; Enabled = true; TextoVersao("Atualizar pra " + nova.Versao, true);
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
            Tema.Escalar(1000, 660);
            Application.Run(new Janela());
        }
    }
}
