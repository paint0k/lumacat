import sys,os,json,glob
from macholib.MachO import MachO
from macholib.mach_o import *
def info(f):
    deps=[];rp=[];mn=None
    for h in MachO(f).headers:
        for lc,cmd,data in h.commands:
            if lc.cmd in (LC_LOAD_DYLIB,LC_LOAD_WEAK_DYLIB,LC_REEXPORT_DYLIB): deps.append(data.rstrip(b'\0').decode())
            if lc.cmd==LC_RPATH: rp.append(data.rstrip(b'\0').decode())
            if lc.cmd==0x32: mn='%d.%d'%(cmd.minos>>16,(cmd.minos>>8)&255)
            if lc.cmd==LC_VERSION_MIN_MACOSX: mn='%d.%d'%(cmd.version>>16,(cmd.version>>8)&255)
    return deps,rp,mn
def closure(P):
    todo=[P+'/bin/'+x for x in('ffmpeg','ffprobe','whisper-cli','whisper-server')];seen={}
    while todo:
        f=todo.pop();r=os.path.realpath(f)
        if r in seen: continue
        d,rp,mn=info(r);seen[r]=(mn,rp,d)
        for x in d:
            if x.startswith('@rpath/'):
                q=P+'/lib/'+x[7:]
                if os.path.exists(q): todo.append(q)
                else: print('MISSING',r,x)
            elif not x.startswith(('/usr/lib','/System')): print('ODD',r,x)
    return seen
if __name__=='__main__':
    for P in sys.argv[1:]:
        s=closure(P);print(P,len(s),sum(os.path.getsize(f) for f in s)//2**20,'MB');print({v[0] for v in s.values()},{r for v in s.values() for r in v[1]})
        print(sorted({os.path.basename(f) for f in s})); print([d for f,v in s.items() if 'whisper' in f or 'ggml' in f for d in v[2] if '/System' in d][:20])
        fr={d for v in s.values() for d in v[2] if '/System' in d};print('VT', any('VideoToolbox' in x for x in fr))
