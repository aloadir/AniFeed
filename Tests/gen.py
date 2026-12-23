# Test-only: expand properties for the old Linux Objective-C runtime.
import re, sys
out=sys.argv[1]
h=open('../App/AFCore.h').read(); m=open('../App/AFCore.m').read()
ext=re.search(r'@interface AFFeedParser \(\)\n(.*?)@end\n',m,re.S)
m=m.replace(ext.group(0),'')
h=h.replace('@interface AFFeedParser : NSObject <NSXMLParserDelegate>\n','@interface AFFeedParser : NSObject <NSXMLParserDelegate>\n'+ext.group(1))
def done(h,m,classes,name):
    for c in classes:
        b=re.search(r'@interface %s : NSObject.*?\n(.*?)@end'%c,h,re.S)
        iv=[];sy=[]
        for t,names in re.findall(r'@property \([^)]*\) (\w+)\s*(.*?);',b.group(1)):
            for n in names.split(','):
                n=n.strip(); st='*' if n[0]=='*' else ''; n=n.strip('* ')
                iv.append(f'{t} {st}_{n};'); sy.append(f'@synthesize {n}=_{n};')
        h=re.sub(r'(@interface %s : NSObject[^\n]*)\n'%c, lambda x:x.group(1)+' {'+' '.join(iv)+'}\n',h,count=1)
        m=re.sub(r'@implementation %s\n'%c,lambda x:x.group(0)+' '.join(sy)+'\n',m,count=1)
    open(f'{out}/{name}.h','w').write(h); open(f'{out}/{name}.m','w').write(m)
done(h,m,['AFPiece','AFItem','AFItemFilter','AFFeedParser'],'AFCore')
done(open('../App/AFMal.h').read(),open('../App/AFMal.m').read(),['AFSeason','AFAnime','AFMalFilter'],'AFMal')
done(open('../App/AFHistory.h').read(),open('../App/AFHistory.m').read(),['AFWatch'],'AFHistory')
open(f'{out}/test.m','w').write(open('test.m').read())
