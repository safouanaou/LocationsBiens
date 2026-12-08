#!/usr/bin/env python3
"""Static PE inspection. Never loads or executes the supplied binaries."""
from pathlib import Path
import hashlib, json, re, struct, zipfile
ROOT=Path(__file__).resolve().parents[1]
def inspect(data):
 if data[:2]!=b'MZ': raise ValueError('Not PE/MZ')
 pe=struct.unpack_from('<I',data,0x3c)[0]
 if data[pe:pe+4]!=b'PE\0\0': raise ValueError('Invalid PE signature')
 machine,nsections=struct.unpack_from('<HH',data,pe+4)
 opts=struct.unpack_from('<H',data,pe+20)[0]; opt=pe+24
 magic=struct.unpack_from('<H',data,opt)[0]
 sect=opt+opts; sections=[]
 for i in range(nsections):
  size,va,rawsize,rawptr=struct.unpack_from('<IIII',data,sect+i*40+8)
  sections.append((va,max(size,rawsize),rawptr))
 def offset(rva):
  for va,size,raw in sections:
   if va<=rva<va+size: return raw+rva-va
  if rva<opt: return rva
  raise ValueError('RVA out of bounds')
 dirs=opt+(112 if magic==0x20b else 96)
 import_rva=struct.unpack_from('<I',data,dirs+8)[0]
 imports=[]
 if import_rva:
  pos=offset(import_rva)
  while any(data[pos:pos+20]):
   name_rva=struct.unpack_from('<I',data,pos+12)[0]; name=offset(name_rva)
   imports.append(data[name:data.index(b'\0',name)].decode('ascii')); pos+=20
 return {'sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data),
 'machine':hex(machine),'architecture':{0x8664:'Windows x64',0x14c:'Windows x86',0xaa64:'Windows ARM64'}.get(machine,'unknown'),
 'pe_magic':hex(magic),'imports':imports,
 'embedded_5_6_version_strings':sorted({s.decode() for s in re.findall(rb'5\.6\.\d+',data)})}
if __name__=='__main__':
 dll=ROOT/'Librairie-DLL/libmysql.dll'
 archive=ROOT/'PremieresConnexionDB/Lazarus_InterfaceConnexionBasiqueCode_DLL56.zip'
 result={'provided_dll':inspect(dll.read_bytes())}
 with zipfile.ZipFile(archive) as z:
  prefix='Lazarus_InterfaceConnexionBasique+Code_DLL56/'
  result['starter_dll']=inspect(z.read(prefix+'libmysql.dll'))
  result['starter_exe']=inspect(z.read(prefix+'project1.exe'))
 result['same_dll']=result['provided_dll']['sha256']==result['starter_dll']['sha256']
 assert result['same_dll'] and result['provided_dll']['machine']=='0x8664'
 assert result['provided_dll']['sha256']=='c97ef5cfce9b651ac720486b7070b1e08e084a7f70aa69557b4d4b98808b0026'
 print(json.dumps(result,ensure_ascii=False,indent=2))
