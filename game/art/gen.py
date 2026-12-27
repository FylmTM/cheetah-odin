"""The art of Arena Survivors. All graphics and audio synthesized locally."""
from pathlib import Path
import math, wave, struct, random, json, os
from PIL import Image, ImageDraw, ImageColor, ImageOps

HERE = Path(__file__).resolve().parent
os.makedirs(HERE/'../.build/art', exist_ok=True)
os.chdir(HERE/'../.build/art')
for folder in ('sprites','sfx'):
    Path(folder).mkdir(exist_ok=True)
sizes = {}
def group(names, w=16,h=16):
    for n in names.split():
        name, _, count = n.partition(':')
        for k in range(int(count or '1')):
            sizes[name+(str(k) if count else '')] = (w,h)
for i in range(4):
    group(f'player{i}_idle:2 player{i}_walk:4 player{i}_down')
group('bat:4 slime:4 skeleton:4 ghoul:4 blade:4 puff:4')
group('ogre:4 ring:4',32,32)
group('bolt:2 gem_small gem_mid gem_big heart magnet spark:3 cursor',8,8)
group('shadow_small',16,8)
group('shadow_big',32,12)
group('floor:6 wall_top wall_front wall_left wall_right wall_corner prop_bones prop_rock prop_mushroom')
group('pillar',16,32)
group('icon_damage icon_rate icon_multishot icon_speed icon_blade icon_magnet icon_health icon_pierce')
group('panel panel_hot',24,24)
group('white',4,4)
for i in range(32,127):
    group(f'glyph_{i}',6,8)

def sheet(images):
    atlas=Image.new('RGBA',(256,256))
    font=Image.new('RGBA',(96,48))
    rects={}
    x=y=2
    row=0
    for name in sorted(sizes,key=lambda n:-sizes[n][1]):
        w,h=sizes[name]
        im=images[name]
        assert im.size==(w,h)
        if x+w+2>256:
            x,y,row=2,y+row+4,0
        assert y+h+2<=256
        atlas.paste(im,(x,y))
        # Extrude columns first, then copy full expanded rows including the corners.
        for u,dx in ((0,-1),(w-1,1)):
            atlas.paste(im.crop((u,0,u+1,h)),(x+u+dx,y))
        for v,dy in ((0,-1),(h-1,1)):
            atlas.paste(atlas.crop((x-1,y+v,x+w+1,y+v+1)),(x-1,y+v+dy))
        rects[name]=[x,y,w,h]
        if name.startswith('glyph_'):
            idx=int(name[6:])-32
            font.paste(im,(6*(idx%16),8*(idx//16)))
        else:
            im.save(f'sprites/{name}.png')
        row=max(row,h)
        x+=w+4
    atlas.save('atlas.png')
    font.save('font.png')
    Path('atlas.json').write_text(json.dumps(dict(size=atlas.size,frames=rects),separators=(',',':')),encoding='ascii')
    Path('atlas.txt').write_bytes(('@size 256 256\n'+''.join(n+' '+' '.join(map(str,r))+'\n' for n,r in rects.items())).encode())
    return {n:atlas.crop((x,y,x+w,y+h)) for n,(x,y,w,h) in rects.items()}

def sound(name,values):
    peak=max(map(abs,values))
    with wave.open(f'sfx/{name}.wav','wb') as out:
        out.setparams((1,2,44100,0,'NONE',''))
        out.writeframes(struct.pack(f'<{len(values)}h',*(round(v*11626/peak) for v in values)))

# Stone, ivory, flame, brass, tide, leaf, orchid.
colors = {
    'k':'101021', 'd':'191a31', 'n':'22243e', 'f':'292d48', 'g':'303651',
    'h':'3a4260', 's':'505979', 'a':'7682a0', 'b':'afb9cc', 'i':'e4dfce',
    'w':'fff8dc', 'W':'ffffff',
    'v':'592242', 'r':'ac3051', 'R':'f44959', 'P':'ff9382',
    'o':'8e493b', 'O':'df783a', 'y':'ffbc40', 'Y':'fff38b',
    'l':'2b408c', 'B':'2869e5', 'C':'49bdff', 'I':'adffff',
    't':'17505b', 'u':'16846e', 'G':'3ad477', 'L':'c2fa79',
    'm':'462765', 'p':'8144ad', 'V':'c072ef', 'F':'ffb5f0',
}
pal={k:ImageColor.getrgb('#'+v)+(255,) for k,v in colors.items()}
pal.update({'.':(0,0,0,0),'z':(0,0,0,255)})
def ink(c):
    return pal[c] if isinstance(c,str) else c

class Art:
    def __init__(self,w=16,h=16,bg='.'):
        self.im=Image.new('RGBA',(w,h),ink(bg))
        self.d=ImageDraw.Draw(self.im)
    def dot(self,x,y,c):
        self.d.point((x,y),ink(c))
    def line(self,x,y,u,v,c,width=1):
        self.d.line((x,y,u,v),ink(c),width)
    def box(self,x,y,u,v,c):
        self.d.rectangle((x,y,u,v),ink(c))
    def oval(self,x,y,u,v,c):
        self.d.ellipse((x,y,u,v),ink(c))
    def stamp(self,x,y,rows,keys=''):
        remap=dict(zip('1234',keys))
        for j,row in enumerate(rows.split()):
            for i,c in enumerate(row):
                if c!='.':
                    self.dot(x+i,y+j,remap.get(c,c))
    def outline(self,c='k'):
        src=self.im.copy()
        for dx,dy in ((0,-1),(-1,0),(1,0),(0,1)):
            self.im.paste(ink(c),(dx,dy,dx+src.width,dy+src.height),src.getchannel('A'))
        self.im.alpha_composite(src)
    def save(self,name,edge=False):
        if edge: self.outline()
        assert name in sizes and name not in images, name
        images[name]=self.im
images={}

def heroes():
    for idx,keys in enumerate(('lBCI','vrRP','tuGL','oOyY')):
        for frame in range(6):
            walk=frame-2
            bob=[0,1,1,0,1,0][frame]
            a=Art()
            # Boots and trailing cape.
            for x,y in [[(5,14),(9,14)],[(5,14),(9,14)],[(3,13),(10,14)],
                        [(6,13),(8,14)],[(11,13),(3,14)],[(7,14),(6,13)]][frame]:
                a.stamp(x,y-1,'os oo')
                a.dot(x+2,y,'o')
            a.stamp([2,2,1,0,1,0][frame],8+bob,[
                '...321 ..3321 .33221 .32211 22111',
                '...321 ..3221 .33221 32211',
                '..33221 .332221 221221 1..11',
                '..332221 33222211 .212111 1..11',
                '...3221 .333221 321221 .1.11',
                '...32221 33222211 .221111 1..11'][frame],keys)
            a.stamp(5,8+bob,'..k11 .32221 322221 21yy11 12111' if not bob else '..k11 .32221 322221 21yy11',keys)
            # Hunched hood, swept peak, brass star and shining eyes.
            a.stamp(1,bob+1,'''
.....3333
...344332
..33223322
..21.322221
....3222221
..333yyyyoo1
.433333322222
...21kkkkkk1
...11kYkkYk
....12YkkYk
.....33y22
''',keys)
            a.dot(3,bob+5,'y')
            a.dot(3,bob+6,'Y')
            a.dot(9,bob+6,'Y')
            a.dot(5,bob+10,'Y')
            a.stamp(12,5+(frame%2),'..I .IC .Bk .y .o .O .o .o .o')
            a.stamp(11,11+bob,'1yo 1o',keys)
            a.save(f'player{idx}_'+('idle'+str(frame) if frame<2 else 'walk'+str(walk)),True)
        a=Art()
        a.stamp(1,6,'''
.........33
.........3433
..o.....k3y432
.oo..33kk3y322
.o133321Y3y321
..o32211k3y21
.oo121k1Y321.1
...11111k21
.ICyooooooo''',keys)
        a.save(f'player{idx}_down',True)

def enemies():
    for j in range(4):
        a=Art()
        y=[6,5,4,5][j]
        wing=['''v....r
                  rR..r
                  rPRRr
                  .rRRr
                  .vrvrv
                  ...v.v''',
              '''.rRRr
                 rPrrRr
                 v..vrR
                 ....vr
                 .....v''',
              '''....rr
                 ..rRRr
                 .rPRrv
                 .Rrvv
                 rv.v
                 v''',
              '''...rRr
                 .rRPRr
                 Rrrrvv
                 r..v.v'''][j]
        off=[-4,-1,1,0][j]
        for x0,direction in ((1,1),(14,-1)):
            for dy,row in enumerate(wing.split()):
                for dx,c in enumerate(row):
                    if c!='.': a.dot(x0+dx*direction,y+off+dy,c)
        a.stamp(5,y-2,'p....p VF..pV .VVVpp pVpkpm .mYkYk .rikki ..v.v')
        a.save('bat'+str(j),True)
        a=Art()
        w,h=[(12,9),(14,7),(10,11),(11,9)][j]
        x=(16-w)//2
        y=15-h-[0,0,1,2][j]
        a.oval(x,y,x+w-1,y+h-1,'t')
        a.oval(x,y,x+w-2,y+h-3,'u')
        a.oval(x+1,y,x+w-3,y+h-4,'G')
        a.oval(x+1,y+1,x+3,y+2,'L')
        a.dot(x+2,y+1,'w')
        a.dot(x+4,y,'L')
        a.oval(x,y+h-4,x+w-1,y+h-1,'t')
        a.dot(x+1,y+h-4,'G')
        a.dot(x+w-3,y+h-3,'t')
        a.line(x+2,y+h-3,x+w-3,y+h-3,'u')
        a.line(x+1,y+h-2,x+3,y+h-2,'G')
        a.stamp(x+w-7,y+h//2-1,'k...k k...k ..t')
        a.save('slime'+str(j),True)
        a=Art()
        y=j%2
        a.stamp(4,1+y,'''
..iiii
.iwwwii
iwwwwiib
ibiiwiii
bikkikki
.bkkikki
..iikii
...i.ii''')
        a.stamp(3,8+y,'..bRrvv .b.i..i .bibi.b i..b...i ...b')
        a.stamp(1,8+y,['..RRr rRr .v','r.RRr .Rr .v','..RRr .Rr v','rRRRr .rr .v'][j])
        a.stamp(10,6+y,'....i ...ib ..ib .ab .o o')
        a.dot(12,10+y,'w')
        for x,t in [[(4,14),(10,14)],[(6,14),(9,13)],[(10,13),(4,14)],[(6,13),(8,14)]][j]:
            a.line(7,11+y,x,t-1,'b')
            a.stamp(x,t-1,'i ib')
        a.save('skeleton'+str(j),True)
        a=Art()
        y=[1,0,1,2][j]
        a.stamp(2,1+y,'''
....VVV
..VVFVVV
.pVVVpppp
.pVVpkkkm
.pVpkkCkC
.pVpkmIkI
.pVppkkk
.VppVppmp
VpppVVpmmp
ppmpVppmmp
pm.pppm.m
m..ppmm''')
        a.stamp(10,[6,5,6,7][j]+y,'....F ..VV pVVp .p..V')
        a.stamp(3,8+y,'.p .VFVV ...FV ...V')
        a.stamp(3,12+y,['p..pp.m p.ppm .pm','..ppm .ppm pp p','...ppp ..mp.p .p','..pp..m .mm'][j])
        a.save('ghoul'+str(j),True)

def ogres():
    for j in range(4):
        a=Art(32,32)
        y=[1,0,2,0][j]
        # Swinging, iron-bound club behind the far arm.
        for x,t in [[(6,30),(19,30)],[(10,28),(17,30)],[(18,29),(6,30)],[(8,30),(15,28)]][j]:
            a.stamp(x,t-7,'''
..ooooo
.OOOOoo
.ooOooo
.rrrvvv
.ysssss
.aooovo
.ooOPOOP
.oooOOOoo''')
        a.stamp(24,2+y,'''
....b
...sia
..aaass
..sooos
..oOooa
..yOooa
..oOooa
.iaaaas
.aooos
.sOooo
.aooo
aibbs
.sa
.o
.o
.o
oo
o''')
        a.oval(5,y+9,24,y+24,'v')
        a.oval(4,y+8,23,y+21,'o')
        a.oval(6,y+9,23,y+20,'O')
        a.stamp(8,y+13,'''
OOOoooOOOOOOOOo
OOOoooooooOoooov
oooOOOOOOOPPOOoo
ooOOOOOOOPPOOOoo
vooOOOOOOOOOOOoo
vooOOOooOOOOOoo
vvoooOOOOOOOooo
vvvvvooooooovvv
sssdddddsssyyyss
dooOooovvvoyoyvv
dooOooooovvyyyvv
.vvvooovvvooov''')
        a.stamp(7,y+1,'''
.....vvvvvv
.i..vRRRRRrrv....i
.ibvRPPPRRRrrv..ib
.wwbRRRRRRRrrv.iib
..ibROOOOOOoorbia
..vORPPPOOOOOooov
rroOROOOOROOOooor
.orOovvvvooovvvo
..rOokYYkookYYko
..vooovvoOOOovoov
...iooPPOooOOOoi
...wivvvvvvvvviw
...ibkikkikkikbi
...oiooooooooobo
....oOOOOOPOOoo
......oooooooo''')
        a.stamp(22,y+15,'..OOOoo .OPPOOoo .OOoooOO ..ooooo ...voo')
        swing=[0,2,3,1][j]
        a.stamp(1+swing,y+9,'''
...i...i
...ib.ib
..saiibas
.sibbbaaas
.aassssssh
.syyssssys
.oOOOOOoo
OPPOOOOoo
OPOOOOoov
OOOooooov
oOOossssv
ossaaabbs
.syysssas
.ooOOOOoo
.oOPPOOoo
.ooOoOoOo
..oooooo''')
        a.save('ogre'+str(j),True)

def loot():
    for name,ramp in zip(('small','mid','big'),('lBCI','tuGL','vrRP')):
        a=Art(8,8)
        a.stamp(1,1,['..4 .4W3 4W432 34221 .321 ..1',
                     '..44 .4W43 4W4332 343221 .3221 ..11',
                     '.4444 4W4333 W44332 343221 .3211 ..11'][('small','mid','big').index(name)],ramp)
        a.save('gem_'+name,True)
    for n,rows in {
        'heart':'PP..RR PwPRRR PRRRRr .RRRr. ..Rr',
        'magnet':'wi..wi PR..Rr RR..Rr RR..Rr .RRRr ..rr',
        'cursor':'..ww ..wb ww..ww wb..bb ..wb ..wb',
        'bolt0':'...II ..IWWI CIWWWIC .CIWIC ...CC',
        'bolt1':'..II .IWWI .WWWWIC ICWWIC ..CC'
    }.items():
        a=Art(8,8)
        a.stamp(0 if 'bolt' in n else 1,1,rows)
        if 'bolt' in n:
            a.dot(7,3,'I')
            a.dot(0,3,'B')
            a.dot(1,3,'C')
        a.save(n,not n.startswith('bolt'))
    a=Art()
    a.stamp(2,1,'''
.........www
........wIwb
.......wIwb
......wIwb
.....wIwb
....wIwb
.y.wIwb
.YyIwb
..oyb
..oyy
.Oo.oyy
yo
''')
    a.dot(1,13,'Y')
    a.outline()
    for j in range(4):
        images['blade'+str(j)]=a.im.rotate(-90*j)

def fx():
    for j in range(4):
        a=Art()
        for k in range(7):
            angle=math.tau*k/7+.22*j
            r=[2,4,5,7][j]
            x,y=round(7.5+r*math.cos(angle)),round(7.5+r*math.sin(angle))
            d=[2,3,2,1][j]-(k%2)
            if d==0:
                a.dot(x,y,'i')
            else:
                a.oval(x-d,y-d,x+d,y+d,['b','a','s','h'][j])
                a.oval(x-d,y-d,x+d-1,y+d-1,['w','i','b','a'][j])
        a.save('puff'+str(j))
        a=Art(32,32)
        r=[5,9,13,15][j]
        for x in range(32):
            for y in range(32):
                dr=math.hypot(x-15.5,y-15.5)-r
                if -2.25<dr<1 and (j!=3 or abs(math.sin(math.atan2(y-15.5,x-15.5)*4))<.67):
                    col='y' if dr<-.5 else 'Y' if dr<0 else 'w'
                    a.dot(x,y,ink(col)[:3]+((85 if dr<-1 else 235)-j*17,))
        for k in range(4):
            t=math.pi*(.5*k+j*.08)
            x,y=round(15.5+math.cos(t)*r),round(15.5+math.sin(t)*r)
            a.line(x-2,y,x+2,y,'Y')
            a.line(x,y-3,x,y+3,'Y')
            a.box(x-1,y-1,x+1,y+1,'w')
        a.save('ring'+str(j))
    for j in range(3):
        a=Art(8,8)
        a.stamp(0,0,['...w ...Y ..YwY wYwwwYw ..YwY ...Y ...w',
                     '.Y....Y ..w..w ...ww ..wwww ..wwww ...ww ..Y..Y .y....y',
                     'y.....Y .....Y . . . . .Y....y y'][j])
        a.save('spark'+str(j))
    for name in ('shadow_small','shadow_big'):
        w,h=sizes[name]
        a=Art(w,h)
        for x in range(w):
            for y in range(h):
                r=((2*x+1-w)/w)**2+((2*y+1-h)/h)**2
                a.dot(x,y,(0,0,0,round(max(0,1-r)**.8*155)))
        a.save(name)

def icons():
    shapes={
        'damage':'''......y
.....yY
..y..YYy..O
..Yy.YwYy.O
..YyyYwYYyO
.OYyywwwYyOr
.OYYYwwwwYOr
.OYYwwwwwYyr
.rOYYwwwYyOr
..rOyYwYyOr
...rOyyyOr
.....rrr''',
        'rate':'''.....YYYYYYY
....YwwwwwY
...YwwwwwY
..YwwwwwY
.YwwwwwYYYYY
YYYYwwwwwwY
...YwwwwwY
....YwwwY
...YwwY
..YwY
.YY
Y''',
        'multishot':'''.....IIIC
.......WW
......IWC
.....IC.C
....C.....I
..........WI
CIIIIWWWWWWWI
..........WI
....C.....I
.....IC.C
......IWC
.......WW
.....IIIC''',
        'speed':'''........LLLGG
.......LwwGGu
..III..LGGGu
...IICLLLGGG
.....GLLGGuu
ICCC.GGGGu
...CLGGGuGG
.C.LGuuuuGGL
..GGGGGGGLLL
..tyyyyyyyyo
..tooo..ooo''',
        'health':'''..PP..PPRR
.PwwPRRRRRr
PwPRRwwRRRRr
PPRRRwwRRRRr
RRRwwwwwwRRr
rRRwwwwwwRrr
.rRRRwwRRrr
..rRRwwRrr
...rRRRrr
....rRrr
.....rr''',
        'magnet':'''iwwb....iwwb
wiib....wiib
bbbb....bbbb
PPRr....CCBl
PPRr....CCBl
PRRr....CCBl
PRRr....CBBl
RRRr....BBBl
.RRRrrrrBBBl
.rRRRRRBBBl
..rRRRRBBl
...vrrlll''',
        'pierce':'''...a..a..a
...b..b..b
...s..s..s
...b..b..b.Y
...s..s..s.YY
YYYYYYYYYYYYwY
wwwwwwwwwwwwwwY
...s..s..s.YY
...b..b..b.Y
...s..s..s
...b..b..b
...a..a..a'''}
    for n,rows in shapes.items():
        a=Art()
        a.stamp((16-max(map(len,rows.split())))//2,(16-len(rows.split()))//2,rows)
        a.save('icon_'+n,True)
    a=Art()
    a.stamp(2,2,'..C......C .B........C C..........I B I..........I . . . I..........C C..........B .C........C ..I......C')
    a.im.alpha_composite(images['blade0'])
    a.save('icon_blade')
    Art(4,4,'W').save('white')
    for hot in (False,True):
        a=Art(24,24)
        for depth,col in enumerate(('k','y' if hot else 's','o' if hot else 'g',ink('d')[:3]+(228,))):
            a.box(depth+2,depth,21-depth,23-depth,col)
            a.box(depth+1,depth+1,22-depth,22-depth,col)
            a.box(depth,depth+2,23-depth,21-depth,col)
        for x,y in ((3,3),(20,3),(3,20),(20,20)):
            a.box(x-1,y-1,x+1,y+1,'y' if hot else 's')
            a.dot(x,y,'Y' if hot else 'b')
        a.save('panel_hot' if hot else 'panel')

def scenery():
    for j in range(6):
        a=Art(bg='f')
        rng=random.Random(822+j)
        for k in range(4):
            x,y=rng.randint(1,13),rng.randint(1,14)
            a.line(x,y,x+k%2,y,rng.choice('ngg'))
        if j==3:
            a.stamp(4,4,'..n ...nn ...gnn.n .....nn ...nn.g ..ng ..n')
        if j==4:
            a.stamp(2,7,'..gg...g .gnng.gg ..nn..nn .....g')
            a.stamp(9,4,'gg gng')
        if j==5:
            a.stamp(4,3,'...g ..gng .gnfng gnfgfng .gnfng ..gng ...g')
        a.save('floor'+str(j))
    for n in ('top','front','left','right','corner'):
        a=Art(bg='d')
        if n=='top':
            a.box(0,0,15,12,'n')
            for x in (-7,9):
                a.box(x,0,x+14,5,'h')
                a.line(x,5,x+14,5,'g')
                a.line(x+3,1,x+5,1,'s')
            a.box(1,7,15,13,'g')
            a.box(1,7,15,11,'h')
            a.line(2,7,14,7,'s')
            a.line(2,12,14,12,'f')
            a.stamp(10,8,'g .g .gs ..g')
        if n=='front':
            a.box(0,0,15,15,'k')
            for y,off in [(2,-6),(9,1)]:
                for x in (off,off+16):
                    a.box(x,y,x+14,y+5,'f')
                    a.line(x,y+5,x+14,y+5,'n')
                    a.line(x+1,y,x+13,y,'g')
                    a.dot(x+1,y+1,'h')
            a.box(1,0,15,2,'h')
            a.line(2,0,14,0,'a')
            a.line(0,3,15,3,'d')
        if n in ('left','right'):
            a.box(0,0,12,14,'h')
            a.line(0,0,12,0,'s')
            a.box(10,1,12,14,'g')
            a.line(13,0,13,15,'n')
            a.line(15,0,15,15,'k')
            a.stamp(3,8,'g .g .gs ..g')
            if n=='right': a.im=ImageOps.mirror(a.im)
        if n=='corner':
            a.box(1,1,14,14,'s')
            a.box(2,2,13,13,'g')
            a.box(3,3,12,12,'h')
            a.stamp(4,4,'...ss ..saas .saggas sagffgas .agffga ..agga ...aa')
        a.save('wall_'+n)
    a=Art(16,32)
    a.box(1,24,14,30,'d')
    a.box(1,24,14,27,'h')
    a.line(2,24,13,24,'a')
    a.box(2,22,13,25,'s')
    a.box(3,6,12,23,'g')
    for x,c in enumerate('hsahhghgf',3):
        a.line(x,9,x,22,c)
    a.box(3,8,12,11,'n')
    a.stamp(4,14,'n nns ..nn .ng .n')
    a.box(2,5,13,9,'s')
    a.box(1,2,14,7,'h')
    a.box(1,2,14,6,'s')
    a.line(2,2,13,2,'b')
    a.line(2,27,13,27,'g')
    a.line(3,29,12,29,'n')
    a.dot(4,4,'a')
    a.dot(11,4,'a')
    a.stamp(4,4,'...yy ..yYYy .oywwyo ..oyyo ...oo')
    a.save('pillar',True)
    for name,rows in {
        'bones':'....bbb ....ibba ..a.abkbk ....aaba .......a..a .abbaa..ba ab....bbba',
        'rock':'.....ss ....saahh ...shhhhg ...shhgggn .shhhgffgn.hh hghgffffnn.hgn',
        'mushroom':'...rr ..RPRRr .rPwwPRr rRPRRRRrr vvvibavvv ...iba...RRr ...bb...rPRRr ...bba..vvbv'
    }.items():
        a=Art()
        a.stamp(1,15-len(rows.split()),rows)
        a.save('prop_'+name,True)

# Rows of five bits, encoded as base-32 digits, high bit on the left.
# Descenders and tails may use the eighth row.
letters = {
' ':'0', '!':'4444404', '"':'aaa', '#':'aavaava', '$':'4fke5u4', '%':'op248j3',
'&':'cik8lid', "'":'448', '(':'2488842', ')':'8422248', '*':'0a4v4a0', '+':'0044v44',
',':'00000648', '-':'000v', '.':'0000066', '/':'112448g',
'0':'ehjlphe', '1':'4c4444e', '2':'eh1248v', '3':'u11e11u', '4':'26aiv22',
'5':'vggu11u', '6':'egguhhe', '7':'v112488', '8':'ehhehhe', '9':'ehhf11e',
':':'0660066', ';':'06600648', '<':'1248421', '=':'00v0v', '>':'g84248g', '?':'eh12404',
chr(64):'ehlnmgf', 'A':'ehhvhhh', 'B':'uhhuhhu', 'C':'fgggggf', 'D':'uhhhhhu', 'E':'vgguggv',
'F':'vgguggg', 'G':'fggnhhf', 'H':'hhhvhhh', 'I':'e44444e', 'J':'71111he', 'K':'hikokih',
'L':'ggggggv', 'M':'hrllhhh', 'N':'hpljhhh', 'O':'ehhhhhe', 'P':'uhhuggg', 'Q':'ehhhlif',
'R':'uhhukih', 'S':'fgge11u', 'T':'v444444', 'U':'hhhhhhe', 'V':'hhhhha4', 'W':'hhhllla',
'X':'hha4ahh', 'Y':'hha4444', 'Z':'v1248gv', '[':'e88888e', chr(92):'gg84421', ']':'e22222e',
'^':'4ah', '_':'000000v', chr(96):'842', 'a':'00e1fhf', 'b':'gguhhhu', 'c':'00fgggf',
'd':'11fhhhf', 'e':'00ehvge','f':'34e4444', 'g':'00fhhf1e', 'h':'gguhhhh', 'i':'40c444e',
'j':'2062222c','k':'ggikoki','l':'c44444e','m':'00qllll','n':'00uhhhh','o':'00ehhhe',
'p':'00uhhugg','q':'00fhhf11','r':'00miggg','s':'00fge1u','t':'88u8887','u':'00hhhhf',
'v':'00hhha4','w':'00hhlla','x':'00ha4ah','y':'00hhhf1e','z':'00v248v','{':'3448443',
'|':'4444444','}':'o44244o','~':'009m'}
for ch,rows in letters.items():
    a=Art(6,8)
    for y,row in enumerate(rows.replace(' ','')):
        for x in range(5):
            if (16>>x)&int(row,32): a.dot(x,y,'W')
    a.save('glyph_'+str(ord(ch)))

def synthesize():
    # Each layer is a swept sinusoid with a little hollow, odd-harmonic colour.
    # Noise gets two low-pass stages. Short attacks and releases avoid clicks.
    rate=44100
    rng=random.Random(9959)
    def render(name,*layers):
        samples=[0.]*(2+round(max(t+d for t,d,*_ in layers)*rate))
        for start,duration,lo,hi,gain,decay in layers:
            length=round(rate*duration)
            phase=slow=fast=0.
            for j in range(length):
                u=j/(length-1)
                f=lo*(hi/lo)**u
                phase+=math.tau*f/rate
                if lo<0:
                    fast+=min(.65,-f*math.tau/rate)*(rng.uniform(-1,1)-fast)
                    slow+=min(.65,-f*math.tau/rate)*(fast-slow)
                    v=slow*3
                else:
                    v=math.sin(phase)+.17*math.sin(3*phase)+.06*math.sin(5*phase)
                env=min(1.,j/110)**2*(1-u)**decay
                samples[round(start*rate)+j]+=gain*env*v
        sound(name,samples)
    render('shoot',(0,.115,960,255,.8,2),(0,.065,-1700,-630,.23,3),(.013,.09,482,124,.35,3))
    render('hit',(0,.097,251,68,.95,3),(0,.075,-2500,-330,.7,2),(.003,.051,513,233,.26,4))
    render('kill',(0,.16,-1420,-210,.74,2),(0,.17,322,62,.93,2),(.048,.15,174,47,.65,2))
    render('pickup',(0,.083,735,782,.75,2),(.037,.135,1170,1200,.65,2),(.039,.084,1780,1760,.17,3))
    render('levelup',(0,.22,485,495,.69,2),(.067,.23,653,661,.63,2),(.139,.26,880,883,.61,2),
           (.228,.39,1314,1321,.56,2),(.231,.34,985,988,.42,2),(.312,.37,1321,1320,.21,2))
    render('hurt',(0,.19,264,103,.82,1.8),(0,.135,277,125,.53,2),(.022,.18,-900,-200,.4,2),
           (.056,.22,121,62,.72,2))
    render('down',(0,.29,410,238,.53,1.7),(.114,.23,277,146,.49,2),(.216,.38,176,68,.68,2),
           (.22,.23,-650,-250,.38,2))
    render('gameover',(0,.4,294,290,.77,2),(.155,.42,246,242,.6,2),(.32,.43,183,181,.74,2),
           (.53,.73,110,99,.9,1.7),(.535,.65,165,149,.42,2),(.54,.42,-420,-180,.27,2))

heroes()
enemies()
ogres()
loot()
fx()
icons()
scenery()
synthesize()

def preview(tex):
    rng=random.Random(44)
    canvas=Image.new('RGBA',(480,270),pal['d'])
    def place(n,x,y,flip=False,tint=None):
        im=tex[n]
        if tint:
            im=Image.new('RGBA',im.size,ink(tint))
            im.putalpha(tex[n].getchannel('A'))
        canvas.alpha_composite(ImageOps.mirror(im) if flip else im,(x,y))
    def bar(x,y,w,h,c):
        canvas.alpha_composite(Image.new('RGBA',tex['white'].size,ink(c)).resize((w,h)),(x,y))
    def panel(x,y,w,h,hot=False):
        frame=tex['panel_hot' if hot else 'panel']
        for i in range(3):
            for j in range(3):
                crop=frame.crop((8*i,8*j,8*i+8,8*j+8))
                size=[(8,w-16,8)[i],(8,h-16,8)[j]]
                canvas.alpha_composite(crop.resize(size,0),(x+(0,8,w-8)[i],y+(0,8,h-8)[j]))
    def label(x,y,string,col='w'):
        for c in string:
            place('glyph_'+str(ord(c)),x,y+1,tint='k')
            place('glyph_'+str(ord(c)),x,y,tint=col)
            x+=6
    for y in range(0,270,16):
        for x in range(0,480,16):
            place('floor'+str(rng.choice([0,1,2,1,0,2,3,4,5])),x,y)
    for x in range(0,480,16):
        place('wall_top',x,0)
        place('wall_front',x,16)
        place('wall_top',x,251)
        place('wall_front',x,267)
    for y in range(16,255,16):
        place('wall_left',0,y)
        place('wall_right',464,y)
    for x in (0,464):
        for y in (0,251): place('wall_corner',x,y)
    for x in (26,116,206,296,386,438):
        for y in (10,226): place('pillar',x,y)
    for x,y in [(19,52),(372,227),(444,97),(151,96),(92,230),(35,174),(320,32),(271,221),(389,125),(59,30)]:
        place(rng.choice(['prop_rock','prop_mushroom','prop_bones']),x,y)
    for x,y in [(206,102),(158,144),(239,183),(302,165),(212,139),(190,130),(154,132),(156,114),
                (283,97),(261,87),(260,102),(288,195),(135,189),(110,121),(370,131),(202,193),(174,184),
                (235,79),(83,81),(129,72),(321,151),(313,177),(257,174),(332,212)]:
        place(rng.choice(['gem_small']*5+['gem_mid']*2+['gem_big']),x,y)
    enemies=[('ogre1',339,108),('ogre0',97,188),('slime2',186,167),('skeleton1',191,108),('bat1',286,172)]
    while len(enemies)<60:
        x=rng.randint(27,453)
        y=rng.randint(58,241)
        if math.hypot((x-240)*.78,y-142)<66: continue
        if any(abs(x-u)<15 and y>223 for u in (26,116,206,296,386,438)): continue
        if 294<x<352 and 66<y<100: continue
        if any(math.hypot(x-u,y-v)<(34 if n.startswith('ogre') else 18) for n,u,v in enemies): continue
        enemies.append((rng.choice(['skeleton','slime','ghoul','bat'])+str(rng.randrange(4)),x,y))
    for n,x,y in sorted(enemies,key=lambda e:e[2]):
        w=tex[n].width
        place('shadow_big' if w==32 else 'shadow_small',x-w//2,y-(8 if w==32 else 5))
        place(n,x-w//2,y-w,x>240)
    place('shadow_small',232,139)
    place('player0_walk3',232,128)
    for x,y,j in [(209,120,0),(263,135,2),(220,163,3)]:
        place('blade'+str(j),x,y)
    place('puff2',299,134)
    place('spark1',303,138)
    label(299,124,'28')
    for j in range(5):
        place('bolt'+str(j%2),257+16*j,129-j*6)
    place('spark0',326,99)
    place('spark2',319,96)
    place('spark2',324,106)
    label(302,82,'42!','Y')
    label(324,66,'16')
    place('cursor',289,108)
    bar(228,148,24,4,'k')
    bar(229,149,18,2,'G')
    panel(5,4,134,26)
    place('heart',13,10)
    bar(23,11,68,6,'k')
    bar(24,12,56,4,'r')
    bar(24,12,56,2,'R')
    label(95,11,'84/100')
    bar(13,20,118,3,'l')
    bar(13,20,73,3,'C')
    panel(198,4,84,24,True)
    label(209,13,'03:47','Y')
    label(246,13,'LV 12')
    panel(376,4,99,24)
    place('gem_small',384,12)
    label(395,13,'163','I')
    label(423,13,'KO  428')
    for j,n in enumerate(['damage','multishot','blade','speed']):
        panel(6+26*j,240,24,24,j==0)
        place('icon_'+n,10+26*j,244)
    canvas.resize((1920,1080),Image.Resampling.NEAREST).save('preview.png')

preview(sheet(images))

def contacts():
    groups=[[n for n in sizes if n.startswith('player'+str(i))] for i in range(4)]
    groups += [[n+str(i) for i in range(4)] for n in ('bat','slime','skeleton','ghoul','ogre','ring','puff','blade')]
    groups += [[n for n in sizes if n.startswith(s)] for s in ('floor','wall','icon')]
    shown={n for group in groups for n in group}
    rest=[n for n in sizes if not n.startswith('glyph') and n not in shown]
    groups += [rest[j:j+8] for j in range(0,len(rest),8)]
    sheet=Image.new('RGBA',(330,232),pal['g'])
    x=y=0
    for j,row in enumerate(groups):
        if j==10: x,y=166,0
        h=max(sizes[n][1] for n in row)
        u=x
        for n in row:
            if n in images:
                sheet.alpha_composite(images[n],(u,y+h-images[n].height))
            u+=sizes[n][0]+4
        y+=h+4
    font=Image.open('font.png')
    proof=Image.new('RGBA',font.size,pal['f'])
    proof.alpha_composite(font)
    proof.resize((960,480),0).save('lettering.png')
    sheet.resize((1650,1160),0).save('contact.png')
contacts()
def validate():
    atlas=Image.open('atlas.png')
    font=Image.open('font.png')
    data=json.loads(Path('atlas.json').read_text())
    lines=Path('atlas.txt').read_text().splitlines()
    assert atlas.mode=='RGBA' and list(atlas.size)==data['size']==[256,256]
    assert lines[0]=='@size 256 256' and len(lines)==len(sizes)+1
    text={n:list(map(int,v)) for n,*v in (line.split() for line in lines[1:])}
    assert data['frames']==text and sizes.keys()==text.keys()==images.keys()
    used=set()
    for n,(x,y,w,h) in text.items():
        assert sizes[n]==(w,h)
        assert 1<=x and 1<=y and x+w<atlas.width and y+h<atlas.height
        if n.startswith('glyph_'):
            idx=int(n[6:])-32
            u,v=idx%16*6,idx//16*8
            im=font.crop((u,v,u+6,v+8))
        else:
            im=Image.open('sprites/'+n+'.png')
        assert im.mode=='RGBA' and im.size==(w,h) and im.tobytes()==images[n].tobytes()
        assert (im.getbbox() is not None or n=='glyph_32'), n
        for i in range(-1,w+1):
            for j in range(-1,h+1):
                xy=x+i,y+j
                assert xy not in used, n
                used.add(xy)
                assert atlas.getpixel(xy)==im.getpixel((min(w-1,max(0,i)),min(h-1,max(0,j)))),n
    assert all(atlas.getpixel((x,y))==(0,0,0,0) for x in range(256) for y in range(256) if (x,y) not in used)
    for n in 'shoot hit kill pickup levelup hurt down gameover'.split():
        with wave.open('sfx/'+n+'.wav','rb') as wav:
            assert wav.getparams()[:3]==(1,2,44100) and wav.getcomptype()=='NONE'
            count=wav.getnframes()
            samples=struct.unpack(f'<{count}h',wav.readframes(count))
            assert max(map(abs,samples))==11626 and samples[0]==samples[-1]==0
    print(f'Validated {len(text)} frames and 8 sounds.')

validate()

# What the game ships
import shutil
for name in ('atlas.png','atlas.txt'): shutil.copy(name,HERE/'../assets'/name)
(HERE/'../assets/sfx').mkdir(exist_ok=True)
for sound in Path('sfx').glob('*.wav'): shutil.copy(sound,HERE/'../assets/sfx'/sound.name)
