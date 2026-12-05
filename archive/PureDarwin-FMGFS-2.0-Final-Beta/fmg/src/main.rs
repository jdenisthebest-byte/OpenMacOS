//! FMG v1: immutable indexed filesystem images. No external dependencies.
//! Read-only random access and verified streaming extraction; no kernel mounts.
use std::collections::{BTreeMap, VecDeque};
use std::env;
use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Seek, SeekFrom, Write};
use std::os::unix::fs::{DirBuilderExt, MetadataExt, PermissionsExt, symlink};
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

const MAGIC: &[u8;8] = b"FMGFS1\0\0";
const HEADER: usize = 32;
const RECORD: usize = 32;
const MAX_INDEX: usize = 32*1024*1024;
const MAX_COUNT: usize = 100_000;
const MAX_PATH: usize = 4096;
const CHUNK: usize = 1024*1024;
const DIR:u8=1; const FILE:u8=2; const LINK:u8=3;
type Result<T> = io::Result<T>;
fn bad(s:impl Into<String>)->io::Error{io::Error::new(io::ErrorKind::InvalidData,s.into())}
fn u32_at(b:&[u8],i:usize)->u32{u32::from_le_bytes(b[i..i+4].try_into().unwrap())}
fn u64_at(b:&[u8],i:usize)->u64{u64::from_le_bytes(b[i..i+8].try_into().unwrap())}
const fn crc_table()->[u32;256]{let mut t=[0u32;256];let mut i=0;while i<256 {let mut x=i as u32;let mut j=0;while j<8{x=(x>>1)^if x&1!=0{0xedb88320}else{0};j+=1;}t[i]=x;i+=1;}t}
const fn crc_tables()->[[u32;256];8]{let mut t=[[0u32;256];8];t[0]=crc_table();let mut n=1;while n<8{let mut i=0;while i<256{let x=t[n-1][i];t[n][i]=(x>>8)^t[0][(x&255) as usize];i+=1;}n+=1;}t}
const CRC:[[u32;256];8]=crc_tables();
fn update(mut c:u32,b:&[u8])->u32{
    let mut chunks=b.chunks_exact(8);
    for chunk in &mut chunks{let x=c^u32::from_le_bytes(chunk[..4].try_into().unwrap());c=CRC[7][(x&255) as usize]^CRC[6][((x>>8)&255) as usize]^CRC[5][((x>>16)&255) as usize]^CRC[4][(x>>24) as usize]^CRC[3][chunk[4] as usize]^CRC[2][chunk[5] as usize]^CRC[1][chunk[6] as usize]^CRC[0][chunk[7] as usize];}
    for &x in chunks.remainder(){c=(c>>8)^CRC[0][((c^x as u32)&255) as usize];}c
}
fn str_ok(p:&str)->bool{!p.is_empty()&&p.len()<=MAX_PATH&&!p.contains('\\')&&!p.chars().any(|c|c<'\u{20}'||c=='\u{7f}')}
fn path_ok(p:&str)->Result<()> {if !str_ok(p)||p.split('/').any(|v|v.is_empty()||v=="."||v==".."){Err(bad(format!("invalid path: {p:?}")))}else{Ok(())}}
#[derive(Clone, Debug)]
struct Entry{kind:u8,mode:u32,path:String,offset:u64,length:u64,crc:u32}
fn validate(entries:&[Entry],links:&BTreeMap<String,String>)->Result<()> {
    let table:BTreeMap<&str,&Entry>=entries.iter().map(|e|(e.path.as_str(),e)).collect();
    if table.len()!=entries.len(){return Err(bad("duplicate path"));}
    for e in entries{path_ok(&e.path)?;if let Some((parent,_))=e.path.rsplit_once('/'){
        if table.get(parent).map(|v|v.kind)!=Some(DIR){return Err(bad(format!("missing directory parent: {}",e.path)));}
    }}
    for (path,target) in links{if !str_ok(target)||target.starts_with('/') {return Err(bad(format!("unsafe link: {path}")));}}
    for (path,target) in links{
        let mut cur:Vec<String>=path.split('/').map(str::to_owned).collect();cur.pop();
        let mut todo:VecDeque<String>=target.split('/').map(str::to_owned).collect();let mut hops=0;
        while let Some(p)=todo.pop_front(){match p.as_str(){""|"."=>continue,".."=>{if cur.pop().is_none(){return Err(bad(format!("escaping link: {path}")));}continue;},_=>{}}
            cur.push(p);let name=cur.join("/");let e=table.get(name.as_str()).ok_or_else(||bad(format!("dangling link: {path}")))?;
            if e.kind==LINK{hops+=1;if hops>40{return Err(bad("link loop"));}cur.pop();let target=links.get(&name).ok_or_else(||bad("missing link data"))?;for part in target.split('/').rev(){todo.push_front(part.to_owned());}}
            else if !todo.is_empty()&&e.kind!=DIR{return Err(bad(format!("non-directory in link: {path}")));}
        }
    }Ok(())
}
fn stream(f:&mut File,base:u64,e:&Entry,out:&mut dyn Write,buf:&mut[u8])->Result<()> {
    if e.length==0{return if e.crc==0{Ok(())}else{Err(bad("CRC mismatch for empty entry"))};}
    f.seek(SeekFrom::Start(base.checked_add(e.offset).ok_or_else(||bad("overflow"))?))?;let mut left=e.length;let mut crc=!0u32;
    while left!=0{let n=left.min(buf.len() as u64) as usize;f.read_exact(&mut buf[..n])?;crc=update(crc,&buf[..n]);out.write_all(&buf[..n])?;left-=n as u64;}
    if !crc!=e.crc{return Err(bad(format!("CRC mismatch: {}",e.path)));}Ok(())
}
struct Image{f:File,base:u64,entries:Vec<Entry>,links:BTreeMap<String,String>}
impl Image{
    fn open(p:&Path)->Result<Self>{
        let mut f=File::open(p)?;let size=f.metadata()?.len();let mut h=[0u8;HEADER];f.read_exact(&mut h)?;
        let count=u32_at(&h,8) as usize;let ix=u64_at(&h,16);let payload=u64_at(&h,24);
        if &h[..8]!=MAGIC||u32_at(&h,12)!=0||count>MAX_COUNT||ix>MAX_INDEX as u64|| (HEADER as u64).checked_add(ix).and_then(|v|v.checked_add(payload))!=Some(size){return Err(bad("invalid FMG header"));}
        let base=HEADER as u64+ix;let mut data=vec![0u8;ix as usize];f.read_exact(&mut data)?;let mut pos=0;let mut end=0u64;let mut entries:Vec<Entry>=Vec::with_capacity(count);
        for _ in 0..count{
            if data.len()-pos<RECORD{return Err(bad("truncated index"));}let r=&data[pos..pos+RECORD];pos+=RECORD;
            let kind=r[0];let mode=u32_at(r,4);let plen=u32_at(r,8) as usize;let offset=u64_at(r,12);let length=u64_at(r,20);let crc=u32_at(r,28);
            if r[1..4]!=[0,0,0]||plen==0||plen>MAX_PATH||plen>data.len()-pos||!matches!(kind,DIR|FILE|LINK)||mode&!0o777!=0||offset!=end||length>payload-end||(kind==DIR&&(length!=0||crc!=0))||(kind==LINK&&(length==0||length>MAX_PATH as u64)){return Err(bad("invalid index record"));}
            let path=std::str::from_utf8(&data[pos..pos+plen]).map_err(|_|bad("non-UTF8 path"))?.to_owned();pos+=plen;path_ok(&path)?;
            if entries.last().map_or(false,|e|e.path.as_bytes()>=path.as_bytes()){return Err(bad("unsorted or duplicate index"));}
            end+=length;entries.push(Entry{kind,mode,path,offset,length,crc});
        }
        if pos!=data.len()||end!=payload{return Err(bad("inconsistent index size"));}drop(data);
        if entries.iter().filter(|e|e.kind==LINK).map(|e|e.length).sum::<u64>()>8*1024*1024{return Err(bad("link data too large"));}
        let mut buf=vec![0;CHUNK];let mut links=BTreeMap::new();for e in &entries{if e.kind==LINK{let mut out=Vec::with_capacity(e.length as usize);stream(&mut f,base,e,&mut out,&mut buf)?;links.insert(e.path.clone(),String::from_utf8(out).map_err(|_|bad("non-UTF8 link"))?);}}
        validate(&entries,&links)?;Ok(Self{f,base,entries,links})
    }
    fn verify(&mut self)->Result<()>{let mut buf=vec![0;CHUNK];for e in &self.entries{stream(&mut self.f,self.base,e,&mut io::sink(),&mut buf)?;}Ok(())}
    fn cat(&mut self,path:&str)->Result<()>{let i=self.entries.binary_search_by(|e|e.path.as_str().cmp(path)).map_err(|_|bad("path not found"))?;let e=&self.entries[i];if e.kind!=FILE{return Err(bad("not a regular file"));}stream(&mut self.f,self.base,e,&mut io::stdout().lock(),&mut vec![0;CHUNK])}
    fn unpack(&mut self,dest:&Path)->Result<()> {
        require_absent(dest)?;let parent=parent_dir(dest);fs::create_dir_all(parent)?;let tmp=temp_path(parent);let mut builder=fs::DirBuilder::new();builder.mode(0o700);builder.create(&tmp)?;
        let result=(||{let mut buf=vec![0;CHUNK];
            for e in &self.entries{let p=tmp.join(&e.path);match e.kind{DIR=>{builder.create(&p)?;},FILE=>{let mut f=OpenOptions::new().write(true).create_new(true).open(&p)?;stream(&mut self.f,self.base,e,&mut f,&mut buf)?;fs::set_permissions(&p,fs::Permissions::from_mode(e.mode&0o755|0o400))?;},_=>{}}}
            for (path,target) in &self.links{symlink(target,tmp.join(path))?;}
            for e in self.entries.iter().rev(){if e.kind==DIR{fs::set_permissions(tmp.join(&e.path),fs::Permissions::from_mode(e.mode&0o755|0o500))?;}}
            require_absent(dest)?;fs::rename(&tmp,dest)
        })();
        if result.is_err(){for e in &self.entries{if e.kind==DIR{let _=fs::set_permissions(tmp.join(&e.path),fs::Permissions::from_mode(0o700));}}let _=fs::remove_dir_all(&tmp);}result
    }
}
fn require_absent(p:&Path)->Result<()>{match fs::symlink_metadata(p){Ok(_)=>Err(io::Error::new(io::ErrorKind::AlreadyExists,"destination exists")),Err(e) if e.kind()==io::ErrorKind::NotFound=>Ok(()),Err(e)=>Err(e)}}
fn parent_dir(p:&Path)->&Path{p.parent().filter(|x|!x.as_os_str().is_empty()).unwrap_or(Path::new("."))}
fn temp_path(p:&Path)->PathBuf{p.join(format!(".fmg-{}-{}",std::process::id(),SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos()))}
fn walk(root:&Path,dir:&Path,out:&mut Vec<(String,PathBuf,fs::Metadata)>)->Result<()> {
    for r in fs::read_dir(dir)?{let p=r?.path();let name=p.strip_prefix(root).map_err(|_|bad("source path"))?.to_str().ok_or_else(||bad("non-UTF8 path"))?.to_owned();path_ok(&name)?;let meta=fs::symlink_metadata(&p)?;let is_dir=meta.is_dir();out.push((name,p.clone(),meta));if out.len()>MAX_COUNT{return Err(bad("too many files"));}if is_dir{walk(root,&p,out)?;}}
    Ok(())
}
fn pack(source:&Path,dest:&Path)->Result<()> {
    require_absent(dest)?;let source=source.canonicalize()?;if !source.is_dir(){return Err(bad("source is not directory"));}
    let parent=parent_dir(dest);fs::create_dir_all(parent)?;let abs_parent=parent.canonicalize()?;if abs_parent.starts_with(&source){return Err(bad("output inside source"));}
    let mut paths=Vec::new();walk(&source,&source,&mut paths)?;paths.sort_by(|a,b|a.0.as_bytes().cmp(b.0.as_bytes()));
    let ix:usize=paths.iter().map(|p|RECORD+p.0.len()).sum();if ix>MAX_INDEX{return Err(bad("index too large"));}
    let tmp=temp_path(parent);let mut out=OpenOptions::new().write(true).create_new(true).open(&tmp)?;
    let result=(||{out.seek(SeekFrom::Start((HEADER+ix) as u64))?;let mut entries=Vec::new();let mut links=BTreeMap::new();let mut offset=0u64;let mut buf=vec![0u8;CHUNK];
        for (name,path,meta) in paths{let mode=meta.mode()&0o777;let mut length=0u64;let mut crc=!0u32;let kind;
            if meta.is_dir(){kind=DIR;}else if meta.is_file(){kind=FILE;let mut inp=File::open(&path)?;let current=inp.metadata()?;if !current.is_file()||current.dev()!=meta.dev()||current.ino()!=meta.ino(){return Err(bad("source changed"));}loop{let n=inp.read(&mut buf)?;if n==0{break;}out.write_all(&buf[..n])?;crc=update(crc,&buf[..n]);length=length.checked_add(n as u64).ok_or_else(||bad("overflow"))?;}if length!=meta.len(){return Err(bad("source changed size"));}}
            else if meta.file_type().is_symlink(){kind=LINK;let target=fs::read_link(&path)?.into_os_string().into_string().map_err(|_|bad("non-UTF8 link"))?;if !str_ok(&target){return Err(bad("invalid link"));}out.write_all(target.as_bytes())?;length=target.len() as u64;crc=update(crc,target.as_bytes());links.insert(name.clone(),target);}
            else{return Err(bad("special files unsupported"));}
            entries.push(Entry{kind,mode,path:name,offset,length,crc:!crc});offset=offset.checked_add(length).ok_or_else(||bad("overflow"))?;
        }
        if entries.iter().filter(|e|e.kind==LINK).map(|e|e.length).sum::<u64>()>8*1024*1024{return Err(bad("link data too large"));}
        validate(&entries,&links)?;out.seek(SeekFrom::Start(0))?;out.write_all(MAGIC)?;out.write_all(&(entries.len() as u32).to_le_bytes())?;out.write_all(&0u32.to_le_bytes())?;out.write_all(&(ix as u64).to_le_bytes())?;out.write_all(&offset.to_le_bytes())?;
        for e in entries{out.write_all(&[e.kind,0,0,0])?;out.write_all(&e.mode.to_le_bytes())?;out.write_all(&(e.path.len() as u32).to_le_bytes())?;out.write_all(&e.offset.to_le_bytes())?;out.write_all(&e.length.to_le_bytes())?;out.write_all(&e.crc.to_le_bytes())?;out.write_all(e.path.as_bytes())?;}
        out.sync_all()?;fs::hard_link(&tmp,dest)
    })();drop(out);let _=fs::remove_file(&tmp);result
}
fn main_result()->Result<()>{let a:Vec<String>=env::args().collect();match a.get(1).map(String::as_str){
    Some("pack") if a.len()==4=>pack(Path::new(&a[2]),Path::new(&a[3])),
    Some("list") if a.len()==3=>{let im=Image::open(Path::new(&a[2]))?;for e in im.entries{println!("{}\t{}\t{}",e.kind,e.length,e.path);}Ok(())},
    Some("verify") if a.len()==3=>{let mut im=Image::open(Path::new(&a[2]))?;im.verify()?;println!("FMG verified: {} entries",im.entries.len());Ok(())},
    Some("unpack") if a.len()==4=>Image::open(Path::new(&a[2]))?.unpack(Path::new(&a[3])),
    Some("cat") if a.len()==4=>Image::open(Path::new(&a[2]))?.cat(&a[3]),
    _=>Err(bad("usage: fmgfs pack DIR IMAGE | list IMAGE | verify IMAGE | unpack IMAGE DIR | cat IMAGE PATH"))}}
fn main(){if let Err(e)=main_result(){eprintln!("fmgfs: {e}");std::process::exit(1);}}
#[cfg(test)]
mod tests{use super::*;#[test]fn crc_known(){assert_eq!(!update(!0,b"123456789"),0xcbf43926);}#[test]fn crc_chunks(){let b:Vec<u8>=(0..4097).map(|i|(i*13) as u8).collect();for n in 0..b.len(){let mut slow=!0u32;for &x in &b[..n]{slow=(slow>>8)^CRC[0][((slow^x as u32)&255) as usize];}assert_eq!(update(!0,&b[..n]),slow);}}#[test]fn paths(){assert!(path_ok("Contents/MacOS/firefox").is_ok());for p in ["../x","/x","a//b","a/./b","a\\b"]{assert!(path_ok(p).is_err());}}#[test]fn roundtrip(){let root=temp_path(&env::temp_dir());fs::create_dir(&root).unwrap();let src=root.join("src");fs::create_dir(&src).unwrap();fs::write(src.join("a"),b"hello").unwrap();symlink("a",src.join("b")).unwrap();let p=root.join("t.fmg");pack(&src,&p).unwrap();let mut im=Image::open(&p).unwrap();im.verify().unwrap();let dst=root.join("out");im.unpack(&dst).unwrap();assert_eq!(fs::read(dst.join("b")).unwrap(),b"hello");fs::remove_dir_all(root).unwrap();}}
