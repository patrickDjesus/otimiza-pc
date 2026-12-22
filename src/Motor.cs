using System;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Threading;

namespace OtimizaPC
{
    /// <summary>Roda o OtimizaPC.bat que vai embutido no .exe e devolve cada linha que ele emite.</summary>
    static class Motor
    {
        public static string Pasta =>
#if TESTE
            Environment.GetEnvironmentVariable("ProgramFiles") + "/OtimizaPC";
#else
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "OtimizaPC");
#endif

        const string Comando = "$t=[IO.File]::ReadAllText($env:OTM_SELF,[Text.Encoding]::UTF8); . ([ScriptBlock]::Create($t.Substring($t.LastIndexOf('#==POWERSHELL==#'))))";

        // linha: chamada pra cada linha marcada; fim: código de saída + texto de erro
        public static void Rodar(string opcoes, string programas, Action<string[]> linha, Action<int, string> fim)
        {
#if TESTE
            // demonstração: repete linhas gravadas em vez de chamar o PowerShell
            string demo = Environment.GetEnvironmentVariable("OTM_DEMO");
            if (!string.IsNullOrEmpty(demo))
            {
                new Thread(() =>
                {
                    foreach (var l in File.ReadAllLines(Path.Combine(demo, opcoes.Replace("/", "").Replace(" ", "_") + ".txt"))) { if (l.StartsWith("H\t") || l.StartsWith("P\t")) Thread.Sleep(350); linha(l.Split('\t')); }
                    fim(0, "");
                }) { IsBackground = true }.Start();
                return;
            }
#endif
            new Thread(() =>
            {
                var erros = new StringBuilder();
                int codigo = -1;
                try
                {
                    // Arquivos de Programas: só administrador escreve, ninguém troca o script no meio
                    Directory.CreateDirectory(Pasta);
                    string bat = Path.Combine(Pasta, "motor.bat");
                    string ps = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
#if TESTE
                    bat = Environment.GetEnvironmentVariable("OTM_TESTE_BAT");
                    ps = Environment.GetEnvironmentVariable("OTM_TESTE_PS");
#else
                    using (var de = Assembly.GetExecutingAssembly().GetManifestResourceStream("motor"))
                    using (var para = File.Create(bat)) de.CopyTo(para);
#endif
                    var i = new ProcessStartInfo(ps, "-NoProfile -ExecutionPolicy Bypass -Command \"" + Comando + "\"")
                    {
                        UseShellExecute = false,
                        CreateNoWindow = true,
                        RedirectStandardOutput = true,
                        RedirectStandardError = true,
                        StandardOutputEncoding = new UTF8Encoding(false)
                    };
                    i.EnvironmentVariables["OTM_SELF"] = bat;
                    i.EnvironmentVariables["OTM_ARGS"] = opcoes;
                    i.EnvironmentVariables["OTM_GUI"] = "1";
                    i.EnvironmentVariables["OTM_ATUALIZOU"] = "1";   // quem cuida disso é a janela
                    i.EnvironmentVariables["OTM_PROGRAMAS"] = programas ?? "";
                    using (var p = new Process { StartInfo = i })
                    {
                        p.OutputDataReceived += (s, e) => { if (e.Data != null) linha(e.Data.Split('\t')); };
                        p.ErrorDataReceived += (s, e) => { if (!string.IsNullOrWhiteSpace(e.Data)) lock (erros) erros.AppendLine(e.Data); };
                        p.Start();
                        p.BeginOutputReadLine();
                        p.BeginErrorReadLine();
                        p.WaitForExit();
                        codigo = p.ExitCode;
                    }
                }
                catch (Exception ex) { lock (erros) erros.AppendLine(ex.Message); }
                fim(codigo, erros.ToString().Trim());
            }) { IsBackground = true }.Start();
        }
    }

    /// <summary>Atualização pelo GitHub: versao.txt tem versão, SHA-256 do .exe e novidades, uma por linha.</summary>
    class Atualizacao
    {
#if TESTE
        const string Base = "http://127.0.0.1:8123/patrickDjesus/otimiza-pc/";
#else
        const string Base = "https://raw.githubusercontent.com/patrickDjesus/otimiza-pc/main/";
#endif
        public Version Versao;
        public string Hash, Novidades;

        public static Version Atual
        {
            get { var v = Assembly.GetExecutingAssembly().GetName().Version; return new Version(v.Major, v.Minor); }
        }

        static byte[] Baixar(string nome, int espera)
        {
            ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
            var q = (HttpWebRequest)WebRequest.Create(Base + nome);
            q.Timeout = espera; q.ReadWriteTimeout = espera; q.UserAgent = "OtimizaPC";
            if (q.Proxy != null) q.Proxy.Credentials = CredentialCache.DefaultCredentials;
            using (var r = q.GetResponse())
            using (var s = r.GetResponseStream())
            using (var m = new MemoryStream()) { s.CopyTo(m); return m.ToArray(); }
        }

        /// <summary>Devolve null se não tem versão nova ou se está sem internet.</summary>
        public static Atualizacao Procurar()
        {
            try
            {
                var l = Encoding.UTF8.GetString(Baixar("versao.txt", 8000)).Replace("\r", "").Split('\n');
                var v = new Version(l[0].Trim());
                if (v <= Atual || l[1].Trim().Length != 64) return null;
                return new Atualizacao { Versao = v, Hash = l[1].Trim(), Novidades = l.Length > 2 ? l[2].Trim() : "" };
            }
            catch { return null; }
        }

        /// <summary>Baixa, confere o código de verificação e troca o .exe. Devolve o caminho do novo.</summary>
        public string Aplicar(string eu)
        {
            var dados = Baixar("OtimizaPC.exe", 60000);
            string h;
            using (var sha = SHA256.Create()) h = BitConverter.ToString(sha.ComputeHash(dados)).Replace("-", "");
            if (!h.Equals(Hash, StringComparison.OrdinalIgnoreCase))
                throw new Exception("o arquivo baixado não bateu com o código de verificação. Tenta de novo daqui a uns minutos.");
            try
            {
                // o Windows não deixa apagar um .exe aberto, mas deixa mudar o nome
                string velho = eu + ".antigo";
                File.WriteAllBytes(eu + ".novo", dados);
                if (File.Exists(velho)) File.Delete(velho);
                File.Move(eu, velho);
                try { File.Move(eu + ".novo", eu); } catch { File.Move(velho, eu); throw; }
                return eu;
            }
            catch (Exception)
            {
                // pendrive travado ou pasta só de leitura: guarda no próprio PC
                try { File.Delete(eu + ".novo"); } catch { }
                Directory.CreateDirectory(Motor.Pasta);
                string aqui = Path.Combine(Motor.Pasta, "OtimizaPC.exe");
                if (string.Equals(aqui, eu, StringComparison.OrdinalIgnoreCase)) throw;
                File.WriteAllBytes(aqui, dados);
                return aqui;
            }
        }
    }
}
