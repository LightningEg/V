# The three logos and icons of 2026-12-24 (camp, tower, ring), all shapes drawn here. The word is set in Lilita One (SIL OFL,
# npm @fontsource/lilita-one) and written as outlines, so the font itself is not shipped.
# python3 tools/assets/make_logo.py OUT_DIR lilita-one-latin-400-normal.woff2; in use: icon_tower.svg, logo_tower.svg
import math,sys,os
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
D=sys.argv[1]; F=sys.argv[2]
font=TTFont(F); gs=font.getGlyphSet(); cmap=font.getBestCmap(); U=font['head'].unitsPerEm
def word(text,size,cx,base,track=0.02,arc=0.0):
    s=size/U; adv=[gs[cmap[ord(c)]].width*s+track*size for c in text]; W=sum(adv)-track*size; x=cx-W/2; out=[]
    for c,a in zip(text,adv):
        mid=x+a/2-cx; rot=arc*mid/(W/2); dy=arc*(mid**2)/(W)*0.9
        r=math.radians(rot); gw=gs[cmap[ord(c)]].width*s
        p=SVGPathPen(gs,lambda v:'%.1f'%v)
        co,si=math.cos(r),math.sin(r)
        # glyph -> scaled/flip about its own middle -> rotated -> moved
        t=(co*s,si*s, si*s,-co*s, x+gw/2-co*gw/2, base+dy-si*gw/2)
        gs[cmap[ord(c)]].draw(TransformPen(p,t)); out.append(p.getCommands()); x+=a
    return ' '.join(out),W
INK='#14261d'
def P(d,fill,stroke=None,w=0,extra=''):
    return f'<path d="{d}" fill="{fill}"'+(f' stroke="{stroke}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"' if stroke else '')+f' {extra}/>'
def C(x,y,r,f,e=''): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}" {e}/>'
def logs(x0,x1,base,h,n,w,tones=('#b9844f','#a87243')):
    out=''
    for i in range(n):
        x=x0+(x1-x0)*i/(n-1); hh=h+(10 if i%2 else 0)
        out+=P(f'M{x-w/2} {base} V{base-hh} Q{x-w/2} {base-hh-4} {x-w/2+3} {base-hh-8} L{x-4} {base-hh-w*0.62} Q{x} {base-hh-w*0.8} {x+4} {base-hh-w*0.62} L{x+w/2-3} {base-hh-8} Q{x+w/2} {base-hh-4} {x+w/2} {base-hh} V{base} Z',tones[i%2],INK,7)
    return out
def pine(x,base,s,c1='#3f8a58',c2='#2f6e47'):
    o=P(f'M{x-6*s} {base} h{12*s} v{-22*s} h{-12*s} Z','#7d5434',INK,6)
    for k,(w,y,h) in enumerate(((44,14,46),(36,42,42),(26,70,38))):
        o+=P(f'M{x-w*s} {base-y*s} Q{x} {base-(y-10)*s} {x+w*s} {base-y*s} L{x+5*s} {base-(y+h)*s} Q{x} {base-(y+h+6)*s} {x-5*s} {base-(y+h)*s} Z',c1 if k%2 else c2,INK,6)
    return o
def tent(cx,base,w,h):
    top=base-h; hw=w/2
    o=f'<clipPath id="tc"><path d="M{cx} {top} Q{cx-hw*0.35} {base-h*0.38} {cx-hw} {base} H{cx+hw} Q{cx+hw*0.35} {base-h*0.38} {cx} {top} Z"/></clipPath><g clip-path="url(#tc)">'
    n=8
    for i in range(n):
        a=cx-hw+w*i/n; b=cx-hw+w*(i+1)/n
        o+=P(f'M{cx} {top-6} L{a} {base} H{b} Z','#e4483a' if i%2==0 else '#fff3dc')
    o+=P(f'M{cx-hw} {base} H{cx+hw} V{base-h*0.10} H{cx-hw} Z','#000','','','opacity="0.12"')+'</g>'
    o+=P(f'M{cx} {top} Q{cx-hw*0.35} {base-h*0.38} {cx-hw} {base} H{cx+hw} Q{cx+hw*0.35} {base-h*0.38} {cx} {top} Z','none',INK,11)
    dw=w*0.15; o+=P(f'M{cx-dw} {base} Q{cx-dw*0.7} {base-h*0.33} {cx} {base-h*0.5} Q{cx+dw*0.7} {base-h*0.33} {cx+dw} {base} Z','#2b1d17',INK,8)
    o+=P(f'M{cx-dw*0.55} {base} Q{cx-dw*0.35} {base-h*0.22} {cx} {base-h*0.32} Q{cx+dw*0.35} {base-h*0.22} {cx+dw*0.55} {base} Z','#ffb84a')
    o+=P(f'M{cx} {top} V{top-58}','none',INK,13)+P(f'M{cx} {top} V{top-58}','none','#d9b06a',5)
    o+=P(f'M{cx+3} {top-58} Q{cx+28} {top-70} {cx+58} {top-50} Q{cx+34} {top-44} {cx+52} {top-24} Q{cx+26} {top-34} {cx+3} {top-24} Z','#ffd35c',INK,7)
    return o
GR='''<defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2d6a5a"/><stop offset="1" stop-color="#7fc09a"/></linearGradient>
<linearGradient id="dusk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#17324a"/><stop offset="1" stop-color="#3f7f86"/></linearGradient>
<radialGradient id="sun"><stop offset="0" stop-color="#ffe9a3"/><stop offset="1" stop-color="#ffc04d"/></radialGradient>
<radialGradient id="glow"><stop offset="0" stop-color="#ffd976" stop-opacity="0.95"/><stop offset="1" stop-color="#ffd976" stop-opacity="0"/></radialGradient>
<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff6dd"/><stop offset="0.55" stop-color="#ffe2a0"/><stop offset="1" stop-color="#f5b545"/></linearGradient>
<linearGradient id="earth" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2f5a42"/><stop offset="1" stop-color="#1c3a2b"/></linearGradient>
<clipPath id="card"><rect width="512" height="512" rx="116"/></clipPath><clipPath id="disc"><circle cx="256" cy="256" r="236"/></clipPath></defs>'''
def camp():
    return '<rect width="512" height="512" fill="url(#sky)"/>'+C(256,232,168,'url(#sun)')+P('M0 352 Q120 300 256 334 T512 322 V512 H0 Z','#4f9a5c')+pine(74,392,1.25)+pine(440,392,1.25)+tent(256,404,300,214)+P('M0 408 Q256 384 512 408 V512 H0 Z','#3a7d4c')+logs(34,478,520,66,11,44)
def tower():
    o='<rect width="512" height="512" fill="url(#dusk)"/>'+C(256,206,230,'url(#glow)')+P('M392 66 A32 32 0 1 0 424 104 A26 26 0 0 1 392 66 Z','#fff3d0')+P('M0 420 Q256 372 512 420 V512 H0 Z','#2f6e47')
    o+=pine(78,452,1.15)+pine(436,452,1.15)
    for a,b in ((186,150),(326,362)): o+=P(f'M{a} 262 L{b} 478','none',INK,36)+P(f'M{a} 262 L{b} 478','none','#a87243',22)
    o+=P('M176 330 L344 428 M336 330 L168 428','none',INK,26)+P('M176 330 L344 428 M336 330 L168 428','none','#b9844f',13)
    o+=P('M178 172 H334 V252 H178 Z','#ffcf63',INK,11)+P('M256 172 V252','none',INK,9)
    o+=P('M142 238 H370 Q380 238 380 248 V280 Q380 290 370 290 H142 Q132 290 132 280 V248 Q132 238 142 238 Z','#b9844f',INK,11)+P('M180 240 V288 M232 240 V288 M280 240 V288 M332 240 V288','none',INK,6)
    o+='<clipPath id="rf"><path d="M256 66 L394 170 Q400 182 386 182 H126 Q112 182 118 170 Z"/></clipPath><g clip-path="url(#rf)">'
    for i in range(8): o+=P(f'M256 40 L{112+36*i} 190 H{112+36*(i+1)} Z','#e4483a' if i%2==0 else '#fff3dc')
    o+='</g>'+P('M256 66 L394 170 Q400 182 386 182 H126 Q112 182 118 170 Z','none',INK,12)
    return o+P('M256 66 V26','none',INK,12)+P('M259 24 Q284 14 312 32 Q290 38 304 56 Q280 46 259 56 Z','#ffd35c',INK,7)
def ring():
    o='<rect width="512" height="512" fill="url(#earth)"/>'+C(256,256,196,'#14261d','opacity="0.45"')
    n=18
    o+=C(256,256,140,'#6bab63')+C(256,256,120,'url(#glow)')
    for i in range(n):
        a=2*math.pi*i/n-math.pi/2; x=256+174*math.cos(a); y=256+174*math.sin(a)
        o+=C(round(x,1),round(y,1),32,'#a87243' if i%2 else '#b9844f',f'stroke="{INK}" stroke-width="8"')+C(round(x,1),round(y,1),18,'#e3b57a')+C(round(x,1),round(y,1),9,'#c48d55')
    o+=P('M186 336 L326 300 M326 336 L186 300','none',INK,36)+P('M186 336 L326 300 M326 336 L186 300','none','#8a5a35',22)
    o+=P('M256 146 Q276 190 310 220 Q340 254 324 294 Q306 326 256 326 Q206 326 188 294 Q174 252 206 222 Q214 240 226 242 Q222 190 256 146 Z','#e4483a',INK,11)
    return o+P('M258 204 Q272 236 290 256 Q304 284 288 302 Q274 314 256 314 Q234 314 222 300 Q210 276 230 254 Q236 266 244 266 Q240 236 258 204 Z','#ffb33d')+P('M258 262 Q274 280 270 296 Q266 308 256 308 Q244 308 242 296 Q240 280 258 262 Z','#fff0b8')
MARK={'camp':camp,'tower':tower,'ring':ring}
def svg(w,h,body): return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{GR}{body}</svg>'
def wordmark(cx,base,size,arc):
    d,W=word('OUTPOST',size,cx,base,0.03,arc)
    return P(d,INK,INK,size*0.2)+f'<g transform="translate(0,{size*0.05})">'+P(d,INK,INK,size*0.2)+'</g>'+P(d,'#c47a2c','#c47a2c',size*0.03,f'transform="translate(0,{size*0.035})"')+P(d,'url(#gold)')
for k,f in MARK.items():
    open(f'{D}/icon_{k}.svg','w').write(svg(512,512,f'<g clip-path="url(#card)">{f()}</g>'))
    open(f'{D}/logo_{k}.svg','w').write(svg(900,700,f'<circle cx="450" cy="262" r="262" fill="{INK}"/><circle cx="450" cy="262" r="250" fill="#ffe2a0"/><g transform="translate(194,6)"><g clip-path="url(#disc)">{f()}</g></g>'+wordmark(450,640,186,0)))
