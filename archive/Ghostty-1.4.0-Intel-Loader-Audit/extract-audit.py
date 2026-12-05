import collections, csv, hashlib, json, os, pathlib, re, subprocess
P=pathlib.Path
base=P("pd-loader-audit")
out=base/"Ghostty-1.4.0-Intel-Loader-Audit"
out.mkdir(exist_ok=True)
tools=P("pd-tools/apt/local").absolute()
debug=tools/"usr/sbin/debugfs"
nm=tools/"usr/bin/llvm-objdump-19"
otool=tools/"usr/bin/llvm-otool-19"
demangle=P(os.environ["SWIFTC"]).with_name("swift-demangle")
image="pd-appintents-swift-vm/root.ext4"
def run(args, **kw):
    return subprocess.check_output(args,text=True,**kw)
def debugfs(command):
    return subprocess.run([debug,"-R",command,image],capture_output=True,text=True,check=True)
def dump(path, dest):
    debugfs(f"dump {path} {dest}")
    assert dest.is_file() and dest.stat().st_size, path
def export_names(binary):
    text=run([nm,"--macho","--arch=x86_64","--exports-trie",binary])
    return set(re.findall(r"^\s*0x[0-9a-fA-F]+\s+(\S+)",text,flags=re.M))
ghost=base/"ghostty-recheck"
dump("/opt/pd-probe/Ghostty.app/Contents/MacOS/ghostty",ghost)
assert hashlib.sha256(ghost.read_bytes()).hexdigest()=="4b30ac9b049cdf9eb75b6d8c7764856c2b882de97c688dce8a1b80916b55271b"
chained=run([nm,"--macho","--arch=x86_64","--chained-fixups",ghost])
commands=run([otool,"-arch","x86_64","-L",ghost]).splitlines()[1:]
direct={}
for i,line in enumerate(commands,1):
    m=re.fullmatch(r"\s*(\S+) \(compatibility version .*?\)(\s+weak)?\s*",line)
    if not m: raise ValueError(line)
    path=m[1]
    weak=bool(m[2]) or bool(re.search(r", weak\)\s*$",line))
    direct[i]={"path":path,"load":"weak" if weak else "required"}
    if path.startswith("/"):
        stat=debugfs("stat "+path)
        full=stat.stdout+stat.stderr
        if "File not found" in full:
            direct[i]["status"]="absent from staged filesystem"
        elif "Type: symlink" in full:
            symlink=re.search(r'Fast link dest: "(.*?)"',full)
            direct[i]["status"]="present (symlink entry)"
            if symlink:
                target=symlink[1]
                target=str(P(target) if target.startswith("/") else P(path).parent/target)
                test=debugfs("stat "+os.path.normpath(target))
                if "File not found" in test.stdout+test.stderr:
                    direct[i]["status"]="symlink target not found"
        elif "Inode:" in full:
            direct[i]["status"]="present"
        else:
            raise ValueError(full)
    else:
        direct[i]["status"]="bundle-relative, not checked"
rows={}
for ordinal,prov,weak,sym in re.findall(r"lib_ordinal\s*=\s*(-?\d+) \(([^\n]+)\)\n\s*weak_import\s*=\s*([01])\n\s*name_offset\s*=\s*\d+ \(([^\n]+)\)",chained):
    key=(int(ordinal),prov,sym)
    rows[key]=min(rows.get(key,1),int(weak))
assert len(rows)==int(re.search(r"imports_count\s*=\s*(\d+)",chained)[1])
activate=("SwiftUI","AppIntents","CoreTransferable","Combine")
sets={}
for i,dep in direct.items():
    path=dep["path"]
    label=P(path).name
    if label in activate:
        dest=base/(label+"-recheck")
        dump(path,dest)
        sets[i]=export_names(dest)
        assert sets[i]
def write(name, data, header):
    with (out/name).open("w") as file:
        writer=csv.writer(file,delimiter="\t",lineterminator="\n")
        writer.writerow(header);writer.writerows(data)
def classify(r):
    (ordinal,prov,name),weak=r
    if ordinal not in direct:return None
    dep=direct[ordinal]
    if ordinal in sets and name not in sets[ordinal]:
        return "missing export"
    if dep["status"] in {"absent from staged filesystem","symlink target not found"}:
        return "provider file missing"
def symbols(sel):
    pairs=[(k,w) for k,w in sorted(rows.items()) if sel((k,w))]
    raw=[name.removeprefix("_") for (_,_,name),_ in pairs]
    pretty=run([demangle,"--compact"],input="\n".join(raw)+"\n").splitlines()
    assert len(pretty)==len(pairs)
    return [(prov,"weak" if w else "strong",name,sig,classify(((ordinal,prov,name),w))) for ((ordinal,prov,name),w),sig in zip(pairs,pretty)]
head=("provider","import strength","exact Mach-O spelling","demangled signature","reason")
swiftui=symbols(lambda r:r[0][1]=="SwiftUI" and classify(r)=="missing export")
assert len(swiftui)==661 and sum(r[1]=="strong" for r in swiftui)==599
write("SwiftUI-missing-imports.tsv",swiftui,head)
(out/"SwiftUI-missing-names.txt").write_text("".join(r[2]+"\n" for r in swiftui))
earlier=symbols(lambda r:r[0][1] in activate[1:] and classify(r)=="missing export")
write("Earlier-framework-missing-imports.tsv",earlier,head)
absent=symbols(lambda r:classify(r)=="provider file missing")
write("Imports-from-missing-provider-files.tsv",absent,head)
counts=collections.Counter(i for i,_,_ in rows)
write("Direct-dependency-files.tsv",[(i,y["path"],y["load"],y["status"],counts[i]) for i,y in direct.items()],("ordinal","install name","load command","staged filesystem check","direct chained imports"))
print(collections.Counter(r[0] for r in earlier))
for i,y in direct.items():
    if "absent" in y["status"] or "not found" in y["status"]:
        print(y["load"],counts[i],y["path"])
print([r for r in absent if r[0]=="libswiftSystem"])
