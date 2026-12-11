"""Builds antlermoth_256.pxl (working name; the artist names it) from named shapes.
Run: python3 art/pxl/concepts/antlermoth_256.gen.py   (writes next to itself)"""
import json, os
BODY="M96,78 L159,78 C172,80 178,90 178,104 L180,150 C184,180 196,205 200,226 C200,240 186,248 168,246 C150,244 136,236 128,222 C119,236 105,244 87,246 C69,248 55,240 55,226 C59,205 71,180 75,150 L77,104 C77,90 83,80 96,78 Z"
HEM="M58,210 L197,210 C199,215 200,220 200,226 C200,240 186,248 168,246 C150,244 136,236 128,222 C119,236 105,244 87,246 C69,248 55,240 55,226 C55,220 56,215 58,210 Z"
FACE="M94,86 L161,86 C168,88 171,96 171,104 L173,158 L82,158 L84,104 C84,96 87,88 94,86 Z"
MOUTH=[[109,160],[146,160],[178,208],[77,208]]
# lower incisors: a row of fangs standing up from the bottom lip, tallest in the middle
lower=[]
for i in range(9):
    x0=82+i*10.2; h=14+10*(1-abs(i-4)/4)
    lower.append({'polygon':[[round(x0),208],[round(x0+5),round(208-h)],[round(x0+10),208]]})
# upper incisors: two long front teeth hanging under the nose plate, and smaller ones along the lips
upper=[{'polygon':[[117,160],[127,160],[123,186]]},{'polygon':[[128,160],[138,160],[132,186]]}]
for t in (0.30,0.52,0.74):
    x=109-(109-77)*t; y=160+48*t
    upper.append({'polygon':[[round(x),round(y)],[round(x+9),round(y-4)],[round(x+9),round(y+10)]]})
    xr=255-x
    upper.append({'polygon':[[round(xr),round(y)],[round(xr-9),round(y-4)],[round(xr-9),round(y+10)]]})
throat=[{'line':[[x,176],[x-1,196]]} for x in (112,120,136,144)]
def scallops(x0,y,w,n):
    return "M%d,%d "%(x0,y)+" ".join("q%d,%d %d,0"%(w//2,w//2+2,w) for _ in range(n))
def spiral(cx,cy,s):
    return "M%d,%d c%d,%d %d,0 %d,%d c%d,%d %d,%d %d,%d c%d,%d %d,%d %d,%d"%(cx,cy,3*s,-3*s,7*s,5*s,4*s,-2*s,5*s,-10*s,4*s,-11*s,-2*s,-1*s,-7*s,8*s,-11*s,14*s,-7*s)
studs1=[{'circle':[64+16*i+8,225,2]} for i in range(8)]
studs2=[{'circle':[62+14*i+7,241,2]} for i in range(3)]
K='#17230f'
pal={'outline':K,'shell':'#5f8f3a','shell_shade':'#3f6a2a','shell_light':'#8fbf55','face':'#cfe08a','face_shade':'#a8bd62',
 'eye_ring':'#f2c14e','eye_edge':K,'swirl':'#5a2d12','labrum':'#e8d98a','labrum_edge':K,'labrum_ridge':'#9a8a3a',
 'mouth':'#3a0f14','mouth_edge':K,'throat':'#7a1f24','incisor':'#fbf6dc','incisor_low':'#fbf6dc','incisor_edge':K,
 'segment':'#cfe08a','segment_low':'#cfe08a','spot':'#f2c14e','spot_low':'#f2c14e',
 'antenna':'#8a5a2a','antenna_joint':'#f2c14e','antenna_edge':K,
 'leg':'#5f8f3a','leg_edge':K,'tibia':'#8a5a2a','tibia_edge':K,'spine':K,'brow':K,'wing_vein':'#3f6a2a'}
regions={
 # jointed antennae: a long inner pair and a shorter bent outer pair
 'antenna':{'union':[
   {'line':[[100,80],[84,36],[94,6]],'thickness':4},
   {'line':[[90,80],[62,48],[50,22]],'thickness':4},
   {'line':[[62,48],[48,62]],'thickness':4}],'symmetric':'x','z':2},
 'antenna_edge':{'auto-outline':'antenna','thickness':2,'z':1},
 'antenna_joint':{'union':[{'circle':[84,36,4]},{'circle':[62,48,4]},{'circle':[94,6,3]},{'circle':[50,22,3]},{'circle':[48,62,3]},
   {'circle':[92,58,2]},{'circle':[76,64,2]}],'symmetric':'x','z':3},
 # grasshopper forelegs: thick thigh, thin spined shin, hooked foot
 'leg':{'polygon':[[78,140],[78,160],[46,186],[36,176]],'symmetric':'x','z':2},
 'leg_edge':{'auto-outline':'leg','thickness':3,'z':1},
 'tibia':{'union':[{'line':[[41,180],[26,140]],'thickness':5},{'line':[[26,140],[38,130]],'thickness':4}],'symmetric':'x','z':2},
 'tibia_edge':{'auto-outline':'tibia','thickness':2,'symmetric':'x','z':1},
 'spine':{'union':[{'line':[[34,170],[22,174]],'thickness':3},{'line':[[30,160],[18,162]],'thickness':3},{'line':[[27,150],[15,150]],'thickness':3},{'line':[[41,184],[36,202]],'thickness':3},{'line':[[38,130],[46,120]],'thickness':3}],
  'symmetric':'x','z':3},
 # bell-shaped shell flaring into two wing cases
 'shell':{'path':BODY,'z':4},
 'outline':{'auto-outline':'shell','thickness':3,'z':3},
 'shell_shade':{'path':HEM,'z':5},
 'shell_light':{'union':[{'path':'M80,160 C82,180 72,196 66,206','thickness':3},{'path':'M175,160 C173,180 183,196 189,206','thickness':3}],'z':5},
 'wing_vein':{'union':[{'line':[[128,222],[128,210]]},{'path':'M70,236 C84,240 100,238 112,230','thickness':2}],'thickness':2,'symmetric':'x','z':6},
 'face':{'path':FACE,'z':5},
 'face_shade':{'rect':[84,150,88,8],'z':6},
 'brow':{'union':[{'line':[[96,88],[124,110]]},{'line':[[100,96],[90,104]]}],'thickness':2,'symmetric':'x','z':7},
 # four swirl eyes
 'eye_ring':{'union':[{'ellipse':[105,116,12,10]},{'ellipse':[96,144,10,13]}],'symmetric':'x','z':8},
 'eye_edge':{'auto-outline':'eye_ring','thickness':2,'z':7},
 'swirl':{'union':[{'path':spiral(105,116,0.7)},{'path':spiral(96,144,0.75)}],'thickness':2,'symmetric':'x','z':9},
 # upper lip plate between the eyes
 'labrum':{'polygon':[[125,110],[130,110],[146,160],[109,160]],'z':8},
 'labrum_edge':{'auto-outline':'labrum','thickness':2,'z':7},
 'labrum_ridge':{'union':[{'line':[[127,114],[127,158]]},{'line':[[121,150],[116,158]]},{'line':[[134,150],[139,158]]}],'thickness':2,'z':9},
 # open mouth full of incisors
 'mouth':{'polygon':MOUTH,'z':7},
 'mouth_edge':{'auto-outline':'mouth','thickness':3,'z':6},
 'throat':{'union':throat,'thickness':3,'z':8},
 'incisor':{'union':upper,'z':10},
 'incisor_low':{'union':lower,'z':9},
 'incisor_edge':{'union':[{'line':[[127,160],[127,170]]}],'z':11},
 # abdomen segment plates with spots
 'segment':{'path':scallops(64,215,16,8),'thickness':2,'z':7},
 'segment_low':{'path':scallops(62,230,14,4),'thickness':2,'symmetric':'x','z':7},
 'spot':{'union':studs1,'z':8},
 'spot_low':{'union':studs2,'symmetric':'x','z':8},
}
def recolor(k,**kw):
    p=dict(pal)
    for name,v in p.items():
        if v==K: p[name]=k
    p.update(kw)
    for a,b in (('segment_low','segment'),('spot_low','spot'),('incisor_low','incisor'),('leg','shell')):
        p[a]=p[b]
    return p
out=["// Concept from a hand drawing (2026-12-08), 256x256. Working name 'antlermoth'; the artist names it.",
     "// Built by antlermoth_256.gen.py from named shapes. Left half mirrored with symmetric:'x'."]
out.append(json.dumps({'type':'palette','name':'antlermoth_big_meadow','colors':pal}))
out.append(json.dumps({'type':'sprite','name':'antlermoth_big','size':[256,256],'palette':'antlermoth_big_meadow','regions':regions}))
V={'locust':recolor('#2a1810',shell='#c98a3a',shell_shade='#8f5a22',shell_light='#f0c070',face='#f3ddb0',face_shade='#d6b98a',eye_ring='#e2552a',swirl='#2a1810',labrum='#8f5a22',labrum_ridge='#5a3412',segment='#f3ddb0',spot='#e2552a',antenna='#5a3412',antenna_joint='#e2552a',tibia='#5a3412',wing_vein='#8f5a22'),
   'dusk':recolor('#1d1b29',shell='#544a6b',shell_shade='#3d3552',shell_light='#6d6187',face='#cfd0b4',face_shade='#a9ab94',eye_ring='#f0d67a',swirl='#1d1b29',labrum='#e2b866',labrum_ridge='#a9783a',segment='#e2b866',spot='#f6ecc0',antenna='#9186a0',antenna_joint='#f0d67a',tibia='#9186a0',wing_vein='#3d3552'),
   'ghost':recolor('#27304a',shell='#dfe8f2',shell_shade='#aebcd4',shell_light='#ffffff',face='#ffffff',face_shade='#dfe8f2',eye_ring='#4fd6e0',swirl='#27304a',labrum='#7a88b8',labrum_ridge='#4c5a8c',mouth='#1b2140',throat='#3b4a80',segment='#4fd6e0',spot='#27304a',antenna='#7a88b8',antenna_joint='#4fd6e0',tibia='#7a88b8',wing_vein='#aebcd4')}
for n,p in V.items():
    out.append(json.dumps({'type':'variant','name':'antlermoth_big_'+n,'base':'antlermoth_big','palette':p}))
out.append(json.dumps({'type':'sprite','name':'idea_card_big','size':[264,264],'palette':{'card':'#f4efe2','edge':'#d9cfb8'},'regions':{'card':{'rect':[0,0,264,264],'round':8},'edge':{'stroke':[0,0,264,264],'round':8,'thickness':2,'z':1}}}))
layers=[]
for i,n in enumerate(['antlermoth_big']+['antlermoth_big_'+n for n in V]):
    layers+=[{'sprite':'idea_card_big','x':4+i*270,'y':4},{'sprite':n,'x':8+i*270,'y':8}]
out.append(json.dumps({'type':'composition','name':'antlermoth_big_ideas','size':[4+4*270,272],'layers':layers}))
open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'antlermoth_256.pxl'),'w').write("\n".join(out)+"\n")
