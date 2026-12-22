#!/usr/bin/env python3
"""Atualiza no OtimizaPC.bat a lista de placas de vídeo ($ListaPlacas), que dá nome pra placa sem driver.

Uso: ./placas.py [pci.ids]   (sem arquivo, baixa a lista atual)
Fonte: PCI ID Project, https://pci-ids.ucw.cz (licença em LICENCA-pci.ids.txt)
"""
import re, sys, urllib.request
from pathlib import Path

FONTE = 'https://raw.githubusercontent.com/pciutils/pciids/master/pci.ids'
FORA = re.compile(r'Audio|USB|UCSI|Secondary|Bridge|Host|SMBus|LPC|IOMMU|NVLink|Switch|Capture|TV Wonder', re.I)
# placas Intel que a lista só chama de "Integrated Graphics Controller"
INTEL = {'0102': 'HD Graphics 2000', '0106': 'HD Graphics 2000', '0112': 'HD Graphics 3000', '0116': 'HD Graphics 3000', '0122': 'HD Graphics 3000',
         '0126': 'HD Graphics 3000', '0152': 'HD Graphics 2500', '0156': 'HD Graphics 2500', '0162': 'HD Graphics 4000', '0166': 'HD Graphics 4000',
         '0412': 'HD Graphics 4600', '0416': 'HD Graphics 4600', '041e': 'HD Graphics 4400', '0a16': 'HD Graphics 4400', '0a26': 'HD Graphics 5000',
         '0042': 'HD Graphics (Core 1ª geração)', '0046': 'HD Graphics (Core 1ª geração)', '2582': 'GMA 900 (915G)', '2592': 'GMA 900 (915GM)',
         '2772': 'GMA 950 (945G)', '27a2': 'GMA 950 (945GM)', '29c2': 'GMA 3100 (G31/G33)', '2a02': 'GMA X3100 (GM965)', '2a42': 'GMA 4500MHD (GM45)',
         '2e32': 'GMA X4500 (G41)', 'a001': 'GMA 3150 (Atom)', 'a011': 'GMA 3150 (Atom)'}


def nome(fab, cod, t):
    if fab == '8086' and cod in INTEL: return INTEL[cod]
    if FORA.search(t): return None
    dentro = re.findall(r'\[([^\]]+)\]', t)
    if fab == '10de':
        return dentro[-1] if dentro and not re.match(r'G[A-Z]\d{3}', dentro[-1]) and re.match(r'(NV|G|C|GT|GF|GK|GM|GP|GV|TU|GA|GH|AD|GB)\d+', t) else None
    if fab == '1002':
        return next((d for d in reversed(dentro) if re.search(r'Radeon|FirePro|FireGL|FireMV|Rage|Vega|Instinct', d)), None)
    if not re.search(r'Graphics (Controller|G\d)|Integrated Graphics|HD Graphics|Iris|\[Arc|\[Intel', t): return None
    m = re.match(r'(\d)\w\w Gen(?:eration)? Core Processor', t, re.I)
    if m and not dentro: return 'HD Graphics (Core %sª geração)' % m[1]
    return dentro[-1] if dentro else re.sub(r' (Family|Chipset|Express|Integrated|Controller)\b', '', t)


def tabela(texto):
    fab, nomes = '', {'10de': {}, '1002': {}, '8086': {}}
    for l in texto.splitlines():
        if l.startswith('C '): break
        if re.match(r'[0-9a-f]{4}  ', l): fab = l[:4]
        elif fab in nomes and (m := re.match(r'\t([0-9a-f]{4})  (.+)', l)):
            n = nome(fab, m[1], m[2])
            if n: nomes[fab].setdefault(re.sub(r"['’‘]", '', re.sub(r'^(Intel|NVIDIA|AMD) (?=\w+ )', '', n)).strip(), []).append(m[1])
    return '\r\n'.join(f'[{f}]\r\n' + '\r\n'.join(f"{n}={' '.join(c)}" for n, c in sorted(d.items())) for f, d in nomes.items())


if __name__ == '__main__':
    texto = Path(sys.argv[1]).read_text(encoding='utf8') if len(sys.argv) > 1 else urllib.request.urlopen(FONTE, timeout=60).read().decode('utf8')
    bat = Path(__file__).with_name('OtimizaPC.bat')
    b = bat.read_bytes().decode('utf8')
    novo, n = re.subn(r"(?s)(\$ListaPlacas = @'\r\n).*?(\r\n'@)", lambda m: m[1] + tabela(texto) + m[2], b)
    if n != 1: sys.exit('Não achei a $ListaPlacas no OtimizaPC.bat')
    bat.write_bytes(novo.encode('utf8'))
    print(novo.count('=', novo.index('$ListaPlacas'), novo.index("\r\n'@", novo.index('$ListaPlacas'))), 'placas diferentes')
