<#
.SYNOPSIS  AUDIO-M1: monta o pacote de playtest de audio (PCK do preset real + lancadores) FORA do repositorio.
.DESCRIPTION
  Usa check_export.ps1 -Boot (prova: nenhum arquivo de desenvolvimento no pacote e boot sem erro de script) e copia o PCK para
  <TOOLS>\omdc-audio-m1\. Nao precisa de export templates: os lancadores rodam o PCK com o proprio executavel do Godot.
  Perfil separado (slot audio-m1): o perfil real nao e tocado. Volumes de Geral/Musica/Efeitos/Ambiente: Inventario (Tab) > Audio.
  Nada e enviado/publicado. Saida: a pasta e o SHA-256 do PCK.
#>
param([switch]$SkipCheck)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\lib\config.ps1"
if (-not $SkipCheck) {
    & "$PSScriptRoot\check_export.ps1" -Boot
    if ($LASTEXITCODE -ne 0) { throw "check_export falhou (exit $LASTEXITCODE): pacote NAO montado" }
}
$pck = Join-Path $OMDC.Export "check.pck"
if (-not (Test-Path $pck)) { throw "PCK nao encontrado: $pck" }
$out = Join-Path $OMDC.Tools "omdc-audio-m1"
New-Item -ItemType Directory -Force $out | Out-Null
Copy-Item $pck (Join-Path $out "omdc_audio_m1.pck") -Force
$godot = $OMDC.Godot
$commit = (git -C $project rev-parse --short HEAD)
$launch = {
    param($extra)
    "@echo off`r`ncd /d `"%~dp0`"`r`nstart `"`" `"$godot`" --main-pack `"%~dp0omdc_audio_m1.pck`" -- --profile=audio-m1 $extra`r`n"
}
Set-Content (Join-Path $out "Jogar.bat") (& $launch "") -Encoding ASCII
Set-Content (Join-Path $out "Jogar_AB_v03.bat") (& $launch "--audio-bank=v03") -Encoding ASCII
Set-Content (Join-Path $out "Jogar_painel_de_audio.bat") (& $launch "--audio-test") -Encoding ASCII
Set-Content (Join-Path $out "Jogar_atalhos_de_teste.bat") (& $launch "--world-test") -Encoding ASCII
$hash = (Get-FileHash (Join-Path $out "omdc_audio_m1.pck") -Algorithm SHA256).Hash
@"
OMDC - build de playtest de audio (AUDIO-M1)  |  commit $commit  |  PCK SHA-256 $hash
Jogar.bat                    jogo normal (perfil separado 'audio-m1'; o perfil real nao e tocado).
Jogar_AB_v03.bat             Audio Polish V0.3: comeca no banco V0.3; tecla FIM (End) alterna V0.3 <-> ATUAL (indicador pequeno no canto inferior esquerdo).
                             Os outros .bat comecam no banco ATUAL (padrao); End tambem alterna neles.
Jogar_painel_de_audio.bat    + overlay de audio (ultimos eventos/vozes/estado da musica; [ ] escolhe, \ toca, - = volume).
Jogar_atalhos_de_teste.bat   + atalhos de depuracao do Mundo: F1-F6 saltam para as regioes 01-06, F8 enche vida/mana, F9 derrota o
                             encontro/chefe (apenas para chegar rapido aos sons; nao use para avaliar balanceamento).
Volumes independentes: Tab (inventario) > Audio: Geral, Musica, Efeitos, Ambiente, mudo. Persistem em user://audio_settings.cfg.
Requer o Godot 4.7.2 instalado em: $godot
Musica provisoria: Ecos do Vazio (MUS_001) integral; sem stems. Aprovacao artistica = avaliacao manual do Mateos.
"@ | Set-Content (Join-Path $out "LEIA-ME.txt") -Encoding UTF8
Write-Host "[audio-m1] pacote em $out (PCK SHA-256 $hash)"
