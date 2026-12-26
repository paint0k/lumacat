#!/usr/bin/env python3
"""tools.py <conda env> <Resources folder>   puts ffmpeg, whisper, their libraries (Resources/lib) and every licence into the app. Nothing is linked to the build machine."""
import sys, os, glob, json, shutil
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from clo import closure
P, R = os.path.abspath(sys.argv[1]), sys.argv[2]; s = closure(P); LIB = R + '/lib'
for d in ('/lib', '/ffmpeg', '/whisper', '/licenses/mac'): os.makedirs(R + d, exist_ok=True)
for f in s:
    n = os.path.basename(f)
    if '/bin/' in f: shutil.copy(f, R + ('/whisper/' if n.startswith('whisper') else '/ffmpeg/') + n)
    else: shutil.copy(f, LIB + '/' + n)
for f, (mn, rp, deps) in s.items():
    for d in deps:
        if not d.startswith('@rpath/'): continue
        n = d[7:]; real = os.path.basename(os.path.realpath(P + '/lib/' + n))
        if n != real and not os.path.lexists(LIB + '/' + n): os.symlink(real, LIB + '/' + n)
rel = {os.path.relpath(f, P) for f in s}; rows = []
for m in sorted(glob.glob(P + '/conda-meta/*.json')):
    j = json.load(open(m))
    if not any(f in rel for f in j['files']): continue
    src = j['extracted_package_dir'] + '/info/licenses'; dst = R + '/licenses/mac/' + j['name']; shutil.copytree(src, dst, dirs_exist_ok=True); rows.append(f"{j['name']} {j['version']}  {j['license']}\n    {j['url']}")
open(R + '/licenses/mac/README.txt', 'w').write("Programs and libraries used by Lumacat for Mac, unmodified builds of the conda-forge project. They are separate files in Resources/lib, Resources/ffmpeg and Resources/whisper\nand can be replaced. FFmpeg is the LGPL build (no GPL parts). Each address holds the build and its recipe; recipes with the addresses of the source code: https://github.com/conda-forge/<name>-feedstock\n\n" + '\n'.join(rows) + '\n')
for r, _, fs in os.walk(LIB):
    for f in fs: os.path.islink(r + '/' + f) or os.chmod(r + '/' + f, 0o755)
print(len(s), 'files', len(rows), 'packages')
