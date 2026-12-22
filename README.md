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

## Diagnóstico

Mostra processador, placa de vídeo, memória (tipo, velocidade e encaixe livre), placa-mãe (com número de série e BIOS), disco (saúde, temperatura e horas de uso quando o disco informa), rede, Windows e o que abre sozinho. Só olha, não muda nada. O botão **Copiar** leva tudo em texto, bom pra colar num chamado.

Placa de vídeo **sem driver** também aparece com o nome dela: ele lê o código de fábrica e procura numa lista que vai junto (NVIDIA, AMD e Intel), sem precisar de internet. Se a placa for mais nova que a lista, mostra o fabricante e o código. Pra atualizar a lista, roda `./placas.py` e publica uma versão nova.

![Tela do diagnóstico](tela-diagnostico.png)

A nota começa em 100 e perde pontos por: disco com defeito (50), até 4 GB de memória (20) ou menos de 8 GB (12), Windows em HD (20), processador com 2 threads (20) ou 4 (5), disco cheio (7 a 15), Windows 10 ou sem driver de vídeo (10), muita coisa abrindo sozinha (6 a 12), memória quase toda em uso (8) e mais de 10 dias sem reiniciar (5).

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
| `/diagnostico` | mostra as peças, a nota e o que melhorar, sem mudar nada |
| `/simular` | mostra o que faria, sem alterar nada |
| `/atualizar` | baixa a versão nova sem perguntar |
| `/reiniciar` | reinicia no fim |

## Publicar uma versão nova

1. Mexe no `OtimizaPC.bat`.
2. Aumenta o número em `$Versao` e escreve o que mudou em `$Novidades`, no começo da parte em PowerShell.
3. Roda `./publicar.sh` (precisa do .NET SDK 8). Ele gera o `OtimizaPC.exe` e o `versao.txt`.
4. Manda tudo pra branch `main`.

As cópias antigas avisam na próxima vez que forem abertas. Sem aumentar o número, elas não percebem. O repositório precisa ser **público** pra isso funcionar.
