# OtimizaPC

**Exclusivo Prefeitura de Laguna - Setor de TI**

Otimizador de Windows 10 e 11, que também instala os programas do dia a dia.

- **`OtimizaPC.exe`**: com janela, pro uso normal. Dois cliques e aceita o aviso de administrador.
- **`OtimizaPC.bat`**: a mesma coisa no console, bom pra rodar em vários PCs sem perguntas.

![Tela do OtimizaPC](tela.png)

## Perfis

| | Bom | Médio | Fraco |
|---|:-:|:-:|:-:|
| Ponto de restauração e limpeza de temporários | ✅ | ✅ | ✅ |
| Sem telemetria, propaganda e navegador rodando escondido | ✅ | ✅ | ✅ |
| Limpeza automática todo mês (sem tocar em Downloads nem na Lixeira) | ✅ | ✅ | ✅ |
| Limpa cache do Chrome, do Edge e das miniaturas, com teto de 320 MB por navegador | | ✅ | ✅ |
| Memória virtual no automático, se alguém tirou do padrão | | ✅ | ✅ |
| Remove apps inúteis e widgets, enxuga a inicialização | | ✅ | ✅ |
| Desliga transparência e animações | | ✅ | ✅ |
| Remove o OneDrive (se ninguém usar) e desliga notificações | | | ✅ |
| Desliga a indexação (se não tiver Outlook) | | | ✅ |
| Chrome e Edge soltam memória mais cedo | | | ✅ |
| Alto desempenho (só desktop) | | | ✅ |

Otimizar leva até uns 2 minutos: o que é demorado tem limite de tempo e, se não der, fica pra próxima vez (muda em `$TempoMax`). A **limpeza profunda** leva de 5 a 30 min, por isso é uma opção separada. Instalar programas depende da internet.

Não mexe em Windows Update, antivírus, UAC, firewall, impressão nem rede.

**Desfazer** (opção 6) volta as configurações. Apps removidos e arquivos apagados não voltam.

## Instalar programas

Google Chrome, LibreOffice e 7-Zip, sempre na versão atual, pelo winget (o instalador da Microsoft). O que já estiver instalado é pulado. Pra mudar a lista ou travar uma versão, mexe em `$Programas` no `.bat`.

## Sem perguntas (vários PCs)

```
OtimizaPC.bat /auto
```

| Opção | O que faz |
|---|---|
| `/auto` | aplica o perfil recomendado |
| `/fraco` `/medio` `/bom` | aplica um perfil específico |
| `/instalar` | instala os programas (combina com os de cima) |
| `/desfazer` | volta as configurações |
| `/limpeza` | limpeza profunda, de 5 a 30 min |
| `/diagnostico` | só mostra a situação do PC |
| `/simular` | mostra o que faria, sem alterar nada |
| `/atualizar` | baixa a versão nova sem perguntar |
| `/reiniciar` | reinicia no fim |

## Publicar uma versão nova

1. Mexe no `OtimizaPC.bat`.
2. Aumenta o número em `$Versao` e escreve o que mudou em `$Novidades`, no começo da parte em PowerShell.
3. Roda `./publicar.sh` (precisa do .NET SDK 8). Ele gera o `OtimizaPC.exe` e o `versao.txt`.
4. Manda tudo pra branch `main`.

As cópias antigas avisam na próxima vez que forem abertas. Sem aumentar o número, elas não percebem. O repositório precisa ser **público** pra isso funcionar.
