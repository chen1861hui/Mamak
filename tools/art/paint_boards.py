"""Raster artwork for the shop fascia, price board and fictional football broadcast."""
import math
import random
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "game/art/print"
OUT.mkdir(parents=True, exist_ok=True)
FONTS = Path(os.environ.get("WINDIR", "C:/Windows")) / "Fonts"
PAPER, GOLD, GREEN, INK, RED = "#f7eaca", "#d6af68", "#174c3b", "#273f32", "#aa3832"


def text(d, at, value, size, color, anchor="mm", bold=True):
    f = ImageFont.truetype(str(FONTS/("arialbd.ttf" if bold else "arial.ttf")),size)
    d.text(at,value,fill=color,font=f,anchor=anchor,stroke_width=0)


def mug(d,x,y,s):
    def shape(rect):
        return tuple(v*s+([x,y][i%2]) for i,v in enumerate(rect))
    d.ellipse(shape((1,60,101,73)),fill="#d1ab6d",outline=INK,width=2)
    d.ellipse(shape((67,11,98,49)),fill=PAPER,outline=INK,width=3)
    d.ellipse(shape((71,18,89,39)),fill=GREEN)
    d.rounded_rectangle(shape((13,9,77,62)),radius=12*s,fill=PAPER,outline=INK,width=3)
    d.ellipse(shape((14,4,76,19)),fill="#a56a3f",outline=GOLD,width=3)
    for i in (31,48):
        d.arc(shape((i,-20,i+13,4)),110,285,fill=PAPER,width=3)


def roti(d,x,y,s):
    rand=random.Random(849)
    for off,color in [(5,"#846038"),(2,"#c49550"),(0,"#e9c378")]:
        d.polygon([(x+s*a,y+s*(b+off)) for a,b in [(1,26),(29,5),(83,4),(97,14),(68,49),(17,52)]], fill=color)
    for _ in range(45):
        a=rand.uniform(18,73); b=rand.uniform(14,37)
        d.ellipse((x+s*a,y+s*b,x+s*(a+rand.uniform(2,8)),y+s*(b+2)),fill=rand.choice(["#9b662e","#c88a44","#f8dca2"]))


def fascia():
    im=Image.new("RGB",(2048,300),GREEN)
    d=ImageDraw.Draw(im)
    for y in (12,278): d.line((12,y,2036,y),fill=GOLD,width=4)
    mug(d,54,114,1.62)
    text(d,(837,150),"KEDAI MAMAK",151,PAPER)
    roti(d,1412,116,1.52)
    d.rounded_rectangle((1618,38,2009,255),radius=14,fill=PAPER)
    text(d,(1813,104),"BUKA",78,RED)
    text(d,(1813,199),"24 JAM",82,RED)
    im.save(OUT/"fascia.png")
    side=Image.new("RGB",(2048,300),GREEN)
    d=ImageDraw.Draw(side)
    for y in (12,278): d.line((12,y,2036,y),fill=GOLD,width=4)
    text(d,(555,151),"ROTI CANAI",133,PAPER)
    d.line((1044,68,1044,228),fill=GOLD,width=5)
    text(d,(1515,151),"TEH TARIK",133,PAPER)
    side.save(OUT/"side_fascia.png")


def menu():
    im=Image.new("RGB",(1280,480),PAPER); d=ImageDraw.Draw(im)
    d.rectangle((13,13,1267,467),outline=GREEN,width=10)
    d.rectangle((30,30,1250,451),outline=GOLD,width=3)
    d.line((254,112,254,397),fill=GOLD,width=3)
    d.line((290,249,1197,249),fill=GOLD,width=3)
    roti(d,56,135,1.64);mug(d,67,295,1.34)
    for y,dish,price in [(167,"ROTI CANAI","RM 2.00"),(327,"TEH TARIK","RM 2.50")]:
        text(d,(288,y),dish,78,INK,"lm")
        text(d,(1193,y),price,69,INK,"rm")
    im.save(OUT/"menu.png")


def television():
    rand=random.Random(110)
    im=Image.new("RGB",(960,540),"#253f4d");d=ImageDraw.Draw(im)
    for row in range(8):
        for col in range(175):
            x=col*6+rand.randint(-2,2); y=7+row*5+rand.randrange(3)
            d.rectangle((x,y,x+3,y+3),fill=rand.choice(["#627784","#41536c","#c89568","#bcc4ae","#635c64"]))
    d.rectangle((0,46,960,56),fill="#bca984")
    # Broadcast camera sees the far touchline obliquely.
    def field(u,v):return (int(110+u*814+(u-.55)*400*v-52*v),int(61+v*461))
    for i in range(-2,13):
        d.polygon([field(i/10,0),field((i+1)/10,0),field((i+1)/10,1.1),field(i/10,1.1)],fill=["#599251","#609a54"][i%2])
    def line(points):d.line([field(u,v) for u,v in points],fill="#d1dfb9",width=3)
    line([(0,0),(1,0),(1,1),(0,1),(0,0)])
    line([(.5,0),(.5,1)])
    line([(.5+.085*math.cos(a/25*math.tau),.5+.13*math.sin(a/25*math.tau)) for a in range(26)])
    for side in (0,1):
        inward=1 if side==0 else -1
        line([(side,.22),(side+.14*inward,.22),(side+.14*inward,.78),(side,.78)])
        line([(side,.375),(side+.052*inward,.375),(side+.052*inward,.625),(side,.625)])
    for team,color in [(0,"#ebce4a"),(1,"#bd4038")]:
        for i in range(11):
            u=rand.uniform(.09,.88);v=rand.uniform(.09,.92)
            x,y=field(u,v);h=int(8+8*v)
            d.ellipse((x-2,y-1,x+7,y+2),fill="#527346")
            d.line((x-2,y-1,x,y-h//2,x+3,y),fill="#283947",width=2)
            d.rectangle((x-2,y-h+3,x+2,y-h//2),fill=color)
            d.ellipse((x-1,y-h,x+2,y-h+3),fill="#b8845f")
    x,y=field(.54,.48);d.ellipse((x-3,y-2,x+3,y+3),fill="white")
    d.rounded_rectangle((24,16,258,54),6,fill="#183b42")
    text(d,(138,36),"UTR   1 – 0   KTB",21,"#fce9c5")
    d.rectangle((258,16,338,54),fill="#d2b562")
    text(d,(298,36),"58:41",20,INK)
    im.save(OUT/"football.png")


if __name__=="__main__":
    fascia()
    menu()
    television()
