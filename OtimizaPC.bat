@echo off
rem ============================================================
rem  OtimizaPC - otimizador para Windows 10 e 11
rem  Uso normal: dois cliques e aceitar o aviso de administrador.
rem  Uso sem perguntas (rede / varios PCs):
rem    OtimizaPC.bat /auto        aplica o perfil recomendado
rem    OtimizaPC.bat /fraco       perfil PC fraco
rem    OtimizaPC.bat /medio       perfil PC medio
rem    OtimizaPC.bat /bom         perfil PC bom
rem    OtimizaPC.bat /instalar    instala os programas (combina com os de cima)
rem    OtimizaPC.bat /desfazer    volta as configuracoes
rem    OtimizaPC.bat /limpeza     limpeza profunda (demora de 5 a 30 min)
rem    OtimizaPC.bat /diagnostico so mostra a situacao do PC
rem  Extras: /simular (nao altera nada)  /reiniciar (reinicia no fim)
rem          /atualizar (baixa a versao nova sem perguntar)
rem ============================================================
setlocal DisableDelayedExpansion
title OtimizaPC
set "OTM_SELF=%~f0"
set "OTM_ARGS=%*"

fltmc >nul 2>&1
if not errorlevel 1 goto :admin

echo Pedindo permissao de administrador...
powershell -NoProfile -Command "$q=[char]34; try{Start-Process -FilePath $env:ComSpec -ArgumentList ('/d /c '+$q+$q+$env:OTM_SELF+$q+' '+$env:OTM_ARGS+$q) -Verb RunAs -ErrorAction Stop}catch{exit 1}"
if errorlevel 1 (
  echo.
  echo Sem permissao de administrador nao da para otimizar. Nada foi alterado.
  pause
)
exit /b

:admin
chcp 65001 >nul
rem O exit fica na MESMA linha de proposito: a atualizacao troca este arquivo
rem enquanto ele roda, e o cmd nao pode voltar a ler daqui pra baixo.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:OTM_SELF,[Text.Encoding]::UTF8); . ([ScriptBlock]::Create($t.Substring($t.LastIndexOf('#==POWERSHELL==#'))))" & exit /b

#==POWERSHELL==#
# Daqui pra baixo é PowerShell 5.1 (o que já vem no Windows 10 e 11).

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$Versao    = '1.9'
$Novidades = 'Diagnóstico completo do PC com nota e gráfico ao vivo, letras mais nítidas e visual mais caprichado'
$Repositorio = 'patrickDjesus/otimiza-pc'   # dono/nome no GitHub; vazio = não procura atualização
$UrlNova  = "https://raw.githubusercontent.com/$Repositorio/main/OtimizaPC.bat"
$Pasta    = Join-Path $env:ProgramFiles 'OtimizaPC'   # só admin escreve aqui
$Carimbo  = Get-Date -Format 'yyyyMMdd-HHmmss'
$ArqLog   = Join-Path $Pasta "log-$Carimbo.txt"
$ArqDesf  = Join-Path $Pasta "desfazer-$Carimbo.jsonl"
$ArqAntes = Join-Path $Pasta 'antes.json'
$HiveNovo = 'OtimizaPC_Default'                       # modelo dos usuários novos
$NomePerfil = @{ 1 = 'PC BOM (básico)'; 2 = 'PC MÉDIO (razoável)'; 3 = 'PC FRACO (brutal)' }
$Larg = 74

# O OtimizaPC.exe usa este mesmo script por dentro. Nesse caso, em vez de
# escrever no console, cada linha vai marcada pra janela saber o que mostrar.
$Janela = [bool]$env:OTM_GUI
if ($Janela) {
    $Saida = New-Object IO.StreamWriter([Console]::OpenStandardOutput(), (New-Object Text.UTF8Encoding $false))
    $Saida.AutoFlush = $true
    function Write-Host([Parameter(Position = 0)]$Object, [switch]$NoNewline, $ForegroundColor = 'Gray') { Emitir 'L' $ForegroundColor $Object }
}
function Emitir {
    if ($script:Janela) { $script:Saida.WriteLine((@($args | ForEach-Object { ([string]$_) -replace '[\t\r\n]+', ' ' }) -join "`t")) }
}

# Otimizar tem que ser rápido: passou disso, o que é demorado fica pra próxima
$TempoMax = 100          # segundos
$FimGeral = [datetime]::MaxValue
$FimPasso = [datetime]::MaxValue

$Simular  = $false
$Avisos   = New-Object System.Collections.ArrayList
$Mudancas = 0

# ------------------------------------------------------------
#  LISTAS - é aqui que se mexe pra personalizar
#  Nivel: 1 = todos os perfis | 2 = médio e fraco | 3 = só fraco
# ------------------------------------------------------------

# Resumo que aparece ao passar o mouse no perfil (OtimizaPC.exe).
# Mexeu nas listas de baixo? Atualiza aqui também.
$Resumo = @{
    1 = @(
        'Cria um ponto de restauração'
        'Apaga arquivos temporários com mais de 1 dia'
        'Liga a limpeza automática todo mês (não mexe em Downloads nem na Lixeira)'
        'Desliga a telemetria do Windows'
        'Tira propaganda, sugestões e apps que se instalam sozinhos'
        'Desliga a gravação de jogos em segundo plano'
        'Chrome e Edge não ficam rodando depois de fechados'
        'Cuida do disco: TRIM no SSD, desfragmentação semanal no HD'
    )
    2 = @(
        'Tudo do PC bom'
        'Remove: Xbox, Candy Crush, Notícias, Clima, Paciência, Skype, Cortana, Filmes e TV, Realidade Misturada, 3D, Dicas, Hub de Comentários e Teams pessoal'
        'Remove, se tiver da Loja: Spotify, Netflix, TikTok, Disney+ e Facebook'
        'Tira da inicialização: Spotify, Steam, Discord, Skype, CCleaner etc.'
        'Tira os widgets e a busca na internet do menu Iniciar'
        'Desliga transparência e animações'
        'Limpa o cache do Chrome, do Edge e das miniaturas, e limita o dos navegadores'
        'Deixa a memória virtual no automático'
        'Desliga tarefas de coleta de dados e os serviços do Xbox e de mapas'
    )
    3 = @(
        'Tudo do PC médio'
        'Remove: OneDrive (só se ninguém usa), Copilot, Clipchamp, Mapas, Pessoas, Vincular ao Celular e Hub do Office'
        'Desliga as notificações na tela'
        'Visual no osso: sem sombras e efeitos de janela'
        'Desliga a indexação de pesquisa (se não tiver Outlook)'
        'Apps da Loja não rodam em segundo plano'
        'Abas paradas do Chrome e do Edge soltam memória mais cedo'
        'Desliga localização, relatório de erros e pré-carregamento de apps'
        'Desktop: energia em alto desempenho e hibernação menor'
    )
}

# Programas instalados pelo winget. Id = nome no catálogo; Achar = nome em
# "Aplicativos instalados"; Versao = '' pega a mais nova (ou põe uma pra travar nela)
$Programas = @(
    @{ Nome = 'Google Chrome'; Id = 'Google.Chrome'; Achar = 'Google Chrome'; Versao = '' }
    @{ Nome = 'LibreOffice'; Id = 'TheDocumentFoundation.LibreOffice'; Achar = 'LibreOffice *'; Versao = '' }
    @{ Nome = '7-Zip'; Id = '7zip.7zip'; Achar = '7-Zip*'; Versao = '' }
)

# Aplicativos da Loja removidos
$Apps = @(
    @{ Nivel = 2; Nome = 'Microsoft.BingNews' }
    @{ Nivel = 2; Nome = 'Microsoft.BingWeather' }
    @{ Nivel = 2; Nome = 'Microsoft.Getstarted' }
    @{ Nivel = 2; Nome = 'Microsoft.MicrosoftSolitaireCollection' }
    @{ Nivel = 2; Nome = 'Microsoft.MixedReality.Portal' }
    @{ Nivel = 2; Nome = 'Microsoft.Microsoft3DViewer' }
    @{ Nivel = 2; Nome = 'Microsoft.SkypeApp' }
    @{ Nivel = 2; Nome = 'Microsoft.Wallet' }
    @{ Nivel = 2; Nome = 'Microsoft.ZuneVideo' }
    @{ Nivel = 2; Nome = 'Microsoft.WindowsFeedbackHub' }
    @{ Nivel = 2; Nome = 'Microsoft.549981C3F5F10' }          # Cortana
    @{ Nivel = 2; Nome = 'Microsoft.XboxApp' }
    @{ Nivel = 2; Nome = 'Microsoft.GamingApp' }
    @{ Nivel = 2; Nome = 'Microsoft.XboxGamingOverlay' }
    @{ Nivel = 2; Nome = 'Microsoft.XboxSpeechToTextOverlay' }
    @{ Nivel = 2; Nome = 'Microsoft.Xbox.TCUI' }
    @{ Nivel = 2; Nome = 'MicrosoftTeams' }                   # Teams pessoal; o de trabalho (MSTeams) fica
    @{ Nivel = 2; Nome = 'king.com.*' }                       # Candy Crush e cia
    @{ Nivel = 2; Nome = 'SpotifyAB.SpotifyMusic' }
    @{ Nivel = 2; Nome = 'Disney.*' }
    @{ Nivel = 2; Nome = 'Facebook.*' }
    @{ Nivel = 2; Nome = 'BytedancePte.Ltd.TikTok' }
    @{ Nivel = 2; Nome = '4DF9E0F8.Netflix' }
    @{ Nivel = 3; Nome = 'Microsoft.People' }
    @{ Nivel = 3; Nome = 'Microsoft.WindowsMaps' }
    @{ Nivel = 3; Nome = 'Microsoft.YourPhone' }
    @{ Nivel = 3; Nome = 'Microsoft.MicrosoftOfficeHub' }
    @{ Nivel = 3; Nome = 'Microsoft.Copilot' }
    @{ Nivel = 3; Nome = 'Clipchamp.Clipchamp' }
)

# Serviços desligados
$Servicos = @(
    @{ Nivel = 1; Nome = 'DiagTrack';        Desc = 'telemetria' }
    @{ Nivel = 1; Nome = 'dmwappushservice'; Desc = 'telemetria (push)' }
    @{ Nivel = 1; Nome = 'RetailDemo';       Desc = 'modo demonstração de loja' }
    @{ Nivel = 2; Nome = 'MapsBroker';       Desc = 'mapas offline' }
    @{ Nivel = 2; Nome = 'XblAuthManager';   Desc = 'Xbox' }
    @{ Nivel = 2; Nome = 'XblGameSave';      Desc = 'Xbox' }
    @{ Nivel = 2; Nome = 'XboxNetApiSvc';    Desc = 'Xbox' }
    @{ Nivel = 2; Nome = 'WMPNetworkSvc';    Desc = 'compartilhar músicas na rede' }
    @{ Nivel = 3; Nome = 'WerSvc';           Desc = 'relatório de erros' }
    @{ Nivel = 3; Nome = 'lfsvc';            Desc = 'localização' }
    @{ Nivel = 3; Nome = 'wisvc';            Desc = 'Windows Insider' }
)

# Tarefas agendadas de coleta de dados (o "Appraiser" é famoso por travar HD)
$Tarefas = @(
    @{ Nivel = 2; Caminho = '\Microsoft\Windows\Application Experience\'; Nome = 'Microsoft Compatibility Appraiser' }
    @{ Nivel = 2; Caminho = '\Microsoft\Windows\Application Experience\'; Nome = 'ProgramDataUpdater' }
    @{ Nivel = 2; Caminho = '\Microsoft\Windows\Customer Experience Improvement Program\'; Nome = 'Consolidator' }
    @{ Nivel = 2; Caminho = '\Microsoft\Windows\Customer Experience Improvement Program\'; Nome = 'UsbCeip' }
    @{ Nivel = 2; Caminho = '\Microsoft\Windows\DiskDiagnostic\'; Nome = 'Microsoft-Windows-DiskDiagnosticDataCollector' }
    @{ Nivel = 2; Caminho = '\Microsoft\Windows\Feedback\Siuf\'; Nome = 'DmClient' }
)

# Programas tirados da inicialização (continuam instalados). Aceita curinga *.
# Só entra aqui o que com certeza não faz falta; o resto aparece no relatório.
$InicioDispensavel = @(
    'Spotify*', 'Discord*', 'Steam*', 'EpicGamesLauncher*', 'Skype*', 'iTunesHelper*',
    'CCleaner*', 'Opera*', 'uTorrent*', 'BitTorrent*', 'MicrosoftEdgeAutoLaunch*',
    'GoogleChromeAutoLaunch*', 'AdobeAAMUpdater*', 'Adobe Reader Speed Launcher*',
    'Adobe Acrobat Speed Launcher*', 'RiotClient*', 'WallpaperEngine*'
)

# Registro da máquina (HKLM)
$RegMaquina = @(
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'AllowTelemetry'; Valor = 1 }
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableWindowsConsumerFeatures'; Valor = 1 }
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Nome = 'AllowGameDVR'; Valor = 0 }
    # navegador não fica rodando escondido depois de fechado
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Microsoft\Edge'; Nome = 'StartupBoostEnabled'; Valor = 0 }
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Microsoft\Edge'; Nome = 'BackgroundModeEnabled'; Valor = 0 }
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Google\Chrome'; Nome = 'BackgroundModeEnabled'; Valor = 0 }
    # Sensor de Armazenamento: limpa temporários sem uso 1 vez por mês.
    # Os 0 querem dizer "nunca": Lixeira, Downloads e arquivos da nuvem ficam em paz.
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Microsoft\Windows\StorageSense'; Nome = 'ConfigStorageSenseRecycleBinCleanupThreshold'; Valor = 0 }
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Microsoft\Windows\StorageSense'; Nome = 'ConfigStorageSenseDownloadsCleanupThreshold'; Valor = 0 }
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Microsoft\Windows\StorageSense'; Nome = 'ConfigStorageSenseCloudContentDehydrationThreshold'; Valor = 0 }
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Microsoft\Windows\StorageSense'; Nome = 'ConfigStorageSenseGlobalCadence'; Valor = 30 }
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Microsoft\Windows\StorageSense'; Nome = 'AllowStorageSenseTemporaryFilesCleanup'; Valor = 1 }
    @{ Nivel = 1; Chave = 'SOFTWARE\Policies\Microsoft\Windows\StorageSense'; Nome = 'AllowStorageSenseGlobal'; Valor = 1 }
    # cache dos navegadores com teto de 320 MB (menor que isso deixa a internet mais lenta)
    @{ Nivel = 2; Chave = 'SOFTWARE\Policies\Microsoft\Edge'; Nome = 'DiskCacheSize'; Valor = 335544320 }
    @{ Nivel = 2; Chave = 'SOFTWARE\Policies\Google\Chrome'; Nome = 'DiskCacheSize'; Valor = 335544320 }
    # widgets / notícias na barra
    @{ Nivel = 2; Chave = 'SOFTWARE\Policies\Microsoft\Dsh'; Nome = 'AllowNewsAndInterests'; Valor = 0 }
    @{ Nivel = 2; Chave = 'SOFTWARE\Policies\Microsoft\Windows\Windows Feeds'; Nome = 'EnableFeeds'; Valor = 0 }
    # abas paradas soltam a memória
    @{ Nivel = 3; Chave = 'SOFTWARE\Policies\Microsoft\Edge'; Nome = 'SleepingTabsEnabled'; Valor = 1 }
    @{ Nivel = 3; Chave = 'SOFTWARE\Policies\Microsoft\Edge'; Nome = 'SleepingTabsTimeout'; Valor = 300 }
    @{ Nivel = 3; Chave = 'SOFTWARE\Policies\Google\Chrome'; Nome = 'HighEfficiencyModeEnabled'; Valor = 1 }
    @{ Nivel = 3; Chave = 'SOFTWARE\Policies\Google\Chrome'; Nome = 'MemorySaverModeSavings'; Valor = 2 }   # 2 = economia máxima
)

# Registro de cada usuário (HKCU)
$cdm = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
$exp = 'Software\Microsoft\Windows\CurrentVersion\Explorer'
$RegUsuario = @(
    # propaganda, sugestões e apps instalados sozinhos
    @{ Nivel = 1; Chave = $cdm; Nome = 'SilentInstalledAppsEnabled'; Valor = 0 }
    @{ Nivel = 1; Chave = $cdm; Nome = 'PreInstalledAppsEnabled'; Valor = 0 }
    @{ Nivel = 1; Chave = $cdm; Nome = 'OemPreInstalledAppsEnabled'; Valor = 0 }
    @{ Nivel = 1; Chave = $cdm; Nome = 'SystemPaneSuggestionsEnabled'; Valor = 0 }
    @{ Nivel = 1; Chave = $cdm; Nome = 'SoftLandingEnabled'; Valor = 0 }
    @{ Nivel = 1; Chave = $cdm; Nome = 'SubscribedContent-338388Enabled'; Valor = 0 }
    @{ Nivel = 1; Chave = $cdm; Nome = 'SubscribedContent-338389Enabled'; Valor = 0 }
    @{ Nivel = 1; Chave = $cdm; Nome = 'SubscribedContent-338393Enabled'; Valor = 0 }
    @{ Nivel = 1; Chave = $cdm; Nome = 'SubscribedContent-353694Enabled'; Valor = 0 }
    @{ Nivel = 1; Chave = $cdm; Nome = 'SubscribedContent-353696Enabled'; Valor = 0 }
    @{ Nivel = 1; Chave = 'Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Nome = 'Enabled'; Valor = 0 }
    # gravação de jogos em segundo plano
    @{ Nivel = 1; Chave = 'System\GameConfigStore'; Nome = 'GameDVR_Enabled'; Valor = 0 }
    @{ Nivel = 1; Chave = 'Software\Microsoft\Windows\CurrentVersion\GameDVR'; Nome = 'AppCaptureEnabled'; Valor = 0 }
    # menu iniciar sem busca na internet
    @{ Nivel = 2; Chave = 'Software\Policies\Microsoft\Windows\Explorer'; Nome = 'DisableSearchBoxSuggestions'; Valor = 1 }
    # visual mais leve
    @{ Nivel = 2; Chave = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Nome = 'EnableTransparency'; Valor = 0 }
    @{ Nivel = 2; Chave = "$exp\VisualEffects"; Nome = 'VisualFXSetting'; Valor = 3 }
    @{ Nivel = 2; Chave = "$exp\Advanced"; Nome = 'TaskbarAnimations'; Valor = 0 }
    @{ Nivel = 2; Chave = 'Control Panel\Desktop\WindowMetrics'; Nome = 'MinAnimate'; Valor = '0' }
    # visual no osso (letra continua suavizada e miniaturas continuam)
    @{ Nivel = 3; Chave = 'Control Panel\Desktop'; Nome = 'UserPreferencesMask'; Valor = [byte[]](0x90, 0x12, 0x03, 0x80, 0x10, 0x00, 0x00, 0x00) }
    @{ Nivel = 3; Chave = 'Control Panel\Desktop'; Nome = 'FontSmoothing'; Valor = '2' }
    @{ Nivel = 3; Chave = 'Control Panel\Desktop'; Nome = 'DragFullWindows'; Valor = '0' }
    @{ Nivel = 3; Chave = 'Control Panel\Desktop'; Nome = 'MenuShowDelay'; Valor = '50' }
    @{ Nivel = 3; Chave = "$exp\Advanced"; Nome = 'ListviewAlphaSelect'; Valor = 0 }
    @{ Nivel = 3; Chave = "$exp\Advanced"; Nome = 'ListviewShadow'; Valor = 0 }
    @{ Nivel = 3; Chave = 'Software\Microsoft\Windows\DWM'; Nome = 'EnableAeroPeek'; Valor = 0 }
    # notificações na tela
    @{ Nivel = 3; Chave = 'Software\Microsoft\Windows\CurrentVersion\PushNotifications'; Nome = 'ToastEnabled'; Valor = 0 }
    # apps da Loja não rodam em segundo plano
    @{ Nivel = 3; Chave = 'Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; Nome = 'GlobalUserDisabled'; Valor = 1 }
)

# ------------------------------------------------------------
#  TELA E LOG
# ------------------------------------------------------------
function Falar([string]$Texto, [string]$Cor = 'Gray') {
    Write-Host $Texto -ForegroundColor $Cor
    if (-not $script:Simular -and (Test-Path -LiteralPath $script:Pasta)) {
        try { [IO.File]::AppendAllText($script:ArqLog, $Texto + "`r`n", [Text.Encoding]::UTF8) } catch { $null = $_ }
    }
}
function Avisar([string]$Texto) {
    [void]$script:Avisos.Add($Texto)
    Falar "   ! $Texto" 'Yellow'
}
# Recado que não é mudança nem problema
function Notar([string]$Texto) {
    $script:Notou = $true
    Falar "   · $Texto" 'DarkGray'
}
function Feito([string]$Texto) {
    $script:Mudancas++
    if ($script:Simular) { Falar "   ○ faria: $Texto" 'DarkCyan' } else { Falar "   √ $Texto" 'Green' }
}
function Passo([string]$Titulo, [scriptblock]$Acao, [int]$Num, [int]$Total) {
    try { $Host.UI.RawUI.WindowTitle = "OtimizaPC - $Num de $Total - $Titulo" } catch { $null = $_ }
    Emitir 'P' $Num $Total $Titulo
    Falar ''
    Falar (' {0,2}/{1}  {2} ' -f $Num, $Total, $Titulo).PadRight($(if ($Janela) { 0 } else { $Larg }), '─') 'Cyan'
    $antes = $script:Mudancas
    $avisosAntes = $script:Avisos.Count
    $script:Notou = $false
    try {
        & $Acao
        if ($script:Mudancas -eq $antes -and $script:Avisos.Count -eq $avisosAntes -and -not $script:Notou) { Falar '   · nada pra mudar aqui' 'DarkGray' }
    } catch {
        Avisar "$Titulo - não deu certo: $($_.Exception.Message)"
    }
}
function Caixa([string[]]$Linhas, [string]$Cor = 'Cyan') {
    if ($Janela) { foreach ($l in $Linhas) { Falar "  $l" $Cor }; return }
    Falar ('  ┌' + ('─' * ($Larg - 4)) + '┐') $Cor
    foreach ($l in $Linhas) { Falar ('  │ ' + $l.PadRight($Larg - 6) + ' │') $Cor }
    Falar ('  └' + ('─' * ($Larg - 4)) + '┘') $Cor
}
function Barra([double]$Parte) {
    $n = [int][math]::Round([math]::Max([double]0, [math]::Min([double]1, $Parte)) * 20)
    ('█' * $n) + ('░' * (20 - $n))
}
function Preparar-Janela {
    # tamanho confortável, sem perder o histórico de rolagem
    try {
        $ui = $Host.UI.RawUI
        $ui.WindowTitle = 'OtimizaPC'
        $alt = [math]::Min(40, $ui.MaxPhysicalWindowSize.Height)
        $larg = [math]::Min(100, $ui.MaxPhysicalWindowSize.Width)
        if ($ui.BufferSize.Width -lt $larg) { $ui.BufferSize = New-Object Management.Automation.Host.Size $larg, 3000 }
        $ui.WindowSize = New-Object Management.Automation.Host.Size $larg, $alt
    } catch { $null = $_ }
}
function Mostrar-Logo {
    Write-Host ''
    foreach ($l in @(
            ' ██████╗ ████████╗██╗███╗   ███╗██╗███████╗ █████╗ ██████╗  ██████╗',
            '██╔═══██╗╚══██╔══╝██║████╗ ████║██║╚══███╔╝██╔══██╗██╔══██╗██╔════╝',
            '██║   ██║   ██║   ██║██╔████╔██║██║  ███╔╝ ███████║██████╔╝██║',
            '██║   ██║   ██║   ██║██║╚██╔╝██║██║ ███╔╝  ██╔══██║██╔═══╝ ██║',
            '╚██████╔╝   ██║   ██║██║ ╚═╝ ██║██║███████╗██║  ██║██║     ╚██████╗',
            ' ╚═════╝    ╚═╝   ╚═╝╚═╝     ╚═╝╚═╝╚══════╝╚═╝  ╚═╝╚═╝      ╚═════╝'
        )) { Write-Host "   $l" -ForegroundColor Cyan }
    Write-Host '   Exclusivo Prefeitura de Laguna - Setor de TI' -ForegroundColor White
    Write-Host "   versão $Versao" -ForegroundColor DarkGray
    Write-Host ''
}

function Passou-Tempo { (Get-Date) -gt $script:FimGeral -or (Get-Date) -gt $script:FimPasso }
# Roda num processo separado e desiste depois de X segundos. $false = não deu tempo.
function Rodar-ComPrazo([scriptblock]$Acao, [object[]]$Dados, [int]$Segundos) {
    $j = Start-Job -ScriptBlock $Acao -ArgumentList $Dados
    try {
        if (-not (Wait-Job $j -Timeout $Segundos)) { return $false }
        [void](Receive-Job $j -ErrorAction Stop)
        return $true
    } finally { Remove-Job $j -Force -ErrorAction SilentlyContinue }
}

# Cada mudança é anotada na hora, ANTES de acontecer, pra dar pra desfazer
function Anotar([hashtable]$Item) {
    if ($script:Simular) { return }
    $linha = ($Item | ConvertTo-Json -Compress -Depth 4) + "`r`n"
    [IO.File]::AppendAllText($script:ArqDesf, $linha, [Text.Encoding]::UTF8)
}

# ------------------------------------------------------------
#  REGISTRO
# ------------------------------------------------------------
function Abrir-Raiz([string]$Raiz) {
    $hive = if ($Raiz -eq 'HKU') { [Microsoft.Win32.RegistryHive]::Users } else { [Microsoft.Win32.RegistryHive]::LocalMachine }
    $vista = if ([Environment]::Is64BitOperatingSystem) { [Microsoft.Win32.RegistryView]::Registry64 } else { [Microsoft.Win32.RegistryView]::Registry32 }
    [Microsoft.Win32.RegistryKey]::OpenBaseKey($hive, $vista)
}
function Ler-Reg([string]$Raiz, [string]$Chave, [string]$Nome) {
    $base = Abrir-Raiz $Raiz
    try {
        $k = $base.OpenSubKey($Chave)
        if ($null -eq $k) { return $null }
        try {
            if ($k.GetValueNames() -notcontains $Nome) { return $null }
            $v = $k.GetValue($Nome, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            return @{ Tipo = [string]$k.GetValueKind($Nome); Valor = $v }
        } finally { $k.Close() }
    } finally { $base.Close() }
}
function Gravar-Reg([string]$Raiz, [string]$Chave, [string]$Nome, $Valor, [string]$Tipo) {
    $base = Abrir-Raiz $Raiz
    try {
        $k = $base.CreateSubKey($Chave)
        try { $k.SetValue($Nome, $Valor, [Microsoft.Win32.RegistryValueKind]$Tipo) } finally { $k.Close() }
    } finally { $base.Close() }
}
function Apagar-Reg([string]$Raiz, [string]$Chave, [string]$Nome) {
    $base = Abrir-Raiz $Raiz
    try {
        $k = $base.OpenSubKey($Chave, $true)
        if ($null -ne $k) { try { $k.DeleteValue($Nome, $false) } finally { $k.Close() } }
    } finally { $base.Close() }
}
function Listar-Reg([string]$Raiz, [string]$Chave, [switch]$Subchaves) {
    $base = Abrir-Raiz $Raiz
    try {
        $k = if ($Chave) { $base.OpenSubKey($Chave) } else { $base }
        if ($null -eq $k) { return @() }
        if ($Subchaves) { $r = $k.GetSubKeyNames() } else { $r = $k.GetValueNames() }
        if ($Chave) { $k.Close() }
        return @($r)
    } finally { $base.Close() }
}

# Muda um valor guardando o antigo. Devolve $true se mudou.
function Definir-Reg([string]$Raiz, [string]$Chave, [string]$Nome, $Valor) {
    $tipo = if ($Valor -is [byte[]]) { 'Binary' } elseif ($Valor -is [string[]]) { 'MultiString' } elseif ($Valor -is [string]) { 'String' } else { 'DWord' }
    $velho = Ler-Reg $Raiz $Chave $Nome
    if ($velho -and $velho.Tipo -eq $tipo -and (@($velho.Valor) -join ',') -eq (@($Valor) -join ',')) { return $false }
    if ($script:Simular) { return $true }
    $item = @{ T = 'reg'; Raiz = $Raiz; Chave = $Chave; Nome = $Nome; Existia = [bool]$velho }
    if ($velho) {
        $item.Tipo = $velho.Tipo
        $item.Valor = if ($velho.Tipo -eq 'Binary') { [Convert]::ToBase64String([byte[]]$velho.Valor) } else { $velho.Valor }
    }
    Anotar $item
    Gravar-Reg $Raiz $Chave $Nome $Valor $tipo
    return $true
}

# Apaga um valor guardando o antigo. Devolve $true se tinha o que apagar.
function Remover-Reg([string]$Raiz, [string]$Chave, [string]$Nome) {
    $velho = Ler-Reg $Raiz $Chave $Nome
    if (-not $velho) { return $false }
    if ($script:Simular) { return $true }
    $valor = if ($velho.Tipo -eq 'Binary') { [Convert]::ToBase64String([byte[]]$velho.Valor) } else { $velho.Valor }
    Anotar @{ T = 'reg'; Raiz = $Raiz; Chave = $Chave; Nome = $Nome; Existia = $true; Tipo = $velho.Tipo; Valor = $valor }
    Apagar-Reg $Raiz $Chave $Nome
    return $true
}

# Usuários logados agora. Não uso HKCU: se o UAC pedir a senha de outro
# administrador, HKCU seria o dele e não o de quem usa o PC.
function Obter-Usuarios {
    @(Listar-Reg 'HKU' '' -Subchaves | Where-Object { $_ -match '^S-1-(5-21|12-1)-[\d-]+$' })
}
function Montar-PerfilNovo {
    if ($script:Simular) { return $false }
    $arq = Join-Path $env:SystemDrive 'Users\Default\NTUSER.DAT'
    if (-not (Test-Path -LiteralPath $arq)) { return $false }
    return ((Rodar 'reg.exe' @('load', "HKU\$HiveNovo", $arq)) -eq 0)
}
function Desmontar-PerfilNovo {
    [GC]::Collect(); [GC]::WaitForPendingFinalizers()
    for ($i = 0; $i -lt 5; $i++) {
        if ((Rodar 'reg.exe' @('unload', "HKU\$HiveNovo")) -eq 0) { return }
        Start-Sleep -Milliseconds 500
    }
    Avisar 'O modelo de usuário novo ficou aberto; ele fecha sozinho quando reiniciar.'
}

# Roda um programa do Windows calado e devolve só o código de saída
function Rodar([string]$Programa, [string[]]$Parametros) {
    $ErrorActionPreference = 'Continue'
    & $Programa @Parametros 2>&1 | Out-Null
    return $LASTEXITCODE
}

# ------------------------------------------------------------
#  DIAGNÓSTICO
# ------------------------------------------------------------
function Obter-TipoDisco {
    try {
        $letra = $env:SystemDrive.Substring(0, 1)
        $num = (Get-Partition -DriveLetter $letra | Select-Object -First 1).DiskNumber
        $d = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq [string]$num } | Select-Object -First 1
        if ($d.MediaType -eq 'HDD') { return 'HD' }
        if ($d.MediaType -eq 'SSD' -or $d.BusType -in 'NVMe', 'SD', 'MMC') { return 'SSD' }
    } catch { $null = $_ }
    return 'Desconhecido'
}
function Medir {
    $so = Get-CimInstance Win32_OperatingSystem
    $c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    @{
        Data      = Get-Date -Format 'dd/MM/yyyy HH:mm'
        RamUsoMB  = [int](($so.TotalVisibleMemorySize - $so.FreePhysicalMemory) / 1024)
        Processos = @(Get-Process).Count
        LivreGB   = [math]::Round($c.FreeSpace / 1GB, 1)
    }
}
function Obter-Pc {
    $so = Get-CimInstance Win32_OperatingSystem
    $cs = Get-CimInstance Win32_ComputerSystem
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $soma = (Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue | Measure-Object Capacity -Sum).Sum
    if (-not $soma) { $soma = $cs.TotalPhysicalMemory }
    $c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    $build = [int]$so.BuildNumber
    @{
        Windows  = "$($so.Caption) (compilação $build)"
        Build    = $build
        Servidor = ($so.ProductType -ne 1)
        Cpu      = Nome-Cpu $cpu.Name
        Threads  = [int]$cs.NumberOfLogicalProcessors
        RamGB    = [int][math]::Round($soma / 1GB)
        Disco    = Obter-TipoDisco
        TotalGB  = [math]::Round($c.Size / 1GB)
        LivreGB  = [math]::Round($c.FreeSpace / 1GB, 1)
        Notebook = ([bool](Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue) -or $cs.PCSystemType -eq 2)
        Dominio  = [bool]$cs.PartOfDomain
    }
}
function Recomendar($Pc) {
    if ($Pc.RamGB -le 4 -or $Pc.Threads -le 2 -or ($Pc.Disco -eq 'HD' -and $Pc.RamGB -le 8)) { return 3 }
    if ($Pc.RamGB -ge 16 -and $Pc.Threads -ge 8 -and $Pc.Disco -ne 'HD') { return 1 }
    return 2
}
function Obter-Inicializacao {
    $run = 'Software\Microsoft\Windows\CurrentVersion\Run'
    $apr = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'
    $locais = @(
        @{ Raiz = 'HKLM'; Run = $run; Aprov = "$apr\Run" }
        @{ Raiz = 'HKLM'; Run = 'Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Aprov = "$apr\Run32" }
    )
    foreach ($u in Obter-Usuarios) { $locais += @{ Raiz = 'HKU'; Run = "$u\$run"; Aprov = "$u\$apr\Run" } }
    foreach ($l in $locais) {
        foreach ($n in (Listar-Reg $l.Raiz $l.Run)) {
            if (-not $n) { continue }
            $a = Ler-Reg $l.Raiz $l.Aprov $n
            # byte par = ligado, ímpar = desligado (igual ao Gerenciador de Tarefas)
            $ligado = -not ($a -and $a.Valor -is [byte[]] -and $a.Valor.Length -gt 0 -and ($a.Valor[0] % 2) -eq 1)
            [pscustomobject]@{ Nome = $n; Raiz = $l.Raiz; Aprov = $l.Aprov; Ligado = $ligado }
        }
    }
}
function Mostrar-Pc($Pc) {
    $m = Medir
    $ram = if ($Pc.RamGB) { $m.RamUsoMB / 1024 / $Pc.RamGB } else { 0 }
    $dis = if ($Pc.TotalGB) { 1 - $m.LivreGB / $Pc.TotalGB } else { 0 }
    Falar "   Windows   $($Pc.Windows)"
    Falar "   CPU       $($Pc.Cpu) ($($Pc.Threads) threads)"
    Falar "   Tipo      $(if ($Pc.Notebook) { 'notebook' } else { 'desktop' })$(if ($Pc.Dominio) { ', no domínio' })"
    Falar ('   Memória   {0} {1,3:N0}% de {2} GB' -f (Barra $ram), ($ram * 100), $Pc.RamGB) $(if ($ram -gt 0.85) { 'Red' } elseif ($ram -gt 0.7) { 'Yellow' } else { 'Gray' })
    Falar ('   Disco C   {0} {1,3:N0}% de {2} GB ({3})' -f (Barra $dis), ($dis * 100), $Pc.TotalGB, $Pc.Disco) $(if ($dis -gt 0.9) { 'Red' } elseif ($dis -gt 0.8) { 'Yellow' } else { 'Gray' })
}
function Mostrar-Dicas($Pc) {
    $d = @($script:DicasPecas)
    if ($Pc.Disco -eq 'HD') { $d += 'O Windows tá num HD. Trocar por SSD ajuda MUITO mais que qualquer otimização.' }
    if ($Pc.RamGB -le 4) { $d += "Só $($Pc.RamGB) GB de memória$(if ($script:SlotLivre) { ', e tem encaixe livre' }). Passar pra 8 GB muda a vida desse PC." }
    if ($Pc.TotalGB -gt 0 -and $Pc.LivreGB / $Pc.TotalGB -lt 0.1) { $d += 'Disco C quase cheio (menos de 10% livre). Isso sozinho já deixa tudo lento.' }
    if ($Pc.Build -lt 22000) { $d += 'Windows 10 perdeu o suporte em 14/10/2025. Sem o ESU, não tem mais correção de segurança.' }
    if (Test-Path -LiteralPath (Join-Path $env:SystemDrive 'Windows.old')) { $d += 'Tem uma pasta Windows.old ocupando espaço. Confere se não tem nada útil e apaga pela Limpeza de Disco.' }
    if ($d) {
        Falar ''
        Falar 'DICAS PRA ESSE PC' 'Yellow'
        foreach ($x in $d) { Falar "  * $x" 'Yellow'; Emitir 'T' $x }
    }
}
# ------------------------------------------------------------
#  DIAGNÓSTICO: só lê, não muda nada
# ------------------------------------------------------------
$DicasPecas = @()        # dicas que aparecem conforme olha as peças
$SlotLivre  = $false
$Perdeu     = 0          # pontos que o PC perde na nota

# BIOS barata vem com campo "preenche aqui"; isso não é informação
function Limpar-Texto($t) {
    $t = (([string]$t) -replace '\((R|TM|C)\)', '' -replace '\s+', ' ').Trim()
    if ($t -match '^(to be filled|default string|system (manufacturer|product|serial|version)|o\.?e\.?m|not (applicable|available|specified)|none|n/a|unknown|undefined|x+$|0+$|1234567)') { return '' }
    return $t
}
function Nome-Cpu($t) { ((Limpar-Texto $t) -replace '\s*(@|with Radeon|w/ Radeon).*$', '' -replace '\b(CPU|Processor|\w+-Core)\b', '' -replace '\s+', ' ').Trim() }
function Texto-Tamanho([double]$Bytes) {
    if ($Bytes -ge 0.95TB) { return ('{0:0.#} TB' -f ($Bytes / 1e12)) }
    if ($Bytes -ge 1GB) { return ('{0:0.#} GB' -f ($Bytes / 1GB)) }
    return ('{0:0} MB' -f ($Bytes / 1MB))
}
# Lê uma peça; se der erro nela, as outras continuam
function Ver-Peca([string]$Id, [string]$Nome, [scriptblock]$Ler) {
    $p = $null
    try { $p = & $Ler } catch { $null = $_ }
    if (-not $p) { $p = @{ Valor = 'Não consegui ler' } }
    $det = @($p.Detalhes | Where-Object { $_ })
    $estado = if ($p.Estado) { $p.Estado } else { 'ok' }
    $script:Perdeu += [int]$p.Perde
    $cor = switch ($estado) { 'ruim' { 'Red' } 'atencao' { 'Yellow' } default { 'Gray' } }
    Falar ('  {0,-15} {1}' -f $Nome, $p.Valor) $cor
    foreach ($d in $det) { Falar ('  {0,-15} {1}' -f '', $d) 'DarkGray' }
    Emitir 'H' $Id $Nome $p.Valor ($det -join '|') $p.Uso $estado
}
function Ver-Processador($Pc) {
    $c = @(Get-CimInstance Win32_Processor)
    $nuc = [int]($c | Measure-Object NumberOfCores -Sum).Sum
    $r = @{ Valor = Nome-Cpu $c[0].Name; Estado = 'ok'; Detalhes = @(
            "$nuc $(if ($nuc -eq 1) { 'núcleo' } else { 'núcleos' }) e $($Pc.Threads) threads"
            $(if ($c[0].MaxClockSpeed) { 'Frequência de {0:0.0} GHz' -f ($c[0].MaxClockSpeed / 1000) })
        )
    }
    if ($Pc.Threads -le 2) { $r.Estado = 'ruim'; $r.Perde = 20 } elseif ($Pc.Threads -le 4) { $r.Perde = 5 }
    return $r
}
function Ver-Video {
    $todas = @(Get-CimInstance Win32_VideoController)
    # tira as telas de mentira que programa de acesso remoto instala
    $v = @($todas | Where-Object { $_.Name -notmatch 'Remote|Virtual|Mirror|AnyDesk|TeamViewer|Parsec|Citrix|spacedesk|RustDesk|IddCx' })
    if (-not $v) { $v = $todas }
    if (-not $v) { return @{ Valor = 'Nenhuma encontrada'; Estado = 'atencao' } }

    # o Windows só informa até 4 GB por ali; o valor certo tá no registro do driver
    $mem = @{}
    $k = 'SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    foreach ($s in (Listar-Reg 'HKLM' $k -Subchaves | Where-Object { $_ -match '^\d{4}$' })) {
        try {
            $n = Ler-Reg 'HKLM' "$k\$s" 'DriverDesc'
            $q = Ler-Reg 'HKLM' "$k\$s" 'HardwareInformation.qwMemorySize'
            if ($n -and $q -and $q.Valor -isnot [array]) { $mem[[string]$n.Valor] = [double]$q.Valor }
        } catch { $null = $_ }
    }
    foreach ($x in $v) { if (-not $mem[[string]$x.Name] -and [double]$x.AdapterRAM -gt 0) { $mem[[string]$x.Name] = [double]$x.AdapterRAM } }
    $v = @($v | Sort-Object { [double]$mem[[string]$_.Name] } -Descending)
    $p = $v[0]
    $tela = $v | Where-Object { $_.CurrentHorizontalResolution } | Select-Object -First 1
    $l1 = @()
    if ($mem[[string]$p.Name]) { $l1 += "$(Texto-Tamanho $mem[[string]$p.Name]) de vídeo" }
    if ($tela) { $l1 += "$(if ($l1) { 'tela' } else { 'Tela' }) $($tela.CurrentHorizontalResolution) x $($tela.CurrentVerticalResolution)" }
    $l2 = if ($v.Count -gt 1) { 'Tem também ' + (Limpar-Texto $v[1].Name) }
    elseif ($p.DriverVersion) { "Driver $($p.DriverVersion)$(if ($p.DriverDate) { ' de ' + ([datetime]$p.DriverDate).ToString('MM/yyyy') })" }
    $r = @{ Valor = Limpar-Texto $p.Name; Estado = 'ok'; Detalhes = @(($l1 -join ', '), $l2) }
    if ($p.Name -match 'Microsoft Basic|Vídeo Básico|VGA (padrão|Graphics)') {
        $r.Estado = 'atencao'; $r.Perde = 10
        $script:DicasPecas += 'A placa de vídeo tá sem driver. Pega no Windows Update ou no site do fabricante.'
    }
    return $r
}
function Ver-Memoria($Pc) {
    $m = Medir
    $uso = if ($Pc.RamGB) { $m.RamUsoMB / 1024 / $Pc.RamGB } else { 0 }
    $pentes = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
    $tipos = @{ 20 = 'DDR'; 21 = 'DDR2'; 24 = 'DDR3'; 26 = 'DDR4'; 27 = 'LPDDR'; 28 = 'LPDDR2'; 29 = 'LPDDR3'; 30 = 'LPDDR4'; 34 = 'DDR5'; 35 = 'LPDDR5' }
    $l1 = @()
    $l2 = ''
    if ($pentes) {
        $tipo = $tipos[[int]$pentes[0].SMBIOSMemoryType]
        $vel = if ($pentes[0].ConfiguredClockSpeed) { $pentes[0].ConfiguredClockSpeed } else { $pentes[0].Speed }
        if ($tipo) { $l1 += $tipo }
        if ($vel) { $l1 += "$vel MHz" }
        $l1 += (@($pentes | Group-Object Capacity | ForEach-Object { "$($_.Count) x $(Texto-Tamanho $_.Name)" }) -join ' + ')
        $slots = [int](Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction SilentlyContinue | Where-Object { $_.Use -eq 3 } | Measure-Object MemoryDevices -Sum).Sum
        if ($slots -ge $pentes.Count) {
            $livre = $slots - $pentes.Count
            $script:SlotLivre = $livre -gt 0
            $l2 = "$slots $(if ($slots -eq 1) { 'encaixe' } else { 'encaixes' }), $(if ($livre -eq 0) { 'nenhum livre' } elseif ($livre -eq 1) { '1 livre' } else { "$livre livres" })"
        }
    }
    $r = @{ Valor = "$($Pc.RamGB) GB, $([int]($uso * 100))% em uso"; Uso = $uso; Estado = 'ok'; Detalhes = @(($l1 -join ', '), $l2) }
    if ($Pc.RamGB -le 4) { $r.Estado = 'ruim'; $r.Perde = 20 } elseif ($Pc.RamGB -lt 8) { $r.Estado = 'atencao'; $r.Perde = 12 } elseif ($uso -gt 0.85) { $r.Estado = 'atencao'; $r.Perde = 8 }
    return $r
}
function Ver-PlacaMae {
    $b = Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue | Select-Object -First 1
    $i = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue | Select-Object -First 1
    $s = Get-CimInstance Win32_ComputerSystem
    $curto = { param($t) (Limpar-Texto $t) -replace '(?i)[, ]+(inc|corp(oration)?|co|ltd|computer|technology|international)\b\.?', '' -replace '[,. ]+$', '' }
    $marca = & $curto $b.Manufacturer
    $modelo = "$(& $curto $s.Manufacturer) $(Limpar-Texto $s.Model)".Trim()
    $serie = Limpar-Texto $i.SerialNumber
    $bios = Limpar-Texto $i.SMBIOSBIOSVersion
    $l1 = @($modelo, $(if ($serie) { "série $serie" })) | Where-Object { $_ }
    $valor = "$marca $(Limpar-Texto $b.Product)".Trim()
    @{ Valor = $(if ($valor) { $valor } else { 'Sem identificação' }); Detalhes = @(
            ($l1 -join ', ')
            $(if ($bios) { "BIOS $bios$(if ($i.ReleaseDate) { ' de ' + ([datetime]$i.ReleaseDate).ToString('MM/yyyy') })" })
        )
    }
}
function Ver-Disco($Pc) {
    $num = [string](Get-Partition -DriveLetter $env:SystemDrive.Substring(0, 1) | Select-Object -First 1).DiskNumber
    $todos = @(Get-PhysicalDisk)
    $d = $todos | Where-Object { [string]$_.DeviceId -eq $num } | Select-Object -First 1
    $uso = if ($Pc.TotalGB) { 1 - $Pc.LivreGB / $Pc.TotalGB } else { 0 }
    $doente = $d -and [string]$d.HealthStatus -in 'Warning', 'Unhealthy', '1', '2'
    $horas = ''
    try {
        $c = $d | Get-StorageReliabilityCounter -ErrorAction Stop
        if ($c.Temperature -gt 0 -and $c.Temperature -lt 100) { $horas += ", $($c.Temperature) °C" }
        if ($c.PowerOnHours -gt 0) { $horas += ", $($c.PowerOnHours) h de uso" }
    } catch { $null = $_ }
    $tipo = if ($Pc.Disco -eq 'Desconhecido') { 'Disco' } else { $Pc.Disco }
    $r = @{ Valor = ('{0} de {1} GB, {2:0.#} GB livres' -f $tipo, $Pc.TotalGB, $Pc.LivreGB); Uso = $uso; Estado = 'ok'; Perde = 0; Detalhes = @(
            $(if ($d) { Limpar-Texto $d.FriendlyName })
            $(if ($doente) { "Saúde RUIM$horas" } elseif ([string]$d.HealthStatus -in 'Healthy', '0') { "Saúde boa$horas" })
        )
    }
    if ($Pc.Disco -eq 'HD') { $r.Estado = 'atencao'; $r.Perde += 20 }
    if ($uso -gt 0.9) { $r.Estado = 'ruim'; $r.Perde += 15 } elseif ($uso -gt 0.8) { $r.Estado = 'atencao'; $r.Perde += 7 }
    if ($doente) {
        $r.Estado = 'ruim'; $r.Perde += 50
        $script:DicasPecas = @('O disco tá avisando que vai dar problema. Faz backup AGORA e troca ele.') + $script:DicasPecas
    }
    return $r
}
function Ver-Rede {
    $a = @(Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' } | Sort-Object ifIndex)
    if (-not $a) { return @{ Valor = 'Sem conexão'; Estado = 'atencao' } }
    $ips = @(Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=TRUE')
    # se tiver mais de uma, vale a que tem saída pra rede
    $com = $a | Where-Object { $x = $_; $ips | Where-Object { $_.InterfaceIndex -eq $x.ifIndex -and $_.DefaultIPGateway } } | Select-Object -First 1
    $p = if ($com) { $com } else { $a[0] }
    $c = $ips | Where-Object { $_.InterfaceIndex -eq $p.ifIndex } | Select-Object -First 1
    $ip = @($c.IPAddress | Where-Object { $_ -match '^\d+(\.\d+){3}$' })[0]
    $tipo = if ("$($p.PhysicalMediaType) $($p.InterfaceDescription)" -match '802\.11|Wi-?Fi|Wireless') { 'Wi-Fi' } else { 'Cabo' }
    @{ Valor = "$tipo a $($p.LinkSpeed)"; Detalhes = @((Limpar-Texto $p.InterfaceDescription), "IP $(if ($ip) { $ip } else { 'nenhum' }), MAC $($p.MacAddress)") }
}
function Ver-Sistema($Pc) {
    $so = Get-CimInstance Win32_OperatingSystem
    $ver = Ler-Reg 'HKLM' 'SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'DisplayVersion'
    $dias = [int][math]::Floor(((Get-Date) - $so.LastBootUpTime).TotalDays)
    $r = @{ Valor = "$(([string]$so.Caption) -replace '^Microsoft ', '') $(if ($ver) { $ver.Valor })".Trim(); Estado = 'ok'; Detalhes = @(
            "Compilação $($Pc.Build), $($so.OSArchitecture)"
            "Ligado há $(if ($dias -lt 1) { 'menos de 1 dia' } elseif ($dias -eq 1) { '1 dia' } else { "$dias dias" })$(if ($Pc.Dominio) { ', no domínio' })"
            $(if ($so.InstallDate) { 'Instalado em ' + ([datetime]$so.InstallDate).ToString('MM/yyyy') })
        )
    }
    if ($Pc.Build -lt 22000) { $r.Estado = 'atencao'; $r.Perde = 10 }
    if ($dias -ge 10) {
        $r.Estado = 'atencao'; $r.Perde = [int]$r.Perde + 5
        $script:DicasPecas += "Faz $dias dias que não reinicia. Usa o Reiniciar mesmo, só desligar e ligar não conta."
    }
    return $r
}
function Ver-Inicio {
    $i = @(Obter-Inicializacao | Where-Object Ligado)
    $n = $i.Count
    $r = @{ Valor = $(if ($n -eq 0) { 'Nenhum programa' } elseif ($n -eq 1) { '1 programa' } else { "$n programas" }); Estado = 'ok'; Detalhes = @((@($i | ForEach-Object Nome) -join ', ')) }
    if ($n -gt 12) { $r.Estado = 'ruim'; $r.Perde = 12 } elseif ($n -gt 7) { $r.Estado = 'atencao'; $r.Perde = 6 }
    return $r
}
function Mostrar-Diagnostico($Pc) {
    $script:Perdeu = 0; $script:DicasPecas = @(); $script:SlotLivre = $false
    Falar ''
    Falar "PEÇAS DO PC ($env:COMPUTERNAME)" 'Cyan'
    Ver-Peca 'cpu' 'Processador' { Ver-Processador $Pc }
    Ver-Peca 'gpu' 'Placa de vídeo' { Ver-Video }
    Ver-Peca 'ram' 'Memória' { Ver-Memoria $Pc }
    Ver-Peca 'placa' 'Placa-mãe' { Ver-PlacaMae }
    Ver-Peca 'disco' 'Disco' { Ver-Disco $Pc }
    Ver-Peca 'rede' 'Rede' { Ver-Rede }
    Ver-Peca 'sistema' 'Sistema' { Ver-Sistema $Pc }
    Ver-Peca 'inicio' 'Abre sozinho' { Ver-Inicio }

    $nota = [math]::Max(5, 100 - $script:Perdeu)
    Falar ''
    Falar "  NOTA: $nota de 100" $(if ($nota -ge 75) { 'Green' } elseif ($nota -ge 50) { 'Yellow' } else { 'Red' })
    Emitir 'I' 'Nota' $nota

    Falar ''
    Falar 'COMO ESTÁ AGORA' 'Cyan'
    $m = Medir
    Falar "  Memória em uso: $($m.RamUsoMB) MB | Processos: $($m.Processos) | Livre no C: $($m.LivreGB) GB"
    if (Test-Path -LiteralPath $ArqAntes) {
        $a = Get-Content -LiteralPath $ArqAntes -Raw | ConvertFrom-Json
        Falar "  Antes ($($a.Data)): $($a.RamUsoMB) MB | $($a.Processos) processos | $($a.LivreGB) GB livres"
        Falar '  (pra comparar direito, reinicia e espera uns 5 minutos parado)' 'DarkGray'
    }
    Falar ''
    Falar 'PROGRAMAS QUE ABREM JUNTO COM O WINDOWS' 'Cyan'
    $i = @(Obter-Inicializacao | Where-Object Ligado)
    if ($i) { foreach ($p in $i) { Falar "  - $($p.Nome)" } } else { Falar '  (nenhum)' }
    Mostrar-Dicas $Pc
}

# ------------------------------------------------------------
#  AÇÕES
# ------------------------------------------------------------
function Criar-PontoRestauracao {
    if ($Simular) { Feito 'criar ponto de restauração'; return }
    $chave = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $nome = 'SystemRestorePointCreationFrequency'   # senão o Windows só deixa 1 por dia
    $velho = Ler-Reg 'HKLM' $chave $nome
    try {
        Gravar-Reg 'HKLM' $chave $nome 0 'DWord'
        $deu = Rodar-ComPrazo {
            param($disco, $nome)
            $ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
            Enable-ComputerRestore -Drive $disco
            Checkpoint-Computer -Description $nome -RestorePointType MODIFY_SETTINGS -WarningAction Stop
        } @("$env:SystemDrive\", "OtimizaPC $Carimbo") 40
        if ($deu) { Feito 'Ponto de restauração criado' }
        else { Avisar 'O ponto de restauração demorou demais, segui sem ele. O Desfazer do OtimizaPC continua valendo.' }
    } finally {
        if ($velho) { Gravar-Reg 'HKLM' $chave $nome $velho.Valor $velho.Tipo } else { Apagar-Reg 'HKLM' $chave $nome }
    }
}

# Confere se nenhuma pasta do caminho é atalho (junction) pra outro lugar
function Caminho-Seguro([string]$Alvo, [string]$Base) {
    $p = Get-Item -LiteralPath $Alvo -Force -ErrorAction SilentlyContinue
    while ($p) {
        if ($p.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
        if ($p.FullName -eq $Base) { return $true }
        $p = if ($p -is [IO.DirectoryInfo]) { $p.Parent } else { $p.Directory }
    }
    return $false
}

# Apaga arquivos com mais de $Dias dias. Não entra em atalhos de pasta (junction),
# senão um link dentro do Temp poderia levar a apagar coisa fora dele.
function Limpar-Pasta([string]$Raiz, [int]$Dias = 1) {
    $limite = (Get-Date).AddDays(-$Dias)
    $total = [long]0
    $pilha = New-Object System.Collections.Stack
    $pastas = New-Object System.Collections.ArrayList
    $r = Get-Item -LiteralPath $Raiz -Force -ErrorAction SilentlyContinue
    if ($null -eq $r -or ($r.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $total }
    $pilha.Push($r)
    while ($pilha.Count -and -not (Passou-Tempo)) {
        $p = $pilha.Pop()
        try { $itens = $p.GetFileSystemInfos() } catch { continue }
        foreach ($i in $itens) {
            if (Passou-Tempo) { break }
            if ($i.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            if ($i -is [IO.DirectoryInfo]) { $pilha.Push($i); [void]$pastas.Add($i); continue }
            if ($i.LastWriteTime -gt $limite -or $i.CreationTime -gt $limite -or $i.FullName -eq $env:OTM_SELF) { continue }
            $tam = $i.Length
            if (-not $script:Simular) {
                try { $i.Attributes = 'Normal'; $i.Delete() } catch { continue }   # em uso: deixa quieto
            }
            $total += $tam
        }
    }
    if (-not $script:Simular) {
        for ($n = $pastas.Count - 1; $n -ge 0; $n--) {
            # Delete() sem recursão só apaga pasta vazia
            if ($pastas[$n].CreationTime -lt $limite) { try { $pastas[$n].Delete() } catch { $null = $_ } }
        }
    }
    return $total
}
function Limpar-Temporarios([int]$Nivel) {
    $alvos = @((Join-Path $env:SystemRoot 'Temp'))
    $perfis = Get-CimInstance Win32_UserProfile | Where-Object { -not $_.Special -and $_.LocalPath }
    foreach ($p in $perfis) {
        $t = Join-Path $p.LocalPath 'AppData\Local\Temp'
        if (Caminho-Seguro $t $p.LocalPath) { $alvos += $t }
    }
    $alvos += Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportArchive'
    $alvos += Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportQueue'
    $soma = [long]0
    foreach ($a in $alvos) { $soma += Limpar-Pasta $a }

    if ($Nivel -ge 2) {
        # sobras de atualizações já baixadas (só se não tiver atualização esperando reiniciar)
        $wu = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update'
        if ((Listar-Reg 'HKLM' $wu -Subchaves) -contains 'RebootRequired') {
            Avisar 'Tem atualização do Windows esperando reiniciar; não mexi nos arquivos dela.'
        } else {
            $dl = Join-Path $env:SystemRoot 'SoftwareDistribution\Download'
            $rodando = @(Get-Service wuauserv, bits -ErrorAction SilentlyContinue | Where-Object Status -eq 'Running')
            try {
                if ($rodando -and -not $Simular) {
                    $rodando | Stop-Service -Force -NoWait -ErrorAction SilentlyContinue -WarningAction SilentlyContinue
                    for ($n = 0; $n -lt 10 -and (Get-Service wuauserv, bits | Where-Object Status -ne 'Stopped'); $n++) { Start-Sleep 1 }
                }
                if ($Simular -or -not (Get-Service wuauserv, bits -ErrorAction SilentlyContinue | Where-Object Status -ne 'Stopped')) { $soma += Limpar-Pasta $dl }
                else { Notar 'O Windows Update tá trabalhando agora: não mexi nos arquivos dele' }
            } finally {
                if (-not $Simular) { $rodando | Start-Service -ErrorAction SilentlyContinue }
            }
        }
    }
    if ($soma -gt 0) { Feito ('Limpar {0:N0} MB de arquivos temporários' -f ($soma / 1MB)) }
}

function Limpar-Navegadores {
    $perfis = @(Get-CimInstance Win32_UserProfile | Where-Object { -not $_.Special -and $_.LocalPath })
    foreach ($n in @(
            @{ Nome = 'Chrome'; Proc = 'chrome'; Pasta = 'AppData\Local\Google\Chrome\User Data' }
            @{ Nome = 'Edge'; Proc = 'msedge'; Pasta = 'AppData\Local\Microsoft\Edge\User Data' })) {
        if (Get-Process -Name $n.Proc -ErrorAction SilentlyContinue) {
            Avisar "O $($n.Nome) tá aberto, então pulei o cache dele. Fecha e roda de novo se quiser limpar."
            continue
        }
        $soma = [long]0
        foreach ($p in $perfis) {
            $dados = Join-Path $p.LocalPath $n.Pasta
            $subs = @(Get-ChildItem -LiteralPath $dados -Directory -Force -ErrorAction SilentlyContinue |
                    Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' })
            foreach ($s in $subs) {
                # só cache: senha, favorito, histórico e login ficam em outros arquivos
                foreach ($c in 'Cache', 'Code Cache', 'GPUCache') {
                    $alvo = Join-Path $s.FullName $c
                    if (Caminho-Seguro $alvo $p.LocalPath) { $soma += Limpar-Pasta $alvo 0 }
                }
            }
        }
        if ($soma -gt 0) { Feito ('Limpar {0:N0} MB de cache do {1}' -f ($soma / 1MB), $n.Nome) }
    }
}
# O Explorer segura esses arquivos abertos; o que não der agora some ao reiniciar
function Apagar-NoReinicio([string]$Arquivo) {
    if (-not ('OtimizaPC.Disco' -as [type])) {
        Add-Type -Namespace OtimizaPC -Name Disco -MemberDefinition '[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool MoveFileEx(string de, string para, int modo);'
    }
    # [NullString] manda nulo de verdade; $null viraria texto vazio
    return [OtimizaPC.Disco]::MoveFileEx($Arquivo, [NullString]::Value, 4)
}
function Limpar-Miniaturas {
    $agora = 0; $depois = 0
    foreach ($p in @(Get-CimInstance Win32_UserProfile | Where-Object { -not $_.Special -and $_.LocalPath })) {
        $dir = Join-Path $p.LocalPath 'AppData\Local\Microsoft\Windows\Explorer'
        if (-not (Caminho-Seguro $dir $p.LocalPath)) { continue }
        foreach ($a in @(Get-ChildItem -LiteralPath $dir -File -Force -Filter 'thumbcache_*.db' -ErrorAction SilentlyContinue)) {
            if ($Simular) { $agora++; continue }
            try { $a.Delete(); $agora++ } catch { if (Apagar-NoReinicio $a.FullName) { $depois++ } }
        }
    }
    if ($agora + $depois) { Feito "Cache de miniaturas limpo$(if ($depois) { ' (termina quando reiniciar)' })" }
}

function Desligar-Servico([string]$Nome, [string]$Desc) {
    $chave = "SYSTEM\CurrentControlSet\Services\$Nome"
    $ini = Ler-Reg 'HKLM' $chave 'Start'
    if (-not $ini -or $ini.Valor -eq 4) { return }
    if (-not $Simular) {
        $atraso = Ler-Reg 'HKLM' $chave 'DelayedAutostart'
        Anotar @{ T = 'servico'; Nome = $Nome; Inicio = [int]$ini.Valor; Atraso = [bool]($atraso -and $atraso.Valor -eq 1) }
        if ((Rodar 'sc.exe' @('config', $Nome, 'start=', 'disabled')) -ne 0) { Avisar "O Windows não deixou desligar o serviço $Nome."; return }
        Stop-Service -Name $Nome -Force -NoWait -ErrorAction SilentlyContinue -WarningAction SilentlyContinue
    }
    Feito "Serviço desligado: $Nome ($Desc)"
}

function Desligar-Tarefas([int]$Nivel) {
    foreach ($t in $Tarefas | Where-Object { $_.Nivel -le $Nivel }) {
        $x = Get-ScheduledTask -TaskPath $t.Caminho -TaskName $t.Nome -ErrorAction SilentlyContinue
        if (-not $x -or [string]$x.State -eq 'Disabled') { continue }
        if (-not $Simular) {
            Anotar @{ T = 'tarefa'; Caminho = $t.Caminho; Nome = $t.Nome }
            try { $x | Disable-ScheduledTask | Out-Null } catch { Avisar "Não deixou desligar a tarefa $($t.Nome)."; continue }
        }
        Feito "Tarefa desligada: $($t.Nome)"
    }
}

function Remover-Apps([int]$Nivel) {
    $lista = @($Apps | Where-Object { $_.Nivel -le $Nivel } | ForEach-Object { $_.Nome })
    $casa = { param($n) foreach ($p in $lista) { if ($n -like $p) { return $true } }; return $false }
    # primeiro o "modelo", pra não voltar em usuário novo
    $faltou = 0
    foreach ($a in @(Get-AppxProvisionedPackage -Online)) {
        if (-not (& $casa $a.DisplayName)) { continue }
        if (Passou-Tempo) { $faltou++; continue }
        if (-not $Simular) {
            try { Remove-AppxProvisionedPackage -Online -PackageName $a.PackageName | Out-Null } catch { Avisar "Não consegui tirar $($a.DisplayName) dos usuários novos."; continue }
        }
        Feito "App não vem mais em usuário novo: $($a.DisplayName)"
    }
    foreach ($a in @(Get-AppxPackage -AllUsers)) {
        if ($a.NonRemovable -or $a.IsFramework -or -not (& $casa $a.Name)) { continue }
        if (Passou-Tempo) { $faltou++; continue }
        if (-not $Simular) {
            try { Remove-AppxPackage -Package $a.PackageFullName -AllUsers } catch { Avisar "Não consegui remover o app $($a.Name)."; continue }
            Anotar @{ T = 'app'; Nome = $a.Name }
        }
        Feito "App removido: $($a.Name)"
    }
    if ($faltou) { Avisar "Parei pra não passar do tempo: ficaram $faltou remoções de apps. Roda de novo que ele continua de onde parou." }
}

function Aplicar-Registro([int]$Nivel) {
    $n = 0
    foreach ($r in $RegMaquina | Where-Object { $_.Nivel -le $Nivel }) {
        try { if (Definir-Reg 'HKLM' $r.Chave $r.Nome $r.Valor) { $n++ } } catch { Avisar "Registro $($r.Nome): $($_.Exception.Message)" }
    }
    if ($n) { Feito "$n ajustes no Windows e nos navegadores" }

    $montou = Montar-PerfilNovo
    try {
        $alvos = @(Obter-Usuarios)
        if (-not $alvos) { Avisar 'Ninguém logado: os ajustes visuais só vão valer pra usuário novo.' }
        if ($montou) { $alvos += $HiveNovo }
        foreach ($u in $alvos) {
            $n = 0
            foreach ($r in $RegUsuario | Where-Object { $_.Nivel -le $Nivel }) {
                try { if (Definir-Reg 'HKU' "$u\$($r.Chave)" $r.Nome $r.Valor) { $n++ } } catch { Avisar "Registro $($r.Nome): $($_.Exception.Message)" }
            }
            $quem = 'usuários novos'
            if ($u -ne $HiveNovo) {
                try { $quem = (New-Object Security.Principal.SecurityIdentifier $u).Translate([Security.Principal.NTAccount]).Value } catch { $quem = $u }
            }
            if ($n) { Feito "$n ajustes de aparência e propaganda ($quem)" }
        }
    } finally { if ($montou) { Desmontar-PerfilNovo } }
}

function Desligar-Inicio($Item) {
    # mesmo formato que o Gerenciador de Tarefas usa: 03 + data
    $b = [byte[]](@(3, 0, 0, 0) + [BitConverter]::GetBytes([long](Get-Date).ToFileTimeUtc()))
    if (Definir-Reg $Item.Raiz $Item.Aprov $Item.Nome $b) { Feito "Não abre mais com o Windows: $($Item.Nome)" }
}
# Alguém usa OneDrive nesse PC? Olha conta configurada e também pasta com
# arquivo em TODOS os usuários, inclusive quem não está logado.
function Testar-OneDrive {
    foreach ($u in Obter-Usuarios) {
        foreach ($c in (Listar-Reg 'HKU' "$u\Software\Microsoft\OneDrive\Accounts" -Subchaves)) {
            if (Ler-Reg 'HKU' "$u\Software\Microsoft\OneDrive\Accounts\$c" 'UserFolder') { return $true }
        }
    }
    foreach ($p in @(Get-CimInstance Win32_UserProfile | Where-Object { -not $_.Special -and $_.LocalPath })) {
        foreach ($d in @(Get-ChildItem -LiteralPath $p.LocalPath -Directory -Force -Filter 'OneDrive*' -ErrorAction SilentlyContinue)) {
            try { $tem = @(Get-ChildItem -LiteralPath $d.FullName -Force | Where-Object { $_.Name -ne 'desktop.ini' }).Count } catch { $tem = 1 }
            if ($tem) { return $true }   # na dúvida, considera que usa
        }
    }
    return $false
}
function Remover-OneDrive {
    if (Testar-OneDrive) { Notar 'Tem gente usando OneDrive nesse PC: não mexi'; return }
    $un = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe'
    $eu = Obter-MeuSid
    $param = $null
    if (Ler-Reg 'HKLM' $un 'UninstallString') { $param = '/uninstall /allusers' }
    elseif (Ler-Reg 'HKU' "$eu\$un" 'UninstallString') { $param = '/uninstall' }
    if ($param) {
        # uso só o instalador do próprio Windows: o caminho anotado no registro
        # do usuário poderia ter sido trocado, e aqui a gente roda como admin
        $exe = @('System32', 'SysWOW64' | ForEach-Object { Join-Path $env:SystemRoot "$_\OneDriveSetup.exe" } | Where-Object { Test-Path -LiteralPath $_ })
        if (-not $exe) { Avisar 'Não achei o desinstalador do OneDrive. Tira ele por Configurações > Aplicativos.' }
        else {
            if (-not $Simular) {
                $pr = Start-Process -FilePath $exe[0] -ArgumentList $param -PassThru -WindowStyle Hidden
                if (-not $pr.WaitForExit(20000)) { Notar 'O desinstalador do OneDrive termina sozinho em segundo plano' }
                Anotar @{ T = 'app'; Nome = 'OneDrive (esse é no site da Microsoft)' }
            }
            Feito 'OneDrive desinstalado (ninguém usava)'
        }
    } else {
        foreach ($u in Obter-Usuarios) {
            if (Ler-Reg 'HKU' "$u\$un" 'UninstallString') { Avisar 'O OneDrive é de outro usuário: só tirei da inicialização. Pra desinstalar, usa Configurações > Aplicativos na conta dele.'; break }
        }
    }
    # usuário novo não ganha OneDrive instalado sozinho
    if (Montar-PerfilNovo) {
        try {
            if (Remover-Reg 'HKU' "$HiveNovo\Software\Microsoft\Windows\CurrentVersion\Run" 'OneDriveSetup') { Feito 'OneDrive não se instala mais em usuário novo' }
        } finally { Desmontar-PerfilNovo }
    }
}
function Obter-MeuSid { [Security.Principal.WindowsIdentity]::GetCurrent().User.Value }
function Limpar-Inicializacao([int]$Nivel) {
    # OneDrive só sai da inicialização se ninguém usar
    $usaOneDrive = Testar-OneDrive
    foreach ($i in @(Obter-Inicializacao | Where-Object Ligado)) {
        $nome = $i.Nome
        $tirar = [bool]($InicioDispensavel | Where-Object { $nome -like $_ })
        if ($nome -eq 'OneDrive' -and $Nivel -ge 3 -and -not $usaOneDrive) { $tirar = $true }
        if ($tirar) { Desligar-Inicio $i }
    }
}

function Ajustar-Indexacao {
    # O Outlook usa essa indexação pra pesquisar e-mail; se tiver Outlook, fica
    $ol = Listar-Reg 'HKLM' 'SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths' -Subchaves
    if ($ol -contains 'OUTLOOK.EXE') { Notar 'Outlook instalado: mantive a indexação de pesquisa'; return }
    Desligar-Servico 'WSearch' 'indexação; a pesquisa continua, só que mais devagar'
}
function Ajustar-Memoria([int]$Nivel, $Pc) {
    # Arquivo de paginação: "?:" é o automático do Windows. Só mexe se alguém
    # tirou do padrão, e só com espaço sobrando no C.
    $k = 'SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
    $p = Ler-Reg 'HKLM' $k 'PagingFiles'
    if ($p -and -not (@($p.Valor) -match '^\?:')) {
        if ($Pc.LivreGB -lt 5) { Notar 'Memória virtual fora do padrão, mas o disco tá cheio demais pra mexer. Libera espaço e roda de novo.' }
        elseif (Definir-Reg 'HKLM' $k 'PagingFiles' ([string[]]@('?:\pagefile.sys'))) { Feito 'Memória virtual no automático (vale depois de reiniciar)' }
    }
    if ($Nivel -lt 3) { return }

    # Edge solta abas paradas quando passa de metade da memória do PC
    $lim = [int][math]::Max(1024, [math]::Min(4096, $Pc.RamGB * 512))
    if (Definir-Reg 'HKLM' 'SOFTWARE\Policies\Microsoft\Edge' 'TotalMemoryLimitMb' $lim) { Feito "Edge com limite de $($lim / 1024) GB de memória" }

    # Só o pré-carregamento de apps. O SysMain fica: a compressão de memória
    # depende dele, e é o que segura PC com pouca RAM.
    $m = Get-MMAgent
    if ($m.ApplicationPreLaunch) {
        if (-not $Simular) { Anotar @{ T = 'prelaunch' }; Disable-MMAgent -ApplicationPreLaunch }
        Feito 'Pré-carregamento de apps desligado'
    }
}
function Ajustar-Energia($Pc) {
    if ($Pc.Notebook) { Notar 'Notebook: mantive a energia como está, pra não matar a bateria'; return }
    $alto = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
    $guid = '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}'
    $atual = [regex]::Match((& powercfg.exe /getactivescheme | Out-String), $guid, 'IgnoreCase').Value
    $lista = & powercfg.exe /list | Out-String
    if ($atual -and $atual -ne $alto -and $lista -match $alto) {
        if (-not $Simular) {
            Anotar @{ T = 'energia'; Guid = $atual }
            if ((Rodar 'powercfg.exe' @('/setactive', $alto)) -ne 0) { throw 'o Windows recusou o plano de energia' }
        }
        Feito 'Plano de energia: alto desempenho'
    }
    # arquivo de hibernação menor; a inicialização rápida continua funcionando
    $k = 'SYSTEM\CurrentControlSet\Control\Power'
    $h = Ler-Reg 'HKLM' $k 'HibernateEnabled'
    $t = Ler-Reg 'HKLM' $k 'HiberFileType'
    if ($h -and $h.Valor -eq 1 -and $t -and $t.Valor -eq 2) {
        if (-not $Simular) {
            Anotar @{ T = 'hibernacao' }
            [void](Rodar 'powercfg.exe' @('/hibernate', '/size', '0'))
            if ((Rodar 'powercfg.exe' @('/hibernate', '/type', 'reduced')) -ne 0) { Avisar 'Não deu pra diminuir o arquivo de hibernação.'; return }
        }
        Feito 'Arquivo de hibernação reduzido (libera uns GB)'
    }
}
function Limpar-Componentes {
    if (-not $Simular) {
        Falar '   Pode levar de 5 a 30 minutos em PC lento. Não fecha a janela...' 'DarkGray'
        $cod = Rodar 'dism.exe' @('/Online', '/Cleanup-Image', '/StartComponentCleanup', '/Quiet', '/NoRestart')
        if ($cod -notin 0, 3010) { throw "o DISM devolveu o código $cod" }
    }
    Feito 'Versões velhas de atualizações removidas'
}
function Cuidar-Disco($Pc) {
    if ($Pc.Disco -eq 'SSD') {
        if (-not $Simular) { Optimize-Volume -DriveLetter $env:SystemDrive.Substring(0, 1) -ReTrim }
        Feito 'TRIM no SSD'
    } elseif ($Pc.Disco -eq 'HD') {
        # desfragmentar agora levaria horas; garanto que a tarefa semanal esteja ligada
        $t = Get-ScheduledTask -TaskPath '\Microsoft\Windows\Defrag\' -TaskName 'ScheduledDefrag' -ErrorAction SilentlyContinue
        if ($t -and [string]$t.State -eq 'Disabled') {
            if (-not $Simular) { $t | Enable-ScheduledTask | Out-Null }
            Feito 'Desfragmentação semanal religada'
        } else { Notar 'HD: a desfragmentação semanal do Windows já cuida disso' }
    }
}

# ------------------------------------------------------------
#  INSTALAR PROGRAMAS
# ------------------------------------------------------------
function Testar-Instalado([string]$Padrao) {
    $un = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'
    $locais = @(@{ R = 'HKLM'; C = $un }, @{ R = 'HKLM'; C = 'SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall' })
    foreach ($u in Obter-Usuarios) { $locais += @{ R = 'HKU'; C = "$u\$un" } }
    foreach ($l in $locais) {
        foreach ($s in (Listar-Reg $l.R $l.C -Subchaves)) {
            $n = Ler-Reg $l.R "$($l.C)\$s" 'DisplayName'
            if ($n -and $n.Valor -like $Padrao) { return $true }
        }
    }
    return $false
}
function Achar-Winget {
    $w = Get-Command winget.exe -ErrorAction SilentlyContinue
    if ($w) { return $w.Source }
    # PC recém-formatado: o winget já vem, mas pode não estar registrado ainda
    try {
        Add-AppxPackage -RegisterByFamilyName -MainPackage 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe'
        $w = Get-Command winget.exe -ErrorAction SilentlyContinue
        if ($w) { return $w.Source }
    } catch { $null = $_ }
    $p = Get-AppxPackage -AllUsers -Name 'Microsoft.DesktopAppInstaller' -ErrorAction SilentlyContinue | Where-Object InstallLocation | Select-Object -Last 1
    if ($p) {
        $exe = Join-Path $p.InstallLocation 'winget.exe'
        if (Test-Path -LiteralPath $exe) { return $exe }
    }
    return $null
}
function Instalar-Um($P) {
    if (Testar-Instalado $P.Achar) { Notar 'já tava instalado'; return }
    if ($Simular) { Feito "Instalar $($P.Nome)"; return }
    $w = Achar-Winget
    if (-not $w) { throw 'o winget ainda não tá pronto nesse PC. Abre a Microsoft Store, atualiza o "Instalador de Aplicativo" e tenta de novo' }
    Falar '   Baixando e instalando, pode demorar uns minutos...' 'DarkGray'
    $a = @('install', '--id', $P.Id, '--exact', '--source', 'winget', '--silent', '--accept-package-agreements', '--accept-source-agreements')
    if ($P.Versao) { $a += '--version', $P.Versao }
    $cod = Rodar $w ($a + '--scope', 'machine')
    # -1978335216: não tem instalador "pra todos os usuários"; tenta o normal
    if ($cod -eq -1978335216) { $cod = Rodar $w $a }
    # quem manda é o Windows: só conta como feito se o programa apareceu mesmo
    if (Testar-Instalado $P.Achar) { Feito "$($P.Nome) instalado"; return }
    $dica = switch ($cod) {
        -1978335215 { ': o arquivo baixado não bateu com o código de segurança, então não instalei' }
        -1978335224 { ': o download falhou, confere a internet' }
        default { " (código $cod)" }
    }
    throw "não instalou$dica"
}
function Obter-Escolhidos {
    if (-not $env:OTM_PROGRAMAS) { return $Programas }
    $ids = $env:OTM_PROGRAMAS.Split(',')
    return @($Programas | Where-Object { $ids -contains $_.Id })
}
function Instalar-Programas([switch]$Continuar) {
    if (-not $Continuar) { $script:Mudancas = 0; $script:Avisos.Clear() }
    if (-not $Simular) { [void](New-Item -ItemType Directory -Path $Pasta -Force) }
    $lista = @(Obter-Escolhidos)
    $antes = $script:Mudancas
    Falar ''
    Caixa @("INSTALAR PROGRAMAS$(if ($Simular) { '  ·  SIMULAÇÃO, nada é alterado' })")
    for ($k = 0; $k -lt $lista.Count; $k++) {
        $prog = $lista[$k]
        Passo $prog.Nome { Instalar-Um $prog } ($k + 1) $lista.Count
    }
    Falar ''
    if ($Simular) { Caixa @("SIMULAÇÃO: $($Mudancas - $antes) programas seriam instalados.") }
    else { Caixa @("PROGRAMAS: $($Mudancas - $antes) instalados  ·  $($lista.Count) na lista") 'Green' }
}

# ------------------------------------------------------------
#  OTIMIZAR / DESFAZER
# ------------------------------------------------------------
function Otimizar([int]$Nivel, $Pc) {
    $script:Mudancas = 0
    $script:Avisos.Clear()
    if (-not $Simular) {
        [void](New-Item -ItemType Directory -Path $Pasta -Force)
        # guarda só a primeira medição, pra comparar com o PC "original"
        if (-not (Test-Path -LiteralPath $ArqAntes)) {
            [IO.File]::WriteAllText($ArqAntes, (Medir | ConvertTo-Json), [Text.Encoding]::UTF8)
        }
    }
    $inicio = Get-Date
    Falar ''
    Caixa @("$($NomePerfil[$Nivel])$(if ($Simular) { '  ·  SIMULAÇÃO, nada é alterado' })")
    Mostrar-Pc $Pc

    # o que é rápido e dá mais resultado vem primeiro; Max = limite do passo em segundos
    $script:FimGeral = $inicio.AddSeconds($TempoMax)
    $roteiro = @(
        @{ Nivel = 1; Nome = 'Ponto de restauração'; Acao = { Criar-PontoRestauracao } }
        @{ Nivel = 1; Nome = 'Serviços desnecessários'; Acao = {
                foreach ($s in $Servicos | Where-Object { $_.Nivel -le $Nivel }) { Desligar-Servico $s.Nome $s.Desc }
            }
        }
        @{ Nivel = 2; Nome = 'Programas que abrem com o Windows'; Acao = { Limpar-Inicializacao $Nivel } }
        @{ Nivel = 2; Nome = 'Tarefas de coleta de dados'; Acao = { Desligar-Tarefas $Nivel } }
        @{ Nivel = 1; Nome = 'Ajustes do Windows'; Acao = { Aplicar-Registro $Nivel } }
        @{ Nivel = 3; Nome = 'Indexação de pesquisa'; Acao = { Ajustar-Indexacao } }
        @{ Nivel = 2; Nome = 'Memória'; Acao = { Ajustar-Memoria $Nivel $Pc } }
        @{ Nivel = 3; Nome = 'Energia'; Acao = { Ajustar-Energia $Pc } }
        @{ Nivel = 1; Nome = 'Arquivos temporários'; Max = 20; Acao = { Limpar-Temporarios $Nivel } }
        @{ Nivel = 2; Nome = 'Cache dos navegadores'; Max = 10; Acao = { Limpar-Navegadores } }
        @{ Nivel = 2; Nome = 'Cache de miniaturas'; Max = 5; Acao = { Limpar-Miniaturas } }
        @{ Nivel = 3; Nome = 'OneDrive'; Max = 20; Acao = { Remover-OneDrive } }
        @{ Nivel = 2; Nome = 'Aplicativos inúteis'; Max = 60; Acao = { Remover-Apps $Nivel } }
        @{ Nivel = 1; Nome = 'Disco'; Max = 20; Acao = { Cuidar-Disco $Pc } }
    )
    $passos = @($roteiro | Where-Object { $_.Nivel -le $Nivel })
    for ($k = 0; $k -lt $passos.Count; $k++) {
        $q = $passos[$k]
        $script:FimPasso = if ($q.Max) { (Get-Date).AddSeconds($q.Max) } else { [datetime]::MaxValue }
        # só os passos com Max podem ser pulados; o resto é rápido e sempre roda
        if ($q.Max -and (Get-Date) -gt $script:FimGeral) {
            Passo $q.Nome { Avisar "Pulei ""$($q.Nome)"" pra não passar do tempo. Roda de novo se quiser." } ($k + 1) $passos.Count
        } else { Passo $q.Nome $q.Acao ($k + 1) $passos.Count }
    }
    $script:FimGeral = $script:FimPasso = [datetime]::MaxValue

    Falar ''
    if ($Simular) {
        Caixa @("SIMULAÇÃO: $Mudancas ações seriam feitas. Nada foi alterado.")
    } else {
        $seg = [int]((Get-Date) - $inicio).TotalSeconds
        Caixa @('PRONTO!', "$Mudancas $(if ($Mudancas -eq 1) { 'ação feita' } else { 'ações feitas' })  ·  $($Avisos.Count) $(if ($Avisos.Count -eq 1) { 'aviso' } else { 'avisos' })  ·  $([math]::Floor($seg / 60)) min $($seg % 60) s") 'Green'
        Falar "   Relatório: $ArqLog" 'DarkGray'
    }
    if ($Nivel -ge 2 -and -not $Simular) {
        $i = @(Obter-Inicializacao | Where-Object Ligado)
        if ($i) {
            Falar ''
            Falar 'Ainda abrem com o Windows (vê se precisa de todos; dá pra tirar no Gerenciador de Tarefas):'
            foreach ($p in $i) { Falar "  - $($p.Nome)" }
        }
    }
    Mostrar-Dicas $Pc
}

function Limpar-AFundo {
    $script:Mudancas = 0
    $script:Avisos.Clear()
    if (-not $Simular) { [void](New-Item -ItemType Directory -Path $Pasta -Force) }
    Falar ''
    Caixa @("LIMPEZA PROFUNDA$(if ($Simular) { '  ·  SIMULAÇÃO, nada é alterado' })")
    Passo 'Sobras de atualizações' { Limpar-Componentes } 1 1
}

function Desfazer-Item($i) {
    switch ($i.T) {
        'reg' {
            if (-not $i.Existia) { Apagar-Reg $i.Raiz $i.Chave $i.Nome; return }
            $v = switch ($i.Tipo) {
                'Binary' { , [Convert]::FromBase64String([string]$i.Valor) }
                'MultiString' { , [string[]]@($i.Valor | Where-Object { $null -ne $_ }) }
                'DWord' { [int]$i.Valor }
                'QWord' { [long]$i.Valor }
                default { [string]$i.Valor }
            }
            Gravar-Reg $i.Raiz $i.Chave $i.Nome $v $i.Tipo
        }
        'servico' {
            $modo = switch ([int]$i.Inicio) { 2 { if ($i.Atraso) { 'delayed-auto' } else { 'auto' } } 3 { 'demand' } default { $null } }
            if ($modo -and (Rodar 'sc.exe' @('config', $i.Nome, 'start=', $modo)) -ne 0) { throw "serviço $($i.Nome)" }
        }
        'tarefa' { Enable-ScheduledTask -TaskPath $i.Caminho -TaskName $i.Nome | Out-Null }
        'prelaunch' { Enable-MMAgent -ApplicationPreLaunch }
        'energia' { if ((Rodar 'powercfg.exe' @('/setactive', $i.Guid)) -ne 0) { throw 'plano de energia' } }
        'hibernacao' { if ((Rodar 'powercfg.exe' @('/hibernate', '/type', 'full')) -ne 0) { throw 'arquivo de hibernação' } }
    }
}
function Desfazer-Tudo {
    $script:Avisos.Clear()
    $arqs = @(Get-ChildItem -Path $Pasta -Filter 'desfazer-*.jsonl' -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    if (-not $arqs) { Falar ''; Falar 'Não tem nada pra desfazer nesse PC.' 'Yellow'; return $false }
    Falar ''
    Caixa @('DESFAZENDO TUDO')
    $apps = @(); $ok = 0
    $montou = Montar-PerfilNovo
    try {
        foreach ($a in $arqs) {
            $linhas = @([IO.File]::ReadAllLines($a.FullName, [Text.Encoding]::UTF8) | Where-Object { $_.Trim() })
            [array]::Reverse($linhas)   # da última mudança pra primeira
            $falhas = New-Object System.Collections.ArrayList
            foreach ($l in $linhas) {
                try {
                    $i = $l | ConvertFrom-Json
                    if ($i.T -eq 'app') { $apps += $i.Nome; continue }
                    # usuário que não está logado: deixa pendente em vez de gravar no lugar errado
                    if ($i.T -eq 'reg' -and $i.Raiz -eq 'HKU') {
                        $sid = ([string]$i.Chave).Split('\')[0]
                        if ((Listar-Reg 'HKU' '' -Subchaves) -notcontains $sid) { throw "usuário $sid não está logado" }
                    }
                    Desfazer-Item $i
                    $ok++
                } catch {
                    [void]$falhas.Add($l)
                    if ($Avisos -notcontains $_.Exception.Message) { Avisar $_.Exception.Message }
                }
            }
            if ($falhas.Count) {
                # o que falhou fica guardado, na ordem original, pra tentar de novo
                $f = $falhas.ToArray(); [array]::Reverse($f)
                [IO.File]::WriteAllLines($a.FullName, [string[]]$f, [Text.Encoding]::UTF8)
            } else { Move-Item -LiteralPath $a.FullName -Destination ($a.FullName + '.feito') -Force }
        }
    } finally { if ($montou) { Desmontar-PerfilNovo } }
    $script:Mudancas = $ok
    Falar "  $ok configurações voltaram ao que eram." 'Green'
    if ($Avisos.Count) { Falar '  O que falhou ficou guardado: loga com aquele usuário e roda o Desfazer de novo.' 'Yellow' }
    if ($apps) {
        Falar '  Apps removidos não voltam sozinhos. Se precisar, é só baixar na Microsoft Store:'
        foreach ($x in ($apps | Sort-Object -Unique)) { Falar "    - $x" }
    }
    return $true
}

# ------------------------------------------------------------
#  ATUALIZAÇÃO PELO GITHUB
# ------------------------------------------------------------
# Baixa o script publicado. Devolve $null se não tem nada mais novo, se está
# sem internet ou se o que veio não parece ser o OtimizaPC inteiro.
function Buscar-Atualizacao {
    if (-not $Repositorio) { return $null }
    try {
        if (-not [Net.NetworkInformation.NetworkInterface]::GetIsNetworkAvailable()) { return $null }
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $q = [Net.WebRequest]::Create($UrlNova)
        $q.Timeout = 6000
        $q.UserAgent = 'OtimizaPC'
        if ($q.Proxy) { $q.Proxy.Credentials = [Net.CredentialCache]::DefaultNetworkCredentials }
        $resp = $q.GetResponse()
        try {
            $leitor = New-Object IO.StreamReader($resp.GetResponseStream(), [Text.Encoding]::UTF8)
            $texto = $leitor.ReadToEnd()
        } finally { $resp.Close() }

        $texto = $texto -replace "`r`n", "`n"
        $marca = $texto.LastIndexOf('#==POWER' + 'SHELL==#')   # partido, pra não confundir com o marcador de verdade
        if (-not $texto.StartsWith('@echo off') -or $marca -lt 0 -or -not $texto.TrimEnd().EndsWith('# FIM')) { return $null }
        $v = [regex]::Match($texto, "(?m)^\`$Versao\s*=\s*'(\d+(\.\d+)+)'")
        if (-not $v.Success -or [version]$v.Groups[1].Value -le [version]$Versao) { return $null }
        $erros = $null
        [void][Management.Automation.Language.Parser]::ParseInput($texto.Substring($marca), [ref]$null, [ref]$erros)
        if ($erros) { return $null }
        $n = [regex]::Match($texto, "(?m)^\`$Novidades\s*=\s*'([^'\n]*)'")
        # .bat precisa de quebra de linha do Windows
        return @{ Versao = $v.Groups[1].Value; Novidades = $n.Groups[1].Value; Texto = ($texto -replace "`n", "`r`n") }
    } catch { return $null }
}
# Troca o arquivo e abre a versão nova na mesma janela.
# Devolve o código de saída dela, ou $null se for pra seguir na atual.
function Atualizar([string[]]$Opcoes) {
    if ($env:OTM_ATUALIZOU) { return $null }
    $nova = Buscar-Atualizacao
    if (-not $nova) { return $null }
    if ($Opcoes -notcontains '/atualizar') {
        if ($Opcoes) { Write-Host "Tem versão nova ($($nova.Versao)). Usa /atualizar pra baixar." -ForegroundColor Yellow; return $null }
        Write-Host ''
        Caixa @("TEM VERSÃO NOVA: $Versao  ►  $($nova.Versao)") 'Yellow'
        Write-Host "   $($nova.Novidades)"
        Write-Host ''
        if ((Read-Host '   Atualizar agora? (S/N)') -notmatch '^\s*s') { return $null }
    }
    $utf8 = New-Object Text.UTF8Encoding $false   # sem BOM, senão o cmd se perde
    $destino = $env:OTM_SELF
    try {
        [void](New-Item -ItemType Directory -Path $Pasta -Force)
        Copy-Item -LiteralPath $env:OTM_SELF -Destination (Join-Path $Pasta "OtimizaPC-$Versao-anterior.bat") -Force
        try {
            [IO.File]::WriteAllText("$destino.novo", $nova.Texto, $utf8)
            Move-Item -LiteralPath "$destino.novo" -Destination $destino -Force
        } catch {
            # pendrive travado ou pasta só de leitura: usa uma cópia no próprio PC
            Remove-Item -LiteralPath "$destino.novo" -Force -ErrorAction SilentlyContinue
            $destino = Join-Path $Pasta 'OtimizaPC.bat'
            [IO.File]::WriteAllText($destino, $nova.Texto, $utf8)
            Write-Host "Não deu pra trocar o arquivo original; a versão nova ficou em $destino" -ForegroundColor Yellow
        }
    } catch {
        Write-Host "Não consegui atualizar: $($_.Exception.Message). Seguindo na versão $Versao." -ForegroundColor Yellow
        return $null
    }
    Write-Host "Atualizado pra versão $($nova.Versao)!" -ForegroundColor Green
    $env:OTM_ATUALIZOU = '1'
    return (Abrir-Versao $destino $Opcoes)
}
function Abrir-Versao([string]$Arquivo, [string[]]$Opcoes) {
    $pr = Start-Process -FilePath $env:ComSpec -ArgumentList "/d /c `"`"$Arquivo`" $($Opcoes -join ' ')`"" -NoNewWindow -Wait -PassThru
    return $pr.ExitCode
}

# ------------------------------------------------------------
#  MENU
# ------------------------------------------------------------
function Oferecer-Reinicio {
    Falar ''
    $r = Read-Host 'Precisa reiniciar pra valer tudo. Reiniciar agora? (S/N)'
    if ($r -match '^\s*s') { [void](Rodar 'shutdown.exe' @('/r', '/t', '5')) }
}
function Mostrar-Menu($Pc, [int]$Rec) {
    while ($true) {
        $script:Simular = $false
        Clear-Host
        Mostrar-Logo
        Mostrar-Pc $Pc
        Write-Host ''
        Write-Host '   OTIMIZAR' -ForegroundColor White
        foreach ($o in @(
                @(3, '1', 'PC FRACO', 'brutal: corta tudo que não faz falta'),
                @(2, '2', 'PC MÉDIO', 'razoável: tira o excesso'),
                @(1, '3', 'PC BOM', 'só o básico'))) {
            $sou = $o[0] -eq $Rec
            Write-Host "   $(if ($sou) { '►' } else { ' ' }) " -NoNewline -ForegroundColor Green
            Write-Host "[$($o[1])] " -NoNewline -ForegroundColor Cyan
            Write-Host ('{0,-10}' -f $o[2]) -NoNewline -ForegroundColor $(if ($sou) { 'Green' } else { 'White' })
            Write-Host $o[3] -NoNewline -ForegroundColor Gray
            Write-Host $(if ($sou) { '   ◄ recomendado' } else { '' }) -ForegroundColor Green
        }
        Write-Host ''
        Write-Host '   OUTROS' -ForegroundColor White
        foreach ($o in @(
                @('4', 'Diagnóstico', 'só olha, não mexe'),
                @('5', 'Simular', 'mostra o que o recomendado faria'),
                @('7', 'Programas', 'instala Chrome, LibreOffice e 7-Zip'),
                @('8', 'Limpeza', 'apaga sobras de atualizações, leva de 5 a 30 min'),
                @('6', 'Desfazer', 'usa também antes de trocar pra um perfil mais leve'),
                @('0', 'Sair', ''))) {
            Write-Host "     [$($o[0])] " -NoNewline -ForegroundColor Cyan
            Write-Host ('{0,-13}' -f $o[1]) -NoNewline -ForegroundColor White
            Write-Host $o[2] -ForegroundColor Gray
        }
        Write-Host ''
        $op = (Read-Host '   Escolhe um número, ou só ENTER pro recomendado').Trim()
        $nivel = switch ($op) { '' { $Rec } '1' { 3 } '2' { 2 } '3' { 1 } default { 0 } }
        if ($nivel) {
            Otimizar $nivel $Pc
            Falar ''
            if ((Read-Host 'Instalar também Chrome, LibreOffice e 7-Zip? (S/N)') -match '^\s*s') { Instalar-Programas -Continuar }
            Oferecer-Reinicio
            return
        }
        switch ($op) {
            '4' { Mostrar-Diagnostico $Pc }
            '5' { $script:Simular = $true; Otimizar $Rec $Pc }
            '6' { if (Desfazer-Tudo) { Oferecer-Reinicio; return } }
            '7' { Instalar-Programas }
            '8' { Limpar-AFundo }
            '0' { return }
            default { Write-Host '  Essa opção não existe.' -ForegroundColor Yellow }
        }
        Write-Host ''
        [void](Read-Host 'ENTER pra voltar ao menu')
    }
}

function Iniciar([string]$Argumentos) {
    $f = @($Argumentos.ToLower().Split(' ') | Where-Object { $_ })
    $validos = '/auto', '/fraco', '/medio', '/bom', '/desfazer', '/diagnostico', '/simular', '/reiniciar', '/atualizar', '/instalar', '/limpeza', '/pc'
    $ruins = @($f | Where-Object { $validos -notcontains $_ })
    if ($ruins) { Write-Host "Não conheço: $($ruins -join ' '). Opções: $($validos -join ' ')" -ForegroundColor Red; return 2 }
    $modos = @($f | Where-Object { $_ -notin '/simular', '/reiniciar', '/atualizar', '/instalar' })
    if ($f -contains '/instalar' -and $modos -and $modos[0] -notin '/auto', '/fraco', '/medio', '/bom') { Write-Host "/instalar não combina com $($modos[0])" -ForegroundColor Red; return 2 }
    if ($modos.Count -gt 1) { Write-Host "Escolhe só um: $($modos -join ' ')" -ForegroundColor Red; return 2 }

    if (-not $f) { Preparar-Janela }
    Write-Host ''
    Write-Host '  Procurando atualização...' -ForegroundColor DarkGray
    $cod = Atualizar $f
    if ($null -ne $cod) { return $cod }
    Write-Host '  Analisando o PC...' -ForegroundColor DarkGray
    $pc = Obter-Pc
    if ($pc.Build -lt 10240 -or $pc.Servidor) {
        Write-Host 'Isso aqui é só pra Windows 10 e 11 (não roda em servidor). Nada foi alterado.' -ForegroundColor Red
        if (-not $f) { [void](Read-Host 'ENTER pra sair') }
        return 3
    }
    $rec = Recomendar $pc
    if (-not $f) { Mostrar-Menu $pc $rec; return 0 }

    $script:Simular = $f -contains '/simular'
    $modo = if ($modos) { $modos[0] } elseif ($f -contains '/instalar') { '' } else { '/auto' }
    $mexeu = $true
    switch ($modo) {
        '/auto' { Otimizar $rec $pc }
        '/fraco' { Otimizar 3 $pc }
        '/medio' { Otimizar 2 $pc }
        '/bom' { Otimizar 1 $pc }
        '/desfazer' {
            if ($Simular) { Write-Host '/simular não funciona com /desfazer. Nada foi alterado.' -ForegroundColor Red; return 2 }
            $mexeu = Desfazer-Tudo
        }
        '/diagnostico' { Mostrar-Diagnostico $pc; $mexeu = $false }
        '/limpeza' { Limpar-AFundo }
        '/pc' {
            # dados pra tela inicial da janela
            $mexeu = $false
            $m = Medir
            foreach ($c in $pc.Keys) { Emitir 'I' $c $pc[$c] }
            Emitir 'I' 'RamUsoMB' $m.RamUsoMB
            Emitir 'I' 'Recomendado' $rec
            foreach ($n in 1, 2, 3) { foreach ($t in $Resumo[$n]) { Emitir 'D' $n $t } }
            foreach ($p in $Programas) { Emitir 'A' $p.Id $p.Nome (Testar-Instalado $p.Achar) }
        }
    }
    if ($f -contains '/instalar') { Instalar-Programas -Continuar:([bool]$modos) }
    Emitir 'R' $Mudancas $Avisos.Count
    if ($mexeu -and -not $Simular -and $f -contains '/reiniciar') { [void](Rodar 'shutdown.exe' @('/r', '/t', '30')) }
    return 0
}

try { exit (Iniciar ([string]$env:OTM_ARGS)) }
catch {
    Write-Host "Deu erro: $($_.Exception.Message)" -ForegroundColor Red
    if (-not $env:OTM_ARGS) { [void](Read-Host 'ENTER pra sair') }
    exit 1
}
# FIM
