# OtimizaPC

**Exclusivo Prefeitura de Laguna - Setor de TI**

Otimizador de Windows 10 e 11 num arquivo só. Dois cliques, aceita o aviso de administrador e aperta ENTER.

![Tela do OtimizaPC](tela.png)

## Perfis

| | Bom | Médio | Fraco |
|---|:-:|:-:|:-:|
| Ponto de restauração e limpeza de temporários | ✅ | ✅ | ✅ |
| Sem telemetria, propaganda e navegador rodando escondido | ✅ | ✅ | ✅ |
| Limpa cache do Chrome, do Edge e das miniaturas | | ✅ | ✅ |
| Remove apps inúteis e widgets, enxuga a inicialização | | ✅ | ✅ |
| Desliga transparência e animações | | ✅ | ✅ |
| Remove o OneDrive (se ninguém usar) e desliga notificações | | | ✅ |
| Desliga a indexação (se não tiver Outlook) | | | ✅ |
| Alto desempenho (só desktop) e limpeza profunda | | | ✅ |

Não mexe em Windows Update, antivírus, UAC, firewall, impressão nem rede.

**Desfazer** (opção 6) volta as configurações. Apps removidos e arquivos apagados não voltam.

## Sem perguntas (vários PCs)

```
OtimizaPC.bat /auto
```

| Opção | O que faz |
|---|---|
| `/auto` | aplica o perfil recomendado |
| `/fraco` `/medio` `/bom` | aplica um perfil específico |
| `/desfazer` | volta as configurações |
| `/diagnostico` | só mostra a situação do PC |
| `/simular` | mostra o que faria, sem alterar nada |
| `/atualizar` | baixa a versão nova sem perguntar |
| `/reiniciar` | reinicia no fim |

## Publicar uma versão nova

1. Mexe no `OtimizaPC.bat`.
2. Aumenta o número em `$Versao` e escreve o que mudou em `$Novidades`, no começo da parte em PowerShell.
3. Manda pra branch `main`.

As cópias antigas avisam na próxima vez que forem abertas. Sem aumentar o número, elas não percebem. O repositório precisa ser **público** pra isso funcionar.
