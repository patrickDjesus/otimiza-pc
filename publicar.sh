#!/bin/bash
# Gera o OtimizaPC.exe e o versao.txt a partir do OtimizaPC.bat (precisa do .NET SDK 8).
set -e
cd "$(dirname "$0")"
pega() { grep -oP "^\\\$$1\s*=\s*'\K[^']+" OtimizaPC.bat; }
V=$(pega Versao)
dotnet build src/OtimizaPC.csproj -c Release -p:Version="$V" -o src/bin/saida --nologo -v q
cp src/bin/saida/OtimizaPC.exe OtimizaPC.exe
printf '%s\n%s\n%s\n' "$V" "$(sha256sum OtimizaPC.exe | cut -d' ' -f1)" "$(pega Novidades)" > versao.txt
cat versao.txt
