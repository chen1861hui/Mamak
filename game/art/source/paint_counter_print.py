"""Original product labels, calendaring, clock dial and woven towel atlas."""
import calendar
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

art = Path(__file__).resolve().parents[1]
im = Image.new("RGB", (1024, 1024), "#eee5cf")
draw = ImageDraw.Draw(im)
green, red, gold, paper, ink = "#24574a", "#994638", "#d7aa58", "#f0e3bd", "#373f35"


def letters(x, y, text, size, color, family="bahnschrift", anchor="mm"):
    font = ImageFont.truetype("C:/Windows/Fonts/" + family + ".ttf", size)
    draw.text((x, y), text, font=font, fill=color, anchor=anchor)


# Can labels repeat their name around the circumference.
for x, base, title, subtitle, code in [(0, red, "SUSU", "PEKAT MANIS", "390 g"),
                                        (512, green, "TEH", "SERBUK WANGI", "250 g")]:
    draw.rectangle((x, 0, x+511, 255), fill=base)
    for y in (12, 20, 227, 234):
        draw.rectangle((x, y, x+511, y+3), fill=gold)
    for mid in (x+128, x+384):
        draw.polygon([(mid-12,45),(mid,33),(mid+12,45),(mid,56)], fill=gold)
        letters(mid, 99, title, 67, paper, "georgiab")
        letters(mid, 152, subtitle, 24, paper, "arialbd")
        draw.line((mid-40, 179, mid+40, 179), fill=gold, width=2)
        letters(mid, 205, code, 20, paper)
# Tear-off calendar.
draw.rectangle((0,256,255,639), fill=paper)
draw.rectangle((0,256,255,337), fill=green)
letters(128,282,"KEDAI MAMAK",27,paper,"georgiab")
letters(128,317,"KALENDAR DINDING",15,paper)
letters(128,372,"DISEMBER",31,red,"arialbd")
letters(128,410,"2 0 2 6",20,ink)
for col, day in enumerate(("I","S","R","K","J","S","A")):
    letters(24+col*35,445,day,17,red if col==6 else green)
for row, week in enumerate(calendar.monthcalendar(2026,12)):
    for col, day in enumerate(week):
        if day:
            letters(24+col*35,477+row*28,str(day),18,red if col==6 else ink)
draw.line((14,620,242,620), fill=red,width=3)
# Dial. The hands are separate pieces of the wall-clock model.
cx, cy, rad = 448, 448, 187
draw.ellipse((cx-rad,cy-rad,cx+rad,cy+rad),fill="#eee9d9",outline="#a69576",width=5)
for tick in range(60):
    a=tick*math.tau/60
    dx,dy=math.sin(a),-math.cos(a)
    inner=151 if tick%5==0 else 163
    draw.line([(cx+dx*inner,cy+dy*inner),(cx+dx*174,cy+dy*174)],fill=ink,width=6 if tick%5==0 else 2)
for n in range(1,13):
    a=n*math.tau/12
    letters(cx+math.sin(a)*130,cy-math.cos(a)*130,str(n),34,ink,"arialbd")
letters(cx,cy+47,"KUARZA",17,green)
for y, bg, title, small in [(256,green,"KEDAI   •   MAMAK","DAPUR  /  KUALA LUMPUR"),
                              (384,gold,"MINYAK","MASAK  •  SAWIT"),
                              (512,red,"GHEE","MINYAK  SAPI")]:
    draw.rectangle((640,y,1023,y+127),fill=bg)
    for off in (7,119):
        draw.line((640,y+off,1023,y+off),fill=paper,width=3)
    label_ink = ink if bg == gold else paper
    letters(832,y+48,title,32,label_ink,"arialbd")
    letters(832,y+89,small,18,label_ink)
# Tea-towel weave with doubled red stripes crossing at the warp and weft.
rng=random.Random(51)
for py in range(640,1024):
    for px in range(512):
        stripe=((px%107 in range(8,16) or px%107 in range(22,25))+
                (py%92 in range(7,13) or py%92 in range(18,21)))
        base=[(216,207,174),(170,98,82),(130,65,58)][stripe]
        v=rng.randint(-5,5)+(3 if (px+py)%3==0 else -2)
        im.putpixel((px,py),tuple(c+v for c in base))
im.save(art/"print"/"counter_details.jpg",quality=94,subsampling=0,optimize=True)
