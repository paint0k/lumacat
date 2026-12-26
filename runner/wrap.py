#!/usr/bin/env python3
"""wrap.py <Lumacat.app> <folder of the wrapper app> <new name> <bundle id> <icon.icns> <rcodesign> <out folder>
Linux or Mac. Makes a second app around a finished Lumacat.app: Resources/app.asar -> lumacat.asar, the wrapper goes to Resources/app and is started
through mac.js (Mac setup of boot-mac.js first, then the wrapper's own main). New ad hoc signature. PRIVATE results stay out of the public repo."""
import sys, os, shutil, plistlib, json, subprocess, pathlib
A, W, NAME, BID, ICON, RC, OUT = sys.argv[1:8]; OLD = 'Lumacat'
os.makedirs(OUT, exist_ok=True); app = pathlib.Path(OUT) / (NAME + '.app'); shutil.rmtree(app, ignore_errors=True); shutil.copytree(A, app, symlinks=True)
C = app / 'Contents'; R = C / 'Resources'
def plist(p, f):
    d = plistlib.loads(p.read_bytes()); f(d); p.write_bytes(plistlib.dumps(d))
ren = lambda s: s.replace(OLD, NAME)
def main(d):
    for k in ('CFBundleName', 'CFBundleDisplayName', 'CFBundleExecutable'): d[k] = NAME
    d['CFBundleIdentifier'] = BID; d['CFBundleIconFile'] = 'wrap.icns'; d.pop('ElectronAsarIntegrity', None); d.pop('CFBundleDocumentTypes', None)
    for k in d:
        if k.endswith('UsageDescription'): d[k] = ren(d[k]) if isinstance(d[k], str) and k != 'NSDocumentsFolderUsageDescription' else d[k]
plist(C / 'Info.plist', main); (C / 'MacOS' / OLD).rename(C / 'MacOS' / NAME); shutil.copy(ICON, R / 'wrap.icns')
for h in sorted((C / 'Frameworks').glob(OLD + ' Helper*.app')):
    n = h.with_name(ren(h.name)); h.rename(n); x = n.name[:-4]; (n / 'Contents/MacOS' / h.name[:-4]).rename(n / 'Contents/MacOS' / x)
    def f(d):
        for k in ('CFBundleName', 'CFBundleDisplayName', 'CFBundleExecutable'):
            if k in d: d[k] = x if k != 'CFBundleName' or OLD in d[k] else d[k]
        d['CFBundleIdentifier'] = BID + '.helper' + ''.join(c for c in x.split('Helper')[1] if c.isalpha())
    plist(n / 'Contents/Info.plist', f)
(R / 'app.asar').rename(R / 'lumacat.asar'); shutil.copytree(W, R / 'app')
J = json.loads((R / 'app/package.json').read_text()); inner = J['main']; J['main'] = 'mac.js'; (R / 'app/package.json').write_text(json.dumps(J, indent=1))
(R / 'app/mac.js').write_text("// Mac start: the Mac setup of Lumacat's own start file first, then this app\nglobal.__macSetupOnly = true; global.__macLinkNow = true; try { require(require('path').join(process.resourcesPath, 'lumacat.asar', 'boot-mac.js')); } catch (e) { console.error('mac setup', e); }\nrequire('./" + inner + "');\n")
for p in app.rglob('_CodeSignature'): shutil.rmtree(p)
subprocess.run([RC, 'sign', str(app)], check=True); print('made', app)
