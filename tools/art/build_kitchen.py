"""Run Blender -b -P tools/art/build_kitchen.py to bake the close-range kitchen models."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_props import box, rod, lathe, finish, mat, steel, edge, rubber, cream, iron, brass

cloth = mat("Tea towel ecru", "d9cdb0", 0, .94)
stripe = mat("Woven madder", "965448", 0, .91)


def workbench():
    for x in (-.877,.877):
        for y in (-.447,.447):
            box((x,y,.46),(.057,.057,.87),steel)
            rod((x,y,.001),(x,y,.052),.034,rubber)
            box((x,y,.848),(.076,.076,.085),edge)
    box((0,0,.885),(1.932,1.015,.135),steel,.013)
    box((0,0,.247),(1.79,.925,.039),steel,.009)
    for y in (-.45,.45):
        box((0,y,.272),(1.80,.019,.031),edge)
    for x in (-.468,.468):
        box((x,-.514,.887),(.881,.014,.106),steel)
        for side in (-1,1):
            rod((x+side*.092,-.52,.902),(x+side*.092,-.549,.902),.009,edge)
        rod((x-.092,-.55,.902),(x+.092,-.55,.902),.010,edge)
    for x in (-.43,.34):
        lathe(x,-.07,[(.269,.100),(.280,.117),(.388,.141),(.395,.145),
                      (.402,.144),(.402,.139),(.393,.137),(.279,.099)],steel)
    finish("prep_bench")


def stock_bowl():
    lathe(0,0,[(.001,.096),(.004,.115),(.013,.124),(.025,.128),(.044,.151),
               (.078,.178),(.118,.201),(.145,.214),(.151,.219),(.157,.218),
               (.159,.214),(.155,.209),(.145,.208),(.110,.193),(.069,.162),
               (.034,.127),(.014,.101),(.013,.010)],steel,72)
    finish("mixing_bowl")


def towel():
    for i in range(3):
        box((i*.002,0,.005+i*.006),(.265-i*.004,.154,.009),cloth,.004,angle=(i-1)*.013)
    for x in [-.105,-.097,.097,.105]:
        box((x,0,.0205),(.003,.147,.002),stripe,.0004)
    finish("folded_towel")


def rails():
    # Shallow wall shelf with Indian tea strainers, lidded spice tins and tumblers.
    box((0,0,.13),(1.25,.264,.033),steel,.006)
    box((0,.122,.162),(1.25,.014,.085),edge)
    for x in (-.438,.438):
        box((x,.110,.065),(.029,.027,.13),iron)
        rod((x,.109,.009),(x,-.088,.117),.008,steel)
    for x in (-.46,-.31,-.16):
        lathe(x,.013,[(.147,.047),(.153,.057),(.282,.057),(.29,.061),(.3,.061),
                       (.305,.045),(.311,.018)],steel)
        lathe(x,.013,[(.31,.012),(.323,.013)],rubber)
    for i in range(4):
        x=.062+i*.103
        lathe(x,.02,[(.147,.032),(.157,.034),(.277,.045),(.280,.046),(.283,.043),
                      (.280,.04),(.16,.029)],edge)
    finish("kitchen_shelf")


if __name__ == "__main__":
    workbench()
    stock_bowl()
    towel()
    rails()
