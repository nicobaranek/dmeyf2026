# Leo exclusivamente los tipos XDR que aparecen en los metadatos archivados.
# No uso esta rutina para entrenar ni para modificar los objetos RDS originales.
import gzip, struct
from pathlib import Path
class RDS:
 def __init__(self,path):
  b=path if isinstance(path, bytes) else Path(path).read_bytes();self.b=gzip.decompress(b) if b[:2]==b'\x1f\x8b' else b;self.p=2;self.refs=[]
  assert self.b[:2]==b'X\n';v=self.i();self.i();self.i();assert v==3;self.take(self.i())
 def take(self,n):
  assert n>=0 and self.p+n<=len(self.b),(self.p,n,len(self.b));b=self.b[self.p:self.p+n];self.p+=n;return b
 def i(self):return struct.unpack('>i',self.take(4))[0]
 def obj(self):
  f=self.i();t=f&255; attr=bool(f&512);tag=bool(f&1024)
  if t==254 or t==0:return None
  if t==255:return self.refs[((f>>8) or self.i())-1]
  if t==1:
   o=self.obj();self.refs.append(o);return o
  if t==2:
   a=self.obj() if attr else None; key=self.obj() if tag else None; value=self.obj();tail=self.obj();return [(key,value)]+(tail or [])
  if t==9:
   n=self.i();return self.take(n).decode('utf8') if n>=0 else None
  if t in (10,13,14,16,19):
   n=self.i();assert n>=0 and n<10000000,(t,n)
   if t in (10,13):
    v=[self.i() for _ in range(n)];v=[None if x==-2147483648 else bool(x) if t==10 else x for x in v]
   elif t==14:v=list(struct.unpack('>'+str(n)+'d',self.take(8*n)))
   else:v=[self.obj() for _ in range(n)]
   if attr:
    a=dict(self.obj() or []);names=a.get('names');
    if names is not None:
     if isinstance(names,str):names=[names]
     assert len(names)==len(v),(names,len(v));return dict(zip(names,v))
   return v[0] if n==1 and t!=19 else v
  raise ValueError((t,f,self.p,self.b[self.p:self.p+30].hex()))
 def read(self):
  o=self.obj();assert self.p==len(self.b),(self.p,len(self.b));return o
