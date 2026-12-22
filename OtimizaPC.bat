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

$Versao    = '1.10'
$Novidades = 'O diagnóstico descobre qual é a placa de vídeo mesmo quando ela tá sem driver'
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
    if ($Pc.Build -lt 22000) { $d += 'Windows 10 perdeu o suporte em 14/10/2025. Sem o ESU, fica sem correção.' }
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
# Dá nome pra placa pelo código dela (fabricante e modelo), que vem gravado de fábrica
function Nome-Placa([string]$Fab, [string]$Modelo) {
    $marca = @{ '10de' = 'NVIDIA'; '1002' = 'AMD'; '8086' = 'Intel'; '1106' = 'VIA'; '1039' = 'SiS'; '102b' = 'Matrox'; '1a03' = 'ASPEED' }[$Fab]
    $dentro = $false
    foreach ($l in ($ListaPlacas -split '\r?\n')) {
        if ($l.StartsWith('[')) { $dentro = $l -eq "[$Fab]" }
        elseif ($dentro -and $l -match "=.*\b$Modelo\b") { return "$marca $($l.Substring(0, $l.LastIndexOf('=')))" }
    }
    if ($marca) { return "$marca, modelo $($Modelo.ToUpper())" }
    return "Placa de código $("${Fab}:$Modelo".ToUpper())"
}
# Placas de vídeo que o Windows enxerga no barramento mas não usa: sem driver ou desativada
function Obter-PlacasParadas {
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -Filter "PNPDeviceID LIKE 'PCI%'")) {
        # CC_03 é o código de "placa de vídeo"
        if (-not (@($d.HardwareID) + @($d.CompatibleID) -match '[\\&]CC_03')) { continue }
        if ($d.PNPDeviceID -notmatch 'VEN_([0-9A-F]{4})&DEV_([0-9A-F]{4})') { continue }
        $fab = $Matches[1].ToLower(); $modelo = $Matches[2].ToLower()
        # placa antiga aparece duas vezes, uma por saída de vídeo; só a função 0 é a placa
        if ($d.PNPDeviceID -match '&([0-9A-F]{2})[0-9A-F]*$' -and ([Convert]::ToInt32($Matches[1], 16) -band 7)) { continue }
        $sem = $d.ConfigManagerErrorCode -in 1, 28 -or $d.Service -eq 'BasicDisplay'
        if ($sem -or $d.ConfigManagerErrorCode -eq 22) {
            @{ Nome = Nome-Placa $fab $modelo; Codigo = "${fab}:$modelo".ToUpper(); SemDriver = $sem }
        }
    }
}
function Ver-Video {
    $todas = @(Get-CimInstance Win32_VideoController)
    $paradas = @()
    try { $paradas = @(Obter-PlacasParadas) } catch { $null = $_ }
    $basico = 'Microsoft Basic|Vídeo Básico|VGA (padrão|Graphics)'
    # tira as telas de mentira que programa de acesso remoto instala
    $v = @($todas | Where-Object { $_.Name -notmatch 'Remote|Virtual|Mirror|AnyDesk|TeamViewer|Parsec|Citrix|spacedesk|RustDesk|IddCx' })
    if (-not $v) { $v = $todas }
    # achou a placa de verdade: não precisa mostrar o nome genérico do Windows
    if (@($paradas | Where-Object { $_.SemDriver })) { $v = @($v | Where-Object { $_.Name -notmatch $basico }) }
    if (-not $v) {
        if (-not $paradas) { return @{ Valor = 'Nenhuma encontrada'; Estado = 'atencao' } }
        $p = @($paradas | Sort-Object { -not $_.SemDriver })[0]
        $tela = $todas | Where-Object { $_.CurrentHorizontalResolution } | Select-Object -First 1
        $r = @{ Valor = $p.Nome; Estado = 'ok'; Detalhes = @(
                "$(if ($p.SemDriver) { 'SEM DRIVER' } else { 'Desativada' }), código $($p.Codigo)"
                $(if ($tela) { "Tela $($tela.CurrentHorizontalResolution) x $($tela.CurrentVerticalResolution)" })
            )
        }
        return Juntar-Paradas $r @($paradas | Where-Object { $_ -ne $p }) $p
    }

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
    if ($p.Name -match $basico) {
        $r.Estado = 'atencao'; $r.Perde = 10
        $script:DicasPecas += 'A placa de vídeo tá sem driver. Pega no Windows Update ou no site do fabricante.'
    }
    return Juntar-Paradas $r $paradas
}
# Põe no cartão as placas paradas e avisa das que tão sem driver
function Juntar-Paradas($r, $Outras, $Principal) {
    $linhas = @($Outras | Where-Object { $_ } | ForEach-Object { "$(if ($_.SemDriver) { 'Sem driver' } else { 'Desativada' }): $($_.Nome -replace '^(NVIDIA|AMD) (?=GeForce|Quadro|Radeon)')" })
    # no cartão cabem duas linhas: a placa parada vem antes da versão do driver
    $r.Detalhes = @($r.Detalhes[0]) + $linhas + @($r.Detalhes | Select-Object -Skip 1)
    foreach ($x in (@($Principal) + @($Outras) | Where-Object { $_ -and $_.SemDriver })) {
        $r.Estado = 'atencao'; $r.Perde = 10
        $marca = ($x.Nome -split '[ ,]')[0]
        $script:DicasPecas += "$($x.Nome) tá sem driver. $(if ($marca -eq 'Placa') { 'Pesquisa esse código pra achar' } else { "Pega no site da $marca" })."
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

# Código => nome das placas de vídeo, pra quando não tem driver que diga. Gerado pelo placas.py a partir
# do PCI ID Project (https://pci-ids.ucw.cz), (c) Martin Mares e Albert Pool, licença BSD de 3 cláusulas.
$ListaPlacas = @'
[10de]
A10=2236
A100 PCIe 40GB=20b1 20f1
A100 PCIe 80GB=20b5
A100 SXM4 40GB=20b0
A100 SXM4 80GB=20b2
A100-PG506-207=20f0
A100-PG506-217=20f2
A100-SXM-64GB=20b3
A100X=20b8
A10G=2237
A10M=2238
A2 / A16=25b6
A30 PCIe=20b7
A30X=20b9
A40=2235
A800 40GB PCIe=20f6
A800 80GB PCIe=20f5
A800 SXM4 40GB=20bd
A800-SXM4-80GB=20f3
AC AD104 20GB=2785
AX800 Converged Accelerator=20fd
Aladdin TNT2 IGP=00a0
B100=29bc
B200=2901 290a
B300 SXM6 AC=3182
CMP 100-100=15c2
CMP 100-200=1d83 1dc1
CMP 100-210=1d84 1df4
CMP 170HX=2082 20c2
CMP 30HX=2189
CMP 40HX=1f0b
CMP 50HX=1e09
CMP 70HX=248a
CMP 90HX=220d
D14P1-15=0fc4
D14P2-30=11c1
D15M2-10=1283
D17U-20=13c4
D9M-10=0642
DGX Station / PH402 SKU 200=15fa
DRIVE A100 PROD=20bb
DRIVE P2021=29bb
EXK107=0fcb
GB10=2e12
GEN3 ESI=0fcf
GK11x_FPGA=0fa0
GRID A100A=20be
GRID A100B=20bf
GRID IceCube=11af
GRID K1=0ff2
GRID K1 NVS USM=0fe6
GRID K1 Tesla USM=0ff5
GRID K100 vGPU=0fe7
GRID K140Q vGPU=0ff7
GRID K2=11bf
GRID K2 GeForce USM=118b
GRID K2 NVS USM=118c
GRID K2 Tesla USM=11b1
GRID K200 vGPU=118d
GRID K240Q / K260Q vGPU=11b0
GRID K340=0fef
GRID K520=118a
GRID M3-3020=1789
GRID M30=1389
GRID M60 Service Provider=1613
GeForce 205=0a62
GeForce 210=0a23 0a65
GeForce 256 DDR=0101
GeForce 256 SDR=0100
GeForce 305M=0a6e 0a71 0a73
GeForce 310=0a63 0a66
GeForce 310M=0a70 0a72 0a75
GeForce 315=0a22 0a67
GeForce 315M=0a7a
GeForce 405=0a24 0a26 0a27 10c5
GeForce 410M=1054 1055
GeForce 505=0a30 0a7b
GeForce 510=1042
GeForce 605=1048
GeForce 6100=0242
GeForce 6100 nForce 400=03d2
GeForce 6100 nForce 405=03d1
GeForce 6100 nForce 420=03d5
GeForce 610M=0dea 1058 1059 105a
GeForce 610M/710M/810M/820M / GT 620M/625M/630M/720M=1140
GeForce 6150=0240
GeForce 6150 LE=0241
GeForce 6150SE nForce 430=03d0
GeForce 6200=00f3 014f 0221
GeForce 6200 A-LE=0222
GeForce 6200 LE=0163
GeForce 6200 SE TurboCache=0162
GeForce 6200 TurboCache=0161
GeForce 6250=0169
GeForce 6500=0160
GeForce 6600=00f2 0141
GeForce 6600 GT=00f1 0140
GeForce 6600 LE=00f4 0142
GeForce 6600 VE=0143
GeForce 6610 XL=0145
GeForce 6700 XL=0147
GeForce 6800=0041 00c1 0211
GeForce 6800 GS=0047 00c0
GeForce 6800 GS/XT=00f6
GeForce 6800 GT=0045 0215
GeForce 6800 GT/GTO/Ultra=00f9
GeForce 6800 LE=0042 00c2 0212
GeForce 6800 Ultra=0040
GeForce 6800 XE=0043
GeForce 6800 XT=0044 0048 00c3 0218
GeForce 7000M / nForce 610M=0533
GeForce 7025 / nForce 630a=03d6 053e
GeForce 7050 / nForce 610i=07e3
GeForce 7050 / nForce 630i=07e2
GeForce 7050 PV / nForce 630a=053a 053b
GeForce 705M=105b
GeForce 7100 / nForce 620i=07e5
GeForce 7100 / nForce 630i=07e1
GeForce 7100 GS=016a
GeForce 710A=0fec
GeForce 710M=1295
GeForce 7150 / nForce 630i=07e0
GeForce 7150M / nForce 630M=0531
GeForce 7200 GS / 7300 SE=01d3
GeForce 7300 GS=01df
GeForce 7300 GT=0393 0395
GeForce 7300 GT AGP=02e2
GeForce 7300 LE=01d1
GeForce 7350 LE=01d0
GeForce 7500 LE=01dd
GeForce 7550 LE=01d2
GeForce 7600 GS=0392
GeForce 7600 GS AGP=02e1 02e5
GeForce 7600 GT=0391
GeForce 7600 GT AGP=02e0
GeForce 7600 LE=0394
GeForce 7650 GS=038b 0390
GeForce 7800 GS=0093
GeForce 7800 GS AGP=00f5
GeForce 7800 GT=0092
GeForce 7800 GTX=0090 0091
GeForce 7800 SLI=0095
GeForce 7900 GS=0292
GeForce 7900 GS AGP=02e3
GeForce 7900 GT/GTO=0291
GeForce 7900 GTX=0290
GeForce 7900 GX2=0293
GeForce 7950 GT=0295
GeForce 7950 GT AGP=02e4
GeForce 7950 GX2=0294
GeForce 8100 / nForce 720a=084f
GeForce 810M=0fee
GeForce 8200=0849 084b
GeForce 8200M=0840
GeForce 8200M G=0845
GeForce 820M=0fed
GeForce 825M=1296
GeForce 8300=0848
GeForce 8300 GS=0406 0423 06e3
GeForce 830M=1340
GeForce 8400=06e2
GeForce 8400 GS=0404 0422 0424
GeForce 8400 GS Rev. 2=06e4
GeForce 8400 GS Rev. 3=10c3
GeForce 8400 SE=0420
GeForce 8400M G=0428
GeForce 8400M GS=0427
GeForce 8400M GT=0426
GeForce 840M=1341 1393
GeForce 845M=1344 1390 1398
GeForce 8500 GT=0421
GeForce 8600 GS=0403
GeForce 8600 GT=0401 0402
GeForce 8600 GTS=0400
GeForce 8600M GS=0425
GeForce 8600M GT=0407
GeForce 8700M GT=0409
GeForce 8800 GS=0606 060d
GeForce 8800 GT=0602 0611
GeForce 8800 GTS=0192 0193
GeForce 8800 GTS / 8800 GTX=0190
GeForce 8800 GTS 512=0600
GeForce 8800 GTX=0191
GeForce 8800 Ultra=0194
GeForce 8800M GTS=0609
GeForce 8800M GTX=060c
GeForce 9100=0847
GeForce 9100M G=0844 086e
GeForce 910M=129a
GeForce 9200=0846 086d 0871
GeForce 9200M GS=06e8
GeForce 920M=1299
GeForce 920MX=134f
GeForce 9300=0860 0864
GeForce 9300 / ION=0865
GeForce 9300 / nForce 730i=086c
GeForce 9300 GE=06e0
GeForce 9300 GS=06e1
GeForce 9300 GS Rev. 2=10c0
GeForce 9300 SE=06e7
GeForce 9300M G=042e
GeForce 9300M GS=06e5 06e9
GeForce 930M=1346 1349
GeForce 930MX=134e
GeForce 9400=0861 0867 086a 087a
GeForce 9400 GT=042c 0641 065b
GeForce 9400M=0863 0870
GeForce 9400M / ION=0876
GeForce 9400M G=0862 0866
GeForce 940A=137d
GeForce 940M=1347 139c
GeForce 940MX=134b 134d 179c
GeForce 945M=1399
GeForce 945M / 945A=1348
GeForce 9500 GA / 9600 GT / GTS 250=065d
GeForce 9500 GS=0644 0645
GeForce 9500 GT=0640 0643
GeForce 9500M G=064b
GeForce 9500M GS=0405
GeForce 9600 GE=063f
GeForce 9600 GS=0623
GeForce 9600 GSO=0610 0635
GeForce 9600 GSO / 9800 GT=064e
GeForce 9600 GSO 512=0625
GeForce 9600 GT=0622 062d 062e 0630 0637
GeForce 9600 GT / 9800 GT=06ed
GeForce 9600 GT / 9800 GT / GT 240=06ee
GeForce 9600 GT Green Edition=0624
GeForce 9600M GS=0648
GeForce 9600M GT=0647 0649
GeForce 9650M GS=0408
GeForce 9650M GT=064c
GeForce 9700M GT=064a
GeForce 9700M GTS=062a
GeForce 9800 GT=0414 0601 0605 0614 0620
GeForce 9800 GTX / 9800 GTX+=0612
GeForce 9800 GTX+=0613
GeForce 9800 GX2=0604
GeForce 9800 S=062f
GeForce 9800M GS=062b
GeForce 9800M GT=060b
GeForce 9800M GTS=0628 062c
GeForce 9800M GTX=0608 0617
GeForce FX=0300
GeForce FX 5100=0327
GeForce FX 5200=0320 0322 032f
GeForce FX 5200 Ultra=0321
GeForce FX 5200LE=0323
GeForce FX 5500=0326
GeForce FX 5600=0312
GeForce FX 5600 Ultra=0311
GeForce FX 5600XT=0314
GeForce FX 5700=0342
GeForce FX 5700 Ultra=0341
GeForce FX 5700LE=0343
GeForce FX 5700VE=0344
GeForce FX 5800=0302
GeForce FX 5800 Ultra=0301
GeForce FX 5900=0331
GeForce FX 5900 Ultra=0330
GeForce FX 5900XT=0332
GeForce FX 5900ZT=0334
GeForce FX 5950 Ultra=0333
GeForce FX Go5100=032d
GeForce FX Go5200=0329
GeForce FX Go5200 32M/64M=0328
GeForce FX Go5200 64M=0324
GeForce FX Go5250=0325
GeForce FX Go5300 / Go5350=032c
GeForce FX Go5600=031a
GeForce FX Go5650=031b
GeForce FX Go5700=0347 0348
GeForce G 100=06e6
GeForce G 103M=06ef
GeForce G 105M=06ec 06f1 0a68 0a69
GeForce G 110M=0651
GeForce G102M=0872 0873
GeForce G210=065f 0a60
GeForce G210M=0a74
GeForce GT 1010=1d02
GeForce GT 1030=0fc5 1d01
GeForce GT 120=0646
GeForce GT 120 Mac Edition=0655 0656
GeForce GT 120M=0653
GeForce GT 130=0626
GeForce GT 130M=0652
GeForce GT 140=0627
GeForce GT 220=0633 0a20 0ca5
GeForce GT 220/315=0cac
GeForce GT 220M=0654
GeForce GT 230=0621
GeForce GT 230 OEM=0603
GeForce GT 230M=0a28 0a2a
GeForce GT 240=0ca3
GeForce GT 240M=0a34
GeForce GT 320=0ca2
GeForce GT 320M=0a2d
GeForce GT 325M=0a35
GeForce GT 330=0410 0ca0 0ca7
GeForce GT 330 OEM=0418
GeForce GT 330M=0a21 0a29 0a2b
GeForce GT 335M=0caf
GeForce GT 340=0ca4
GeForce GT 415=0a32
GeForce GT 415M=0dee
GeForce GT 420=0de2
GeForce GT 420M=0df1 0df3
GeForce GT 425M=0df0
GeForce GT 430=0de1
GeForce GT 435M=0dd3 0df2
GeForce GT 440=0dc0 0de0
GeForce GT 445M=0dd2
GeForce GT 520=0de4 1040
GeForce GT 520M=0ded 0df7 1050 1052
GeForce GT 520MX=1051
GeForce GT 525M=0dec 0df5
GeForce GT 530=0de5
GeForce GT 540M=0df4
GeForce GT 545=1243
GeForce GT 545 OEM=1241
GeForce GT 550M=0dd6 0df6 1246
GeForce GT 555M=0dcd 0dce 0deb
GeForce GT 555M/635M=1247 1248 124d
GeForce GT 560M=1251
GeForce GT 610=0de7 0f03 104a
GeForce GT 620=0f01
GeForce GT 620 OEM=1049
GeForce GT 620M=0de8
GeForce GT 620M/630M/635M/640M LE=0de9
GeForce GT 625 OEM=104b
GeForce GT 630=0f00
GeForce GT 630 OEM=0fc2
GeForce GT 630 Rev. 2=1284
GeForce GT 635=1280
GeForce GT 635M=0de3
GeForce GT 640=0fc1
GeForce GT 640 OEM=0fc0 124b
GeForce GT 640 Rev. 2=1282
GeForce GT 640M=0fd2
GeForce GT 640M LE=0fce 0fd3
GeForce GT 640M Mac Edition=0fd8
GeForce GT 645 OEM=1207
GeForce GT 645M=0fd9
GeForce GT 650M=0fd1
GeForce GT 650M Mac Edition=0fd5
GeForce GT 705=104c
GeForce GT 710=104d 1281 1289 128b
GeForce GT 720=0fcc 1286 1288
GeForce GT 720M=1298
GeForce GT 730=0f02 0f06 0fc9 1287
GeForce GT 730M=0fe1 1290 1293
GeForce GT 735M=1291
GeForce GT 740=0fc8 11c5 11cb
GeForce GT 740M=0fdf 1292 1294
GeForce GT 745M=0fe2 0fe3
GeForce GT 750M=0fe4
GeForce GT 750M Mac Edition=0fe9
GeForce GT 755M=0fcd
GeForce GT 755M Mac Edition=0fea
GeForce GTS 150M=0632
GeForce GTS 160M=0631
GeForce GTS 240=0607
GeForce GTS 250=0097 0615
GeForce GTS 250M=0ca9
GeForce GTS 260M=0ca8
GeForce GTS 350M=0cb0
GeForce GTS 360M=0cb1
GeForce GTS 450=0dc4
GeForce GTS 450 OEM=0dc5 0dc6
GeForce GTS 450 Rev. 2=1245
GeForce GTS 450 Rev. 3=1249
GeForce GTX 1050=1c81
GeForce GTX 1050 3 GB Max-Q=1c91
GeForce GTX 1050 3GB=1c83
GeForce GTX 1050 Mobile=1c22 1c62 1c8d 1c92 1ccd
GeForce GTX 1050 Ti=1c82
GeForce GTX 1050 Ti Max-Q=1c8f
GeForce GTX 1050 Ti Mobile=1c21 1c61 1c8c 1ccc
GeForce GTX 1060 3GB=1b84 1c02
GeForce GTX 1060 5GB=1c04
GeForce GTX 1060 6GB=1b83 1c03
GeForce GTX 1060 6GB Rev. 2=1c06
GeForce GTX 1060 Mobile=1c20
GeForce GTX 1060 Mobile 6GB=1c60
GeForce GTX 1060 Mobile Rev. 2=1c23
GeForce GTX 1070=1b81
GeForce GTX 1070 Engineering Sample=1bad
GeForce GTX 1070 Mobile=1ba1 1ba2 1be1
GeForce GTX 1070 Ti=1b82
GeForce GTX 1080=1b80
GeForce GTX 1080 Mobile=1ba0 1be0
GeForce GTX 1080 Ti=1b06
GeForce GTX 1080 Ti 10GB=1b01
GeForce GTX 1630=1f83
GeForce GTX 1650=1f0a 1f82 2188
GeForce GTX 1650 Mobile=1f92 1f94
GeForce GTX 1650 Mobile / Max-Q=1f91 1f96 1f99 1f9d
GeForce GTX 1650 Mobile Refresh=1fd9 1fdd
GeForce GTX 1650 SUPER=2187
GeForce GTX 1650 Ti Mobile=1f95 2192
GeForce GTX 1660=2184
GeForce GTX 1660 SUPER=1f09 21c4
GeForce GTX 1660 Ti=2182
GeForce GTX 1660 Ti Mobile=2191 21d1
GeForce GTX 2080 Engineering Sample=1eae
GeForce GTX 260=05e2 05ea 05f2
GeForce GTX 260M=0618
GeForce GTX 275=05e6
GeForce GTX 280=05e1 05f1
GeForce GTX 280M=060a
GeForce GTX 285=05e3
GeForce GTX 285M=060f
GeForce GTX 295=05e0 05eb
GeForce GTX 460=0e22
GeForce GTX 460 OEM=0e24
GeForce GTX 460 SE=0e23
GeForce GTX 460 SE v2=1203
GeForce GTX 460 v2=1205
GeForce GTX 460M=0dd1
GeForce GTX 465=06c4
GeForce GTX 470=06cd
GeForce GTX 470M=0e30
GeForce GTX 480=06c0 06cb
GeForce GTX 480M=06ca
GeForce GTX 485M=0e31
GeForce GTX 550 Ti=1244
GeForce GTX 555=1206
GeForce GTX 560=1201
GeForce GTX 560 OEM=1084
GeForce GTX 560 SE=1208
GeForce GTX 560 Ti=1200
GeForce GTX 560 Ti 448 Cores=1087
GeForce GTX 560 Ti OEM=1082 1202
GeForce GTX 570=1081
GeForce GTX 570 Rev. 2=1086
GeForce GTX 570M=1210
GeForce GTX 580=1080 108b
GeForce GTX 580 Rev. 2=1089
GeForce GTX 580M=1211
GeForce GTX 590=1088
GeForce GTX 645 OEM=11c4
GeForce GTX 650=0fc6
GeForce GTX 650 OEM=11c8
GeForce GTX 650 Ti=11c6
GeForce GTX 650 Ti Boost=11c2
GeForce GTX 650 Ti OEM=11c3
GeForce GTX 660=11c0
GeForce GTX 660 OEM=1185
GeForce GTX 660 Rev. 2=1195
GeForce GTX 660 Ti=1183 1186
GeForce GTX 660M=0fd4
GeForce GTX 660M Mac Edition=0fe0
GeForce GTX 670=1189
GeForce GTX 670M=1213
GeForce GTX 670MX=11a1
GeForce GTX 675M=1212
GeForce GTX 675MX=11a7
GeForce GTX 675MX Mac Edition=11a2
GeForce GTX 680=1180
GeForce GTX 680M=11a0
GeForce GTX 680MX=11a3
GeForce GTX 690=1188
GeForce GTX 745=1382
GeForce GTX 750=1381
GeForce GTX 750 Ti=11c7 1380 139d
GeForce GTX 750 v2=1407
GeForce GTX 760=1187
GeForce GTX 760 OEM=118e
GeForce GTX 760 Rev. 2=1191
GeForce GTX 760 Ti=1182
GeForce GTX 760 Ti OEM=1193
GeForce GTX 760M=11e3
GeForce GTX 765M=11e1 11e2
GeForce GTX 770=1184
GeForce GTX 770M=11e0
GeForce GTX 775M Mac Edition=119d
GeForce GTX 780=1004
GeForce GTX 780 Rev. 2=1007
GeForce GTX 780 Ti=100a
GeForce GTX 780 Ti 6GB=1008
GeForce GTX 780M=119f
GeForce GTX 780M Mac Edition=119e
GeForce GTX 850M=1391
GeForce GTX 860M=119a 1392
GeForce GTX 870M=1199 11a9
GeForce GTX 880M=1198
GeForce GTX 950=1402
GeForce GTX 950M=139a
GeForce GTX 960=1401
GeForce GTX 960 FAKE=1404
GeForce GTX 960 OEM=1406
GeForce GTX 960 OEM / 970M=13d8
GeForce GTX 960M=139b
GeForce GTX 965M=13d9 1427 1619 1667
GeForce GTX 970=13c2
GeForce GTX 970M=1618
GeForce GTX 980=13c0
GeForce GTX 980 Engineering Sample=13e7
GeForce GTX 980 Mobile=13da 161a
GeForce GTX 980 Ti=17c8
GeForce GTX 980M=13d7 1617
GeForce GTX TITAN=1005
GeForce GTX TITAN Black=100c
GeForce GTX TITAN X=17c2
GeForce GTX TITAN Z=1001
GeForce GTX Titan LE=1003
GeForce Go 6100=0247
GeForce Go 6150=0244
GeForce Go 6200=0164 0167
GeForce Go 6400=0166 0168
GeForce Go 6600=0144 0148
GeForce Go 6600 GT=0149
GeForce Go 6800=00c8
GeForce Go 6800 Ultra=00c9
GeForce Go 7200=01d6
GeForce Go 7400=01d8
GeForce Go 7450=01d9
GeForce Go 7600=0398
GeForce Go 7600 GT=0399
GeForce Go 7700=0397
GeForce Go 7800=0098
GeForce Go 7800 GTX=0099
GeForce Go 7900 GS=0298
GeForce Go 7900 GTX=0299
GeForce Go 7900 SE=039b
GeForce Go 7950 GTX=0297
GeForce Go6200 TE / 6600 TE=0146
GeForce K340 USM=0fe5
GeForce MX110=174e
GeForce MX130=174d
GeForce MX150=1c90 1d10 1d12
GeForce MX230=1d11
GeForce MX250=1d13 1d52
GeForce MX330=1d16 1d56
GeForce MX350=1c94 1c96
GeForce MX450=1f97 1f98 1f9c
GeForce MX550=1f9f 1fa0
GeForce MX570=25a6 25a7
GeForce MX570 A=25aa
GeForce PCX 4300=00ff
GeForce PCX 5750=00fa
GeForce PCX 5900=00fb
GeForce RTX 2050=25a9 25ad 25ed
GeForce RTX 2060=1e89
GeForce RTX 2060 12GB=1f03
GeForce RTX 2060 Max-Q=1f12
GeForce RTX 2060 Mobile=1f11 1f15 1f51 1f55
GeForce RTX 2060 Rev. A=1f08
GeForce RTX 2060 SUPER=1f06 1f42 1f47
GeForce RTX 2070=1f02
GeForce RTX 2070 Mobile=1f10 1f54
GeForce RTX 2070 Mobile / Max-Q=1f50
GeForce RTX 2070 Mobile / Max-Q Refresh=1f14
GeForce RTX 2070 Rev. A=1f07
GeForce RTX 2070 SUPER=1e84 1ec2 1ec7
GeForce RTX 2070 SUPER Mobile / Max-Q=1e91 1ed1
GeForce RTX 2080=1e82
GeForce RTX 2080 Mobile=1e90 1ed0
GeForce RTX 2080 Rev. A=1e87
GeForce RTX 2080 SUPER=1e81
GeForce RTX 2080 SUPER Mobile / Max-Q=1e93 1ed3
GeForce RTX 2080 Ti=1e04
GeForce RTX 2080 Ti 12GB=1e03
GeForce RTX 2080 Ti 12GB Engineering Sample=1e2e
GeForce RTX 2080 Ti Engineering Sample=1e2d
GeForce RTX 2080 Ti Rev. A=1e07
GeForce RTX 3050 4GB=2583
GeForce RTX 3050 4GB Laptop GPU=25ab
GeForce RTX 3050 6GB=2584
GeForce RTX 3050 6GB Laptop GPU=25ac 25ec
GeForce RTX 3050 8GB=2582
GeForce RTX 3050 A Laptop GPU=2822 28a3 28e3
GeForce RTX 3050 Engineering Sample=25af
GeForce RTX 3050 Mobile=25a2 25a5 25e2 25e5
GeForce RTX 3050 OEM=2508
GeForce RTX 3050 Ti Mobile=25a0 25e0
GeForce RTX 3050 Ti Mobile / Max-Q=2523 2563
GeForce RTX 3060=2487 2501 2503 2544
GeForce RTX 3060 12GB Rev. 2=2509
GeForce RTX 3060 8GB=24c7
GeForce RTX 3060 Engineering Sample=24ad 252f
GeForce RTX 3060 Laptop GPU=2521 2561
GeForce RTX 3060 Lite Hash Rate=2504
GeForce RTX 3060 Mobile / Max-Q=2520 2560
GeForce RTX 3060 Ti=2414 2486 248e
GeForce RTX 3060 Ti GDDR6X=24c9
GeForce RTX 3060 Ti Lite Hash Rate=2489
GeForce RTX 3070=2484 248d
GeForce RTX 3070 Engineering Sample=24af 24bf
GeForce RTX 3070 GDDR6X=24c8
GeForce RTX 3070 Lite Hash Rate=2488
GeForce RTX 3070 Mobile / Max-Q=249d 24dd
GeForce RTX 3070 Ti=2207 2482 248c
GeForce RTX 3080=2206
GeForce RTX 3080 11GB / 12GB Engineering Sample=222f
GeForce RTX 3080 12GB=220a
GeForce RTX 3080 Lite Hash Rate=2216
GeForce RTX 3080 Mobile / Max-Q 8GB/16GB=249c 24dc
GeForce RTX 3080 Ti=2208
GeForce RTX 3080 Ti 20GB=2205
GeForce RTX 3080 Ti Laptop GPU=2460
GeForce RTX 3080 Ti Mobile=2420
GeForce RTX 3090=2204
GeForce RTX 3090 Engineering Sample=222b
GeForce RTX 3090 Ti=2203
GeForce RTX 30x0 Engineering Sample=24ac
GeForce RTX 4050 Max-Q / Mobile=28a1 28e1
GeForce RTX 4060=2808 2882
GeForce RTX 4060 Max-Q / Mobile=28a0 28e0
GeForce RTX 4060 Ti=2788 2803
GeForce RTX 4060 Ti 16GB=2805
GeForce RTX 4070=2709 2786
GeForce RTX 4070 Max-Q / Mobile=2820 2860
GeForce RTX 4070 SUPER=2783
GeForce RTX 4070 Ti=2782
GeForce RTX 4070 Ti SUPER=2689 2705
GeForce RTX 4080=2687 2704
GeForce RTX 4080 Max-Q / Mobile=27a0 27e0
GeForce RTX 4080 SUPER=2702 2703
GeForce RTX 4090=2684
GeForce RTX 4090 D=2685
GeForce RTX 4090 Laptop GPU=2717 2757
GeForce RTX 4090 Ti=2682
GeForce RTX 5050=2d83
GeForce RTX 5050 Max-Q / Mobile=2d98 2dd8
GeForce RTX 5060=2d05 2f06
GeForce RTX 5060 Max-Q / Mobile=2d19 2d59
GeForce RTX 5060 Ti=2d04
GeForce RTX 5070=2c09 2f04
GeForce RTX 5070 Max-Q / Mobile=2d18 2d58
GeForce RTX 5070 SUPER=2f02
GeForce RTX 5070 Ti=2c05
GeForce RTX 5070 Ti Mobile=2f18 2f58
GeForce RTX 5080=2c02
GeForce RTX 5080 Max-Q / Mobile=2c19 2c59
GeForce RTX 5090=2b85
GeForce RTX 5090 D=2b87
GeForce RTX 5090 D V2=2b8c
GeForce RTX 5090 Max-Q / Mobile=2c18 2c58
GeForce2 GTS/Pro=0150
GeForce2 Go=0112
GeForce2 MX/MX 400=0110
GeForce2 MX200=0111
GeForce2 Ti=0151
GeForce2 Ultra=0152
GeForce3=0200
GeForce3 Ti 200=0201
GeForce3 Ti 500=0202
GeForce4 420 Go=0175
GeForce4 420 Go 32M=0176
GeForce4 440 Go=0174
GeForce4 440 Go 64M=0179
GeForce4 448 Go=0186 018d
GeForce4 460 Go=0177
GeForce4 488 Go=0187
GeForce4 MX=0184
GeForce4 MX 4000=0185
GeForce4 MX 420=0172
GeForce4 MX 420 AGP 8x=0183
GeForce4 MX 440=0171
GeForce4 MX 440 AGP 8x=0181
GeForce4 MX 440-SE=0173
GeForce4 MX 440SE AGP 8x=0182
GeForce4 MX 460=0170
GeForce4 MX IGP=01f0
GeForce4 MX with AGP8X (Mac)=0189
GeForce4 Ti=0252
GeForce4 Ti 4200=0253
GeForce4 Ti 4200 AGP 8x=0281
GeForce4 Ti 4200 Go AGP 8x=0286
GeForce4 Ti 4400=0251
GeForce4 Ti 4600=0250
GeForce4 Ti 4800=0280
GeForce4 Ti 4800 SE=0282
Geforce RTX 3050=2507
Geforce RTX 3070 Ti Laptop GPU=24a0 24e0
Graphics Device ES-A=13e4
H100=2336
H100 96GB=233d
H100 CNX=2313
H100 GH3=237e
H100 PCIe=2331
H100 SXM5 64GB=2337
H100 SXM5 80GB=2330
H100 SXM5 94GB=2339
H100 SXM5 96GB=2338
H100L 94GB=2321
H20=2329
H20 HBM3e=232c
H20 NVL16=230c 230e
H200 NVL=233b
H200 SXM 141GB=2335
H20B=2328
H800=2324
H800 PCIe=2322
H800L 94GB=233a
HGX B200 168GB=2909
HGX GB200=2941
HICx16 + Graphics=06ff
INT SKU=20fe
ION=0874 087d 0a64 0a6f
ION 2=0a76
ION LE=087e 087f
Initial Dev ID B=24c0
Initial DevID=20c0
JMJWOA-Generic-GPU=2e02 2e2a
Jetson AGX Thor=2b00
L16=27b7
L2=27b6
L20=26b7 26ba
L30=26bb
L4=27b8
L40=26b5
L40 CNX=26f5
L40G=26b8
L40S=26b9
N13P-GS-W=0fd6
N14P-GS=0fe8
NB1G=0fd0
NB1Q=0ff0 11ff
NV1 Series=0009
NVS 1000=0ff1
NVS 2100M=0a6a
NVS 300=10d8
NVS 310=107d
NVS 3100M=0a6c
NVS 315=107c
NVS 4200M=1056
NVS 510=0ffd
NVS 5100M=0a2c
NVS 5200M=0dfc
NVS 5400M=0def
NVS 810=13b9
P102-100=1b07
P104-100=1b87
P104-101=1bc7
P106-090=1c09
P106-100=1c07
P106M=1c36
PG137=26af
PG160 SKU18=2186
PG189 SKU600=1eba
PG506-232=20b6
Q12U-1=130b
Quadro=0103
Quadro 1000M=0dfa
Quadro 2000=0dd8
Quadro 2000M=0dda
Quadro 3000M=0e3a
Quadro 400=0a38
Quadro 4000=06dd
Quadro 4000M=0e3b
Quadro 410=0fff
Quadro 4100=11bb
Quadro 5000=06d9
Quadro 5000M=06da
Quadro 500M=0df9
Quadro 5010M=109a
Quadro 600=0df8
Quadro 6000=06d8 06dc
Quadro 7000=109b
Quadro CX=05f9
Quadro DCC=0203
Quadro FX 1000=0309
Quadro FX 1100=034e
Quadro FX 1300=00fe
Quadro FX 1400=00ce
Quadro FX 1500=029e
Quadro FX 1500M=029b
Quadro FX 1600M=040d
Quadro FX 1700=040f
Quadro FX 1700M=065a
Quadro FX 1800=0638
Quadro FX 1800M=0cbc
Quadro FX 2000=0308
Quadro FX 2500M=029a
Quadro FX 2700M=063a
Quadro FX 2800M=061d
Quadro FX 3000=0338
Quadro FX 330/GeForce PCX 5300=00fc
Quadro FX 3400/4400=00f8
Quadro FX 3450/4000 SDI=00cd
Quadro FX 350=01de
Quadro FX 3500=029d
Quadro FX 350M=01dc
Quadro FX 3600M=061c
Quadro FX 360M=042d
Quadro FX 370=040a
Quadro FX 370 LP=06f9
Quadro FX 3700=061a
Quadro FX 3700M=061e
Quadro FX 370M=06fb
Quadro FX 380=0658
Quadro FX 380 LP=0a78
Quadro FX 3800=05ff
Quadro FX 3800M=061f
Quadro FX 380M=0a7c
Quadro FX 4000=004e
Quadro FX 4500=009d
Quadro FX 4500 X2=029f
Quadro FX 4600=019e
Quadro FX 4700 X2=0619
Quadro FX 4800=05fe
Quadro FX 500/600 PCI=032b
Quadro FX 540=014e
Quadro FX 550=014d
Quadro FX 5500=029c
Quadro FX 550M=039c
Quadro FX 560=039e
Quadro FX 5600=019d
Quadro FX 570=040e
Quadro FX 570M=040c
Quadro FX 580=0659
Quadro FX 5800=05fd
Quadro FX 700=033f
Quadro FX 770M=065c
Quadro FX 880M=0a3c
Quadro FX Go1000=034c
Quadro FX Go1400=00cc
Quadro FX Go700=031c
Quadro GP100=15f0
Quadro GV100=1dba
Quadro K1000M=0ffc
Quadro K1100M=0ff6
Quadro K1200=13bc
Quadro K2000=0ffe
Quadro K2000D=0ff9
Quadro K2000M=0ffb
Quadro K2100M=11fc
Quadro K2200=13ba
Quadro K2200M=13b3
Quadro K3000M=11be
Quadro K3100M=11b6
Quadro K4000=11fa
Quadro K4000M=11bd
Quadro K4100M=11b7
Quadro K420=0ff3
Quadro K4200=11b4
Quadro K5000=11ba
Quadro K5000M=11bc
Quadro K500M=0ff8
Quadro K5100M=11a8 11b8
Quadro K510M=12ba
Quadro K5200=103c
Quadro K600=0ffa
Quadro K6000=103a
Quadro K610M=12b9
Quadro K620=13bb
Quadro K620M / Quadro M500M=137a
Quadro M1000M=13b1
Quadro M1200 Mobile=13b6
Quadro M2000=1430
Quadro M2000M=13b0
Quadro M2200 Mobile=1436 1676
Quadro M3000M=13fa
Quadro M4000=13f1
Quadro M4000M=13f9
Quadro M5000=13f0
Quadro M5000M / M5000 SE=13f8
Quadro M520 Mobile=137b
Quadro M5500=13fb
Quadro M6000=17f0
Quadro M6000 24GB=17f1
Quadro M600M=13b2
Quadro M620 Mobile=13b4
Quadro NVS=017a
Quadro NVS 110M=01da
Quadro NVS 110M/GeForce Go 7300=01d7
Quadro NVS 120M=01db
Quadro NVS 130M=042a
Quadro NVS 135M=042b
Quadro NVS 140M=0429
Quadro NVS 150M=06ea
Quadro NVS 160M=06eb
Quadro NVS 210S/GeForce 6150LE=0245
Quadro NVS 280 PCI=032a
Quadro NVS 280 SD=018a
Quadro NVS 285=0165
Quadro NVS 290=042f
Quadro NVS 295=06fd
Quadro NVS 300M=039a
Quadro NVS 320M=040b
Quadro NVS 420=06f8
Quadro NVS 4200M=1057
Quadro NVS 440=014a
Quadro NVS 450=06fa
Quadro NVS 50 PCI=018c
Quadro P1000=1cb1 1cfb
Quadro P1000 Mobile=1cbb
Quadro P2000=1c30 1cfa
Quadro P2000 Mobile=1cba
Quadro P2000 Mobile / DRIVE PX 2 AutoChauffeur=1c35
Quadro P2200=1c31
Quadro P3000 Mobile=1bb8
Quadro P3200 Mobile=1bbb
Quadro P400=1cb3
Quadro P4000=1bb1
Quadro P4000 Mobile=1bb7
Quadro P4200 Mobile=1bb9
Quadro P500 Mobile=1d33
Quadro P5000=1bb0
Quadro P5000 Mobile=1bb6
Quadro P520=1d34
Quadro P5200 Mobile=1bb5
Quadro P600=1cb2
Quadro P600 Mobile=1cbc
Quadro P6000=1b30
Quadro P620=1cb6 1cbd
Quadro PCI-E Series=00fd
Quadro Plex 2200 D2=05ed
Quadro Plex 2200 S4=05f8
Quadro RTX 3000 Mobile / Max-Q=1f36
Quadro RTX 3000 Mobile Refresh=1f76
Quadro RTX 4000=1eb1
Quadro RTX 4000 Mobile / Max-Q=1eb6
Quadro RTX 5000=1eb0
Quadro RTX 5000 Mobile / Max-Q=1eb5
Quadro RTX 5000 Mobile Refresh=1ef5
Quadro RTX 6000=1e36
Quadro RTX 6000/8000=1e30 1e78
Quadro T1000 Mobile=1fb0 1fb9 1ff9
Quadro T2000 Mobile / Max-Q=1fb8
Quadro T400 Mobile=1fb2
Quadro T500 Mobile=1fbb
Quadro VX 200=061b
Quadro2 MXR/EX/Go=0113
Quadro2 Pro=0153
Quadro4 380 XGL=018b
Quadro4 500 GoGL=017c
Quadro4 550 XGL=0178 017b
Quadro4 580 XGL=0188
Quadro4 700 XGL=025b
Quadro4 750 XGL=0259
Quadro4 780 XGL=0289
Quadro4 900 XGL=0258
Quadro4 980 XGL=0288
Quadro4 Go700=028c
RTX 1000 Ada Generation Laptop GPU=28b9
RTX 2000 / 2000E Ada Generation=28b0
RTX 2000 Ada Generation Embedded GPU=28f8
RTX 2000 Ada Generation Laptop GPU=28b8
RTX 3000 Ada Generation Embedded GPU=2878
RTX 3000 Ada Generation Laptop GPU=2838
RTX 3500 Ada Generation Embedded GPU=27fb
RTX 3500 Ada Generation Laptop GPU=27bb
RTX 4000 Ada Generation=27b2
RTX 4000 Ada Generation Embedded GPU=27fa
RTX 4000 Ada Generation Laptop GPU=27ba
RTX 4000 SFF Ada Generation=27b0
RTX 4500 Ada Generation=27b1
RTX 500 Ada Generation Laptop GPU=28ba 28bb
RTX 5000 Ada Generation=26b2
RTX 5000 Ada Generation Embedded GPU=2770
RTX 5000 Ada Generation Laptop GPU=2730
RTX 5880 Ada Generation=26b3
RTX 6000 Ada Generation=26b1
RTX 6000D=2bb9
RTX A1000=25b0
RTX A1000 6GB Laptop GPU=25bc
RTX A1000 Embedded GPU=25f9
RTX A1000 Laptop GPU=25b9
RTX A2000=2531
RTX A2000 12GB=2571
RTX A2000 8GB Laptop GPU=25ba
RTX A2000 Embedded GPU=25fa
RTX A2000 Mobile=25b8
RTX A3000 12GB Laptop GPU=24b9
RTX A3000 Laptop GPU=24bb
RTX A3000 Mobile=24b8
RTX A4 Mobile=25b5
RTX A400=25b2
RTX A4000=24b0
RTX A4000 Mobile=24b7
RTX A4000H=24b1
RTX A4500=2232
RTX A4500 Embedded GPU=24fa
RTX A4500 Laptop GPU=24ba
RTX A500 Embedded GPU=25fb
RTX A500 Laptop GPU=25bb 25bd
RTX A5000=2231
RTX A5000 Mobile=24b6
RTX A5500=2233
RTX A5500 Laptop GPU=2438
RTX A6000=2230
RTX PRO 1000 Blackwell Generation Laptop GPU=2db8
RTX PRO 2000 Blackwell=2d30
RTX PRO 2000 Blackwell Embedded GPU=2d79
RTX PRO 2000 Blackwell Generation Laptop GPU=2d39
RTX PRO 3000 Blackwell Generation Laptop GPU=2f38
RTX PRO 4000 Blackwell=2c34
RTX PRO 4000 Blackwell Embedded GPU=2c79
RTX PRO 4000 Blackwell Generation Laptop GPU=2c39
RTX PRO 4000 Blackwell SFF Edition=2c33
RTX PRO 4500 Blackwell=2c31
RTX PRO 4500 Blackwell Server Edition=2c3a
RTX PRO 500 Blackwell Embedded GPU=2df9
RTX PRO 500 Blackwell Generation Laptop GPU=2db9
RTX PRO 5000 Blackwell / RTX PRO 5000 72GB Blackwell=2bb3
RTX PRO 5000 Blackwell Embedded GPU=2c77
RTX PRO 5000 Blackwell Generation Laptop GPU=2c38
RTX PRO 5500 Blackwell Workstation Edition=2bbd
RTX PRO 6000 Blackwell Max-Q Workstation Edition=2bb4
RTX PRO 6000 Blackwell Server Edition=2bb5
RTX PRO 6000 Blackwell Workstation Edition=2bb1
RTX PRO 6000D Blackwell Max-Q Workstation Edition=2bbc
RTX PRO 6000D Blackwell Workstation Edition=2bb2
RTX Spark N1X (5120-core Blackwell RTX GPU)=2e06
RTX Spark N1X (6144-core Blackwell RTX GPU)=2e03 2e13
RTX TITAN Ada=2681
Reserved Dev ID A=2480 2900 2980 3180
Reserved Dev ID B=2940 29c0 31c0
Riva 128=0018
Riva 128ZX=0019
Riva TNT=0020
Riva TNT2 / TNT2 Pro=0028
Riva TNT2 Model 64 / Model 64 Pro=002d
Riva TNT2 Ultra=0029
STG2000X-B Series=0008
Skinny Joe=237f
T1000 8GB=1ff0
T1200 Laptop GPU=1fbc
T400 4GB / T400E=1ff2
T4G=1eb4
T550 Laptop GPU=1fb7
T600=1fb1
T600 Laptop GPU=1fb6
T600 Mobile=1fba
TITAN RTX=1e02
TITAN V=1d81
TITAN X Pascal=1b00
TITAN Xp=1b02
TS4 / B100=2920
Tegra RP iGPU=3400
Tegra on x86 (PEATRANS)=0fa7
Tesla C1060 / M1060=05e7
Tesla C2050 / C2070=06d1
Tesla C2050 / C2075=1096
Tesla C2090=108e
Tesla C870=0197
Tesla GV100 DGX1-V=1dbd
Tesla GV100 SXM2-16GB SKU 890=1db0
Tesla K10=118f
Tesla K20=101f
Tesla K20X=101e 1020
Tesla K20Xm=1021
Tesla K20c=1022
Tesla K20m=1028
Tesla K20s=1026
Tesla K40c=1024
Tesla K40d=102e
Tesla K40m=1023
Tesla K40s=1029
Tesla K40st=1027
Tesla K40t=102a
Tesla K8=1194
Tesla K80=102d
Tesla M10=13bd
Tesla M2070=06d2
Tesla M2070-Q=06df
Tesla M2075=1094
Tesla M2090=1091
Tesla M4=1431
Tesla M40=17fd
Tesla M6=13f3
Tesla M60=13f2
Tesla P10=1b39
Tesla P100 PCIe 12GB=15f7
Tesla P100 PCIe 16GB=15f8
Tesla P100 SXM2 16GB=15f9
Tesla P100-DGXS-16GB=15fc
Tesla P4=1bb3
Tesla P40=1b38
Tesla P6=1bb4
Tesla PG500-216=1df0
Tesla PG503-216=1df2
Tesla Stella SXM=103f
Tesla Stella Solo=102f
Tesla T10=1e35
Tesla T10 16GB / GRID RTX T10-2/T10-4/T10-8=1e37
Tesla T20 Processor=06de
Tesla T4=1eb8
Tesla T40 24GB=1e38
Tesla V100 DGXS 16GB=1db2
Tesla V100 DGXS 32GB=1db7
Tesla V100 FHHL 16GB=1db3
Tesla V100 PCIe 16GB=1db4
Tesla V100 PCIe 32GB=1db6
Tesla V100 SXM2 16GB=1db1 1df5
Tesla V100 SXM2 32GB=1db5
Tesla V100 SXM3 32GB=1db8
Tesla V100S PCIe 32GB=1df6
Vanta LT / Vanta / Vanta-16=002c
XGPU=02a0
nForce 730a=084a
nForce 750a SLI=084d
nForce 760i SLI=0868
nForce 780a/980a SLI=084c
[1002]
3D Rage I/II=4754
3D Rage II+ DVD=4755
3D Rage IIC AGP=4757
3D Rage IIC PCI=4756 4759
3D Rage LT PRO AGP=4c42
3D Rage LT PRO PCI=4c50
3D Rage PRO AGP 1X=4744
3D Rage PRO AGP 2X=4742
ATI FirePro (FireGL) Graphics Adapter=68e9
All-In-Wonder Radeon 8500 DV=4242
FireGL 8800=5148
FireGL T2=4154 4157
FireGL V3100=5b64
FireGL V3200=3e54
FireGL V3300=7152
FireGL V3350=7153
FireGL V3400=71d2
FireGL V3600=958d
FireGL V5000=5e48
FireGL V5100=5551
FireGL V5600=958c
FireGL V7100=5550
FireGL V7200=5d50
FireGL V7200 / Barco MXTR-5100=7104
FireGL V7300=710e
FireGL V7350=710f 724e
FireGL V7600=940f
FireGL V7700=9511
FireGL V8600=940b
FireGL V8650=940a
FireGL X1=4e47
FireGL X2 AGP Pro=4e4b
FireGL X3-256=4a4d
FireGL Z1=4147
FireMV 2200=5b65
FireMV 2200 PCI=5965
FireMV 2250=719b
FireMV 2400=3151 3155
FirePro 2260=95cf
FirePro 2270=68f2
FirePro 2450=95cd
FirePro 2460=68f1
FirePro A300=9905
FirePro A320=9906
FirePro M4000=682d
FirePro M6100=6640
FirePro M7740=94a3
FirePro M7750=946a
FirePro RG220=9557
FirePro S7150=6929
FirePro S7150V=692f
FirePro Series=678a
FirePro Series Graphics Adapter=6784 6788
FirePro V3700=95cc
FirePro V3750=949f
FirePro V3800=68c9
FirePro V3900=674a
FirePro V4800=68c8
FirePro V4900=6749
FirePro V5700=949e
FirePro V5800=68a9
FirePro V5900=6707
FirePro V7750=949c
FirePro V7760=9446
FirePro V7800=6889
FirePro V7900=6704
FirePro V8700=9456
FirePro V8750=9444
FirePro V8800=6888
FirePro V9800=688a
FirePro W2100=6608
FirePro W2100 / Barco MXRT 2600=6609
FirePro W4100=682c
FirePro W5000=6809
FirePro W5100=6649
FirePro W5100 / Barco MXRT-5600=664d
FirePro W600=6828
FirePro W7000=6808
FirePro W7100=692b
FirePro W7100 / Barco MXRT-7600=693b
FirePro W8100=67a1
FirePro W9000=6780
FirePro W9100=67a0
Instinct MI100=738c 738e
Instinct MI210=740f
Instinct MI25 MxGPU/MI25x2 MxGPU/V340 MxGPU/V340L MxGPU=686c
Instinct MI25/MI25x2/V340/V320=6860
Instinct MI250X=7408
Instinct MI250X/MI250=740c
Instinct MI300A=74a0
Instinct MI300X=74a1
Instinct MI300X HF=74a9 74bd
Instinct MI300X VF=74b5
Instinct MI308X=74a2
Instinct MI325X=74a5
Instinct MI325X VF=74b9
Instinct MI350P=75a8
Instinct MI350X=75a0
Instinct MI355X=75a3
Mobility FireGL 7800=4c58
Mobility FireGL 9000/Radeon 9000=4c66
Mobility FireGL T2=4e54
Mobility FireGL V3100=5464
Mobility FireGL V3200=3154
Mobility FireGL V5000=564b
Mobility FireGL V5100=5d49
Mobility FireGL V5200=71c4
Mobility FireGL V5250=71d4
Mobility FireGL V5700=9595
Mobility FireGL V5725=9489
Mobility Radeon 7000 IGP=4437
Mobility Radeon 7500=4c57
Mobility Radeon 9000 IGP=7835
Mobility Radeon 9100 IGP=5835
Mobility Radeon 9200 AGP=5c61 5c63
Mobility Radeon 9500/9700 SE=4e52
Mobility Radeon 9550=4e56
Mobility Radeon 9600 (PRO) / 9700=4e50
Mobility Radeon 9800=4a4e
Mobility Radeon HD 2300=7210
Mobility Radeon HD 2400=94c9
Mobility Radeon HD 2400 XT=94c8
Mobility Radeon HD 2600=9581
Mobility Radeon HD 2600 XT=958b
Mobility Radeon HD 2600 XT/2700=9583
Mobility Radeon HD 3100=9613
Mobility Radeon HD 3200=9612
Mobility Radeon HD 3410/3430=95c2
Mobility Radeon HD 3450/3470=95c4
Mobility Radeon HD 3650=9591
Mobility Radeon HD 3670=9593
Mobility Radeon HD 3850=9504
Mobility Radeon HD 3850 X2=9506
Mobility Radeon HD 3870=9508
Mobility Radeon HD 3870 X2=9509
Mobility Radeon HD 4100=9713
Mobility Radeon HD 4225/4250=9712
Mobility Radeon HD 4330=955f
Mobility Radeon HD 4330/4350/4550=9552
Mobility Radeon HD 4350/4550/530v/540v/545v / FirePro RG220=9555
Mobility Radeon HD 4530/4570/5145/530v/540v/545v=9553
Mobility Radeon HD 4650/5165=9480
Mobility Radeon HD 4670=9488
Mobility Radeon HD 4830=94a0
Mobility Radeon HD 4850=944a
Mobility Radeon HD 4850 X2=944b
Mobility Radeon HD 4860=94a1
Mobility Radeon HD 4870=945a
Mobility Radeon HD 5430=68e1
Mobility Radeon HD 5430/5450/5470=68e0
Mobility Radeon HD 5570/6550A=68c7
Mobility Radeon HD 5650/5750 / 6530M/6550M=68c1
Mobility Radeon HD 5730 / 6570M=68c0
Mobility Radeon HD 5850=68a1
Mobility Radeon HD 5870=68a0
Mobility Radeon X1300=7149 714a
Mobility Radeon X1350=718b 718c 7196
Mobility Radeon X1400=7145
Mobility Radeon X1450=7186 718d
Mobility Radeon X1600=71c5
Mobility Radeon X1700=71d5 71d6
Mobility Radeon X1700/X2500=71de
Mobility Radeon X1800=7102
Mobility Radeon X1800 XT=7101
Mobility Radeon X2300=7188 718a
Mobility Radeon X2300 HD=7211
Mobility Radeon X300=3152 5460 5461
Mobility Radeon X600=3150
Mobility Radeon X600 SE=5462
Mobility Radeon X700=5652 5653
Mobility Radeon X700 XL=564f
Mobility Radeon X800=5d4a
Mobility Radeon X800 XT=5d48
Mobility Radeon Xpress 200=5955 5975
Mobility Radeon Xpress 200M=5a62
Radeon 2100=796e
Radeon 3000=9616
Radeon 3100=9611
Radeon 540/540X/550/550X / RX 540X/550/550X=699f
Radeon 540X/550X/630 / RX 640 / E9171 MCM=6987
Radeon 610M=13c0 1506 164e
Radeon 660M / 680M=1681
Radeon 7000 / Radeon VE=5159
Radeon 7200 / All-In-Wonder Radeon=5144
Radeon 740M / 760M / 780M Graphics=15bf
Radeon 740M Graphics=15c8 1901
Radeon 7500/7500 LE=5157
Radeon 760M / 780M Graphics=1900
Radeon 820M / 840M Graphics=1902
Radeon 840M / 860M Graphics=1114
Radeon 8500/8500 LE=514c
Radeon 880M / 890M=150e
Radeon 9000 Series=4966 4f72
Radeon 9100=514d
Radeon 9100 IGP=5834
Radeon 9100 PRO/XT IGP=7834
Radeon 9200=5961 5962
Radeon 9200 PRO / 9250=5960
Radeon 9200 SE=5964
Radeon 9200 SE PCI=5944
Radeon 940M / 960M Graphics=190b
Radeon 9500=4144
Radeon 9500 PRO/9700=4e45
Radeon 9550=4153
Radeon 9550/9600/X1050 Series=4150 4e51
Radeon 9600=4155
Radeon 9600 Series=4151
Radeon 9600 TX=4e46
Radeon 9600/X1050 Series=4152
Radeon 9700 PRO=4146
Radeon 9700/9700 PRO=4e44
Radeon 9800=4e49
Radeon 9800 Series=4e48
Radeon 9800 XXL/XT=4e4a
Radeon 9800/9800 SE=4148
Radeon AI PRO R9700=7551
Radeon APU XX-2200M with R2 Graphics=9857
Radeon E2400=94cb
Radeon E4690=9491
Radeon E6460=6763
Radeon E6760=6743
Radeon E8860=6822
Radeon Graphics=7487 748b
Radeon Graphics / Radeon 8050S Graphics / Radeon 8060S Graphics=1586
Radeon HD 2350=94c7
Radeon HD 2400 LE=94c5
Radeon HD 2400 PRO=94c3
Radeon HD 2400 PRO AGP=94c4
Radeon HD 2400 PRO PCI=94cc
Radeon HD 2400 PRO/XT=94c1
Radeon HD 2600 PRO=9580 9589
Radeon HD 2600 PRO AGP=9587
Radeon HD 2600 X2=958a
Radeon HD 2600 XT=9588
Radeon HD 2600 XT AGP=9586
Radeon HD 2900 GT=9405
Radeon HD 2900 PRO=9403
Radeon HD 2900 PRO/XT=9400
Radeon HD 2900 XT=9401
Radeon HD 3200=9610 9615
Radeon HD 3300=9614
Radeon HD 3450=95c5
Radeon HD 3450 AGP=95c6
Radeon HD 3450 PCI=95c9
Radeon HD 3470=95c0
Radeon HD 3650 AGP=9596 9597 9599
Radeon HD 3650/3750/4570/4580=9598
Radeon HD 3690/3850=9505
Radeon HD 3830=9507
Radeon HD 3850 AGP=9515
Radeon HD 3850 X2=9500 9513
Radeon HD 3870=9501
Radeon HD 3870 X2=950f
Radeon HD 4200=9710
Radeon HD 4250=9715
Radeon HD 4290=9714
Radeon HD 4350/4550=954f
Radeon HD 4550=9540
Radeon HD 4600 AGP Series=9495
Radeon HD 4650=9498
Radeon HD 4670=9490
Radeon HD 4710=944e
Radeon HD 4750=94b4
Radeon HD 4770=94b3
Radeon HD 4830=944c
Radeon HD 4850=9442
Radeon HD 4850 X2=9443
Radeon HD 4860=9462
Radeon HD 4870=9440
Radeon HD 4870 X2=9441
Radeon HD 4890=9460
Radeon HD 5000/6000/7350/8350 Series=68f9
Radeon HD 5550/5570/5630/6390/6490/7570=68da
Radeon HD 5550/5570/5630/6510/6610/7570=68d9
Radeon HD 5570/6510/7510/8510=675f
Radeon HD 5670 640SP Edition=68b9
Radeon HD 5670/5690/5730=68d8
Radeon HD 5750=68be
Radeon HD 5770=68b8
Radeon HD 5830=689e
Radeon HD 5850=6899
Radeon HD 5870=6898
Radeon HD 5970=689c 689d
Radeon HD 6250=9804 9805
Radeon HD 6290=9807
Radeon HD 6310=9802 9803
Radeon HD 6320=9806
Radeon HD 6330M=68e5
Radeon HD 6370D=9642
Radeon HD 6370M/7370M=68e4
Radeon HD 6380G=9643
Radeon HD 6400M Series=6764 6765
Radeon HD 6400M/7400M Series=6760
Radeon HD 6410D=9644 9645
Radeon HD 6430M=6761
Radeon HD 6450/7450/8450 / R5 230 OEM=6779
Radeon HD 6450A/7450A=6770
Radeon HD 6480G=9648 9649
Radeon HD 6520G=9647
Radeon HD 6530D=964a
Radeon HD 6550D=9640
Radeon HD 6550M=6880
Radeon HD 6570/7570/8550 / R5 230=6759
Radeon HD 6610M/7610M=6742
Radeon HD 6620G=9641
Radeon HD 6630M/6650M/6750M/7670M/7690M=6741
Radeon HD 6650A/7650A=6750
Radeon HD 6670/7670=6758
Radeon HD 6730M/6770M/7690M XT=6740
Radeon HD 6750=68bf
Radeon HD 6770=68ba
Radeon HD 6790=673e
Radeon HD 6800 Series=689b
Radeon HD 6850=6739
Radeon HD 6850M/6870M=68a8
Radeon HD 6870=6738
Radeon HD 6930=671f
Radeon HD 6950=6719
Radeon HD 6970=6718
Radeon HD 6970M/6990M=6720
Radeon HD 6990=671c 671d
Radeon HD 7000M Series=6842
Radeon HD 7290=980a
Radeon HD 7300 Series=68f8
Radeon HD 7310=9809
Radeon HD 7340=9808
Radeon HD 7350/8350 / R5 220=68fa
Radeon HD 7400G=9994 99a4
Radeon HD 7420G=9992 99a2
Radeon HD 7450=677b
Radeon HD 7450A=6772
Radeon HD 7470/8470 / R5 235/310 OEM=6778
Radeon HD 7480D=9993
Radeon HD 7500G=9909 990a 9919
Radeon HD 7500M/7600M Series=6840
Radeon HD 7520G=9990 99a0
Radeon HD 7540D=9991
Radeon HD 7550M/7570M/7650M=6841
Radeon HD 7560D=9904
Radeon HD 7570=675d
Radeon HD 7600 Series=675b
Radeon HD 7600G=9908 9918
Radeon HD 7620G=9907 9917
Radeon HD 7640G=9903 9913
Radeon HD 7650A/7670A=6751
Radeon HD 7660D=9901
Radeon HD 7660G=9900 9910
Radeon HD 7670M=6843
Radeon HD 7700M Series=6826
Radeon HD 7730/8730=6837
Radeon HD 7730M=682f
Radeon HD 7750/8740 / R7 250E=683f
Radeon HD 7770/8760 / R7 250X=683d
Radeon HD 7790/8770 / R7 360 / R9 260/360 OEM=665c
Radeon HD 7850 / R7 265 / R9 270 1024SP=6819
Radeon HD 7850M/8850M=6827
Radeon HD 7870 GHz Edition=6818
Radeon HD 7870 XT=679e
Radeon HD 7870M=6825
Radeon HD 7950/8950 OEM / R9 280=679a
Radeon HD 7970/8970 OEM / R9 280X=6798
Radeon HD 7970M=6800
Radeon HD 7990/8990 OEM=679b
Radeon HD 8180=9839
Radeon HD 8210=9834
Radeon HD 8240 / R3 Series=9838
Radeon HD 8250/8280G=983d
Radeon HD 8280 / R3 Series=9836
Radeon HD 8280E=9837
Radeon HD 8310E=9835
Radeon HD 8310G=999b
Radeon HD 8330=9832
Radeon HD 8330E=9833
Radeon HD 8350G=9997
Radeon HD 8370D=9998
Radeon HD 8400 / R3 Series=9830
Radeon HD 8400E=9831
Radeon HD 8410G=999a
Radeon HD 8450G=9995
Radeon HD 8470D=9996
Radeon HD 8490 / R5 235X OEM=6771
Radeon HD 8510G=9999
Radeon HD 8530M / R5 M240=6607
Radeon HD 8550D=999d
Radeon HD 8550G=990d
Radeon HD 8550M / R5 M230=666f
Radeon HD 8570 / R5 430 OEM / R7 240/340/430 / Radeon 520 OEM=6611
Radeon HD 8570A/8570M=6663
Radeon HD 8570D=990e
Radeon HD 8610G=990f
Radeon HD 8650D=999c
Radeon HD 8650G=990b
Radeon HD 8670 / R5 340X OEM / R7 250/350/350X OEM=6610
Radeon HD 8670A/8670M/8690M / R5 M330 / M430 / Radeon 520 Mobile=6660
Radeon HD 8670A/8670M/8750M / R7 M370=6600
Radeon HD 8670D=990c
Radeon HD 8730M=6601
Radeon HD 8790M=6606
Radeon HD 8830M / R7 250 / R7 M465X=682b
Radeon HD 8850M / R9 M265X=6823
Radeon HD 8870M / R9 M270X/M370X=6821
Radeon HD 8890M / R9 M275X/M375X=6820
Radeon HD 8930M=6641
Radeon HD 8970M=6801
Radeon IGP 320M=4336
Radeon IGP 330M/340M/345M/350M=4337
Radeon IGP 340=4137
Radeon PRO SSG=6862
Radeon PRO V710=7460 7461
Radeon PRO W6300/W6300M=7423
Radeon PRO W6400=7422
Radeon PRO W6500M=7421
Radeon PRO W6600=73e3
Radeon PRO W6600M=73e1
Radeon PRO W6800=73a3
Radeon PRO W7700=7470
Radeon PRO WX 2100=6995
Radeon PRO WX 3100=6985
Radeon PRO WX 3100 / Barco MXRT 4700=698f
Radeon PRO WX 3200=6981
Radeon PRO WX 8100/8200=6868
Radeon PRO WX 9100=6861
Radeon Pro 5600M/V520/BC-160=7360
Radeon Pro 5700=731b
Radeon Pro 5700 XT=7319
Radeon Pro V340/Instinct MI25x2=6864
Radeon Pro V520/V540=7362
Radeon Pro V5300X=67eb
Radeon Pro V620=73a1
Radeon Pro V620 MxGPU=73ae
Radeon Pro V7300X / V7350x2=67c2 67d0
Radeon Pro VII/Radeon Instinct MI50=66a1
Radeon Pro Vega 20=66a7 69af
Radeon Pro Vega 48=6869
Radeon Pro Vega 56=6867
Radeon Pro Vega 64X=686b
Radeon Pro Vega II/Radeon Pro Vega II Duo=66a3
Radeon Pro W5300M=734f
Radeon Pro W5500=7341
Radeon Pro W5500M=7347
Radeon Pro W5700=7312
Radeon Pro W5700X=7310
Radeon Pro W6800X/Radeon Pro W6800X Duo=73ab
Radeon Pro W6900X=73a2
Radeon Pro W7500=7489
Radeon Pro W7800=745e
Radeon Pro W7800 48GB=7449
Radeon Pro W7900=7448
Radeon Pro W7900 Dual Slot=744a
Radeon Pro W7900D=744b
Radeon Pro WX 4100=67e3
Radeon Pro WX 4130/4150=67e8
Radeon Pro WX 4170=67e0
Radeon Pro WX 5100=67c7
Radeon Pro WX 5100 / Barco MXRT-6700=67d7
Radeon Pro WX 7100=67c4
Radeon Pro WX 7100 / Barco MXRT-8700=67d4
Radeon Pro WX 7100 Mobile=67c0
Radeon Pro WX Vega M GL=694f
Radeon Pro/Radeon Instinct=66a0
Radeon R1E/R2E Graphics=9856
Radeon R2 Graphics=9852 9853
Radeon R2/R3 Graphics=9850
Radeon R2/R3/R4/R5 Graphics=98e4
Radeon R3E Graphics=9854
Radeon R4 Graphics=130b 131b
Radeon R4/R5 Graphics=9851
Radeon R5 Graphics=130e 1315 1316 1318
Radeon R5 M230=6667
Radeon R5 M230 / R7 M260DX / Radeon 520/610 Mobile=6665
Radeon R5 M240=6664
Radeon R5 M255=6901
Radeon R5 M315=6907
Radeon R5/R6/R7 Graphics=9874
Radeon R6 Graphics=130a 130d 131d 9855
Radeon R6/R7 Graphics=1309
Radeon R7 200 Series=665d
Radeon R7 240=6617
Radeon R7 240/340 / Radeon 520=6613
Radeon R7 260X/360=6658
Radeon R7 360 / R9 360 OEM=665f
Radeon R7 370 / R9 270/370 OEM=6811
Radeon R7 370 / R9 270X/370X=6810
Radeon R7 Graphics=130c 130f 1313 131c
Radeon R7 M260/M265 / M340/M360 / M440/M445 / 530/535 / 620/625 Mobile=6900
Radeon R7 M260X=6605
Radeon R7 M265/M365X/M465=6604
Radeon R9 255 OEM=6835
Radeon R9 285/380=6939
Radeon R9 290/390=67b1
Radeon R9 290X Engineering Sample=67b8
Radeon R9 290X/390X=67b0
Radeon R9 295X2=67b9
Radeon R9 380 4GB=6930
Radeon R9 380X / R9 M295X=6938
Radeon R9 FURY / NANO Series=7300
Radeon R9 M270X/M280X=6647
Radeon R9 M280X / FirePro W6150M=6646
Radeon R9 M295X / M390X=6921
Radeon R9 M395/ M395X Mac Edition=6920
Radeon RX 350=154c
Radeon RX 460/560D / Pro 450/455/460/555/555X/560/560X=67ef
Radeon RX 470/480/570/570X/580/580X/590=67df
Radeon RX 550 640SP / RX 560/560X=67ff
Radeon RX 5500/5500M / Pro 5300/5300M/5500M=7340
Radeon RX 5600 OEM/5600 XT / 5700/5700 XT=731f
Radeon RX 580 2048SP / RX 590 GME=6fdf
Radeon RX 6300=7424
Radeon RX 6400/6500 XT/6500M=743f
Radeon RX 6600/6600 XT/6600M=73ff
Radeon RX 6650 XT / 6700S / 6800S=73ef
Radeon RX 6700/6700 XT/6750 XT / 6800M/6850M XT=73df
Radeon RX 6800/6800 XT / 6900 XT=73bf
Radeon RX 6900 XT=73af
Radeon RX 6950 XT=73a5
Radeon RX 7400/7300/Pro W7400=7499
Radeon RX 7500=749f
Radeon RX 7600/7600 XT/7600M XT/7600S/7700S / PRO W7600=7480
Radeon RX 7600M XT=73f0
Radeon RX 7600M/7600M XT=7483
Radeon RX 7700 XT / 7800 XT=747e
Radeon RX 7900 XT/7900 XTX/7900 GRE/7900M=744c
Radeon RX 9050 / 9060 XT=7590
Radeon RX 9070/9070 XT/9070 GRE=7550
Radeon RX Vega 56/64=687f
Radeon RX Vega M GH=694c
Radeon RX Vega M GL=694e
Radeon VII=66af
Radeon Vega Frontier Edition=6863
Radeon Vega Series / Radeon Vega Mobile Series=15d8 15dd 1636 1638
Radeon X1200=791e
Radeon X1300 XT/X1600 PRO=71ce
Radeon X1300/X1550=7146
Radeon X1300/X1550 Series=7142 7143 7183 7187
Radeon X1300/X1550/X1600 Series=7140
Radeon X1550 64-bit=7147 715f
Radeon X1550 Series=7193 719f
Radeon X1600 PRO=71c2 71c3
Radeon X1600 XT/X1650 GTO=71c0
Radeon X1600/X1650 PRO=71c6
Radeon X1600/X1650 Series=7181
Radeon X1650 GT=7293
Radeon X1650 PRO=71c1 71c7
Radeon X1650 XT=7291
Radeon X1800 GTO=710a 710b
Radeon X1800 XL=7109
Radeon X1800 XT=7100
Radeon X1900 GT=724b
Radeon X1900 XT=7249
Radeon X1950=7248
Radeon X1950 GT=7288
Radeon X1950 PRO=7280
Radeon X1950 XT=7244
Radeon X1950 XTX=7240
Radeon X300=5b60
Radeon X300 SE=5b70
Radeon X300/X550/X1050 Series=5b63
Radeon X550 XTX / X700=5657
Radeon X550/X600=3e50
Radeon X600/X600 SE=5b62
Radeon X700=5e4d 5e4f
Radeon X700 PRO=5e4b
Radeon X700 SE=5e4c
Radeon X700 Series=5e49
Radeon X700 XT=5e4a
Radeon X800=554f
Radeon X800 AGP Series=4a4b
Radeon X800 GT AGP=4a4a
Radeon X800 GT/SE=554b
Radeon X800 GTO=5549 5d4f
Radeon X800 GTO2/XL=554d
Radeon X800 PRO/GTO AGP=4a49
Radeon X800 VE AGP=4a54
Radeon X800 XT=5d57 5f57
Radeon X800 XT Platinum Edition=554a
Radeon X800 XT Platinum Edition AGP=4a50
Radeon X850 AGP=4a4f
Radeon X850 PRO AGP=4b4b
Radeon X850 SE=5d4e
Radeon X850 XT=5d52
Radeon X850 XT AGP=4b49
Radeon X850 XT Platinum Edition=5d4d
Radeon X850 XT Platinum Edition AGP=4b4c
Radeon Xpress 1100/1150=5974
Radeon Xpress 1200/1250/1270=791f
Radeon Xpress 1250=7941 7942
Radeon Xpress 200=5a41
Radeon Xpress 200 Series=5954
Radeon Xpress 200/1100=5a61
Radeon Xpress 200M=5a42
Rage 128 PRO AGP 4X=5046 5052
Rage 128 PRO PCI / Xpert 128 PCI=5050
Rage Mobility-M1 PCI=4c52
Rage XL PCI=4752
Rage/Radeon Mobility Series=4c59
[8086]
4 Series Graphics=2e02 2e03 2e12 2e13 2e22 2e23 2e33 2e42 2e43 2e92 2e93
82810 (CGC) Graphics=7121
82810 DC-100 (CGC) Graphics=7123
82810 DC-133 System and Graphics=7126
82810-M DC-100 System and Graphics=7128
82810-M DC-133 System and Graphics=712a
82810E DC-133 (CGC) Graphics=7125
82815 Graphics (CGC)=1132
82830M/MG Graphics=3577
82852/855GM Graphics Device=3582
82854 GMCH Graphics Device=358e
82865G Graphics=2572
82915G Graphics=2782
82945G/GZ Graphics=2776
82946GZ/GL Graphics=2972 2973
82G33/G31 Graphics=29c3
82G35 Graphics=2982 2983
82G965 Graphics=29a2 29a3
82Q33 Graphics=29d2 29d3
82Q35 Graphics=29b2 29b3
82Q963/Q965 Graphics=2992 2993
Alder Lake-P Graphics=4626
Arc A310=56a6
Arc A310E=56bb
Arc A350E=56bd
Arc A350M=5694
Arc A370E=56bc
Arc A370M=5693
Arc A380=56a5
Arc A380E=56ba
Arc A530M=5697
Arc A550M=5692
Arc A570M=5696
Arc A580=56a2
Arc A580E=56bf
Arc A730M=5691
Arc A750=56a1
Arc A750E=56be
Arc A770=56a0
Arc A770M=5690
Arc B370=b081 b083
Arc B390=b080 b082
Arc B570=e20c
Arc B580=e20b
Arc Graphics=7d55
Arc Pro 130T/140T=7d51
Arc Pro A30M=56b0
Arc Pro A40/A50=56b1
Arc Pro A60=56b3
Arc Pro A60M=56b2
Arc Pro B370=b085 b087
Arc Pro B390=b084 b086
Arc Pro B50=e212
Arc Pro B60=e211
Arc Pro B65=e222
Arc Pro B70=e223
Arc Xe Graphics=5698 56a3 56a4 56a7 56a8 56a9
Atom Processor D2xxx/N2xxx Graphics=0be0 0be1 0be2 0be3 0be4 0be5 0be6 0be7 0be8 0be9 0bea 0beb 0bec 0bed 0bee 0bef
Atom Processor D4xx/D5xx/N4xx/N5xx Graphics=a002 a012
Atom Processor E6xx Graphics=4108 4109 410a 410b 410c 410d 410e 410f 8182
Atom Processor Z2760 Graphics=08cf
Atom/Celeron/Pentium Processor x5-E8000/J3xxx/N3xxx Graphics=22b0 22b1
Broadwell-U Graphics=1602 160a 160b 160d 160e 161a 161b 161d 162d 162e 1632 1636 163a 163b 163d 163e
Brookdale-G=2562
Comet Lake UHD Graphics=9baa 9bac 9bca 9bcc
Core Processor Graphics=004a
Crystal Well Graphics=0d12 0d16 0d26 0d36
Crystal Well Iris Pro Graphics 5200=0d22
E7221 Graphics=258a
GMA 3100 (G31/G33)=29c2
GMA 3150 (Atom)=a001 a011
GMA 4500MHD (GM45)=2a42
GMA 900 (915G)=2582
GMA 900 (915GM)=2592
GMA 950 (945G)=2772
GMA 950 (945GM)=27a2
GMA X3100 (GM965)=2a02
GMA X4500 (G41)=2e32
HD Graphics=1606
HD Graphics (Core 1ª geração)=0042 0046
HD Graphics (Core 3ª geração)=0176
HD Graphics 2000=0102 0106
HD Graphics 2500=0152 0156
HD Graphics 3000=0112 0116 0122 0126
HD Graphics 4000=0162 0166
HD Graphics 4400=041e 0a16
HD Graphics 4600=0412 0416
HD Graphics 500=5a85
HD Graphics 5000=0a26
HD Graphics 505=5a84
HD Graphics 510=1902 1906 190b
HD Graphics 515=191e
HD Graphics 520=1916 1921
HD Graphics 530=1912 191b
HD Graphics 5300=161e
HD Graphics 535=1923
HD Graphics 5500=1616
HD Graphics 5600=1612
HD Graphics 6000=1626
HD Graphics 610=5902 5906 590b
HD Graphics 615=591e
HD Graphics 620=5916 5921
HD Graphics 630=5912 591b
HD Graphics 635=5923
HD Graphics P530=191d
HD Graphics P630=591d
Haswell Graphics=0406
Haswell-ULT Graphics=0a06 0a22 0a2a 0a2e
Intel Graphics=46d3 46d4 6420 64b0 7d40 7d41 7d45 7d60 7d67 7dd1 7dd5 a7aa a7ab a7ac a7ad b08f b090 b0a0 b0b0 b0ff b640 e202 e20d e210 e215 e216 e220 e221 fd80 fd81
Iris Graphics 540=1926
Iris Graphics 550=1927
Iris Graphics 555=192b
Iris Graphics 6100=162b
Iris Graphics P555=192d
Iris Plus Graphics 640=5926
Iris Plus Graphics 645=3ea6
Iris Plus Graphics 650=5927
Iris Plus Graphics 655=3ea5 3ea8
Iris Plus Graphics G1 (Ice Lake)=8a56
Iris Plus Graphics G4 (Ice Lake)=8a5a 8a5c
Iris Plus Graphics G7=8a52 8a53
Iris Plus Graphics G7 (Ice Lake)=8a51
Iris Pro Graphics 580=1932 193b
Iris Pro Graphics 6200=1622
Iris Pro Graphics P580=193a 193d
Iris Pro Graphics P6300=162a
Iris Xe Graphics=46a6 46a8 46aa 46b0 46b1 46b6 46b8 46ba 46c1 4908 9a40 9a49 a7a0 a7a1
Iris Xe MAX 100=4909
Iris Xe MAX A200M=5695
Iris Xe MAX Graphics=4905
Iris Xe Pod=4906
Mobile 4 Series Graphics=2a43
Mobile 915GM/GMS/910GML Graphics=2792
Mobile 945GM/GMS/GME, 943/940GML Graphics=27a6
Mobile 945GSE Graphics=27ae
Mobile GME965/GLE960 Graphics=2a12 2a13
Poulsbo=8108 8109
Raptor Lake-S UHD Graphics=a781 a782 a783 a788 a789 a78a a78b
UHD Graphics=4628 462a 4636 4638 463a 468a 468b 46a1 46a3 46b3 46c3 46d0 46d1 46d2 4c9a 4e55 4e61 4e71 9840 9841 9a60 9a68 9a70 9b41 9bc4 a720 a721 a7a8 a7a9
UHD Graphics 600=3185
UHD Graphics 605=3184
UHD Graphics 610=3e90 3e93 3e9c 3ea1 9ba4 9ba8
UHD Graphics 615=591c
UHD Graphics 617=87c0 87ca
UHD Graphics 620=3ea0 3ea9 5917 9b21
UHD Graphics 630=3e91 3e92 3e98 3e9b 9bc5 9bc8
UHD Graphics 710=4693
UHD Graphics 730=4682 4692 4c8b
UHD Graphics 750=4c8a
UHD Graphics 770=4680 4688 4690 a780
UHD Graphics G1=8a58
UHD Graphics Gen11 16EU=4555
UHD Graphics Gen11 32EU=4571
UHD Graphics P630=3e94 3e96 3e9a 9bc6 9be6 9bf6
UHD Graphics P750=4c90
Xe Graphics=4f80 4f81 4f82 4f83 4f84 4f85 4f86 4f87 4f88
Xeon E3-1200 Processor Graphics=010a
Xeon E3-1200 v2/3rd Gen Core processor Graphics=015e 016a 0172
Xeon E3-1200 v3 Processor Graphics=040a 041a
Xeon E3-1200 v3/4th Gen Core Processor Graphics=0402
Xeon E3-1200/2nd Generation Core Processor Graphics=010b 010e
'@

try { exit (Iniciar ([string]$env:OTM_ARGS)) }
catch {
    Write-Host "Deu erro: $($_.Exception.Message)" -ForegroundColor Red
    if (-not $env:OTM_ARGS) { [void](Read-Host 'ENTER pra sair') }
    exit 1
}
# FIM
