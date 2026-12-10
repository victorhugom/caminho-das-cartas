import sys
def rw(p,f):
    s=open(p,encoding='utf-8',newline='').read(); crlf='\r\n' in s; s=f(s.replace('\r\n','\n'))
    open(p,'w',encoding='utf-8',newline='').write(s.replace('\n','\r\n') if crlf else s)
def r(s,old,new,count=1):
    assert s.count(old)==count,(old[:80],s.count(old)); return s.replace(old,new)
