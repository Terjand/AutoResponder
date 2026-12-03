# Draws media/icon.png (the Wago/GitHub project icon). Usage: python3 tools/make_icon.py media/icon.png
import math, sys
from PIL import Image, ImageDraw, ImageFilter

S = 2048            # supersampled canvas
OUT = 512
ACCENT = (12, 210, 157)
BG = (18, 15, 12)
DARK = (14, 12, 10)

img = Image.new("RGB", (S, S), BG)

# soft radial glow behind the artwork
glow = Image.new("L", (S, S), 0)
gd = ImageDraw.Draw(glow)
gd.ellipse((S*0.12, S*0.10, S*0.88, S*0.86), fill=70)
glow = glow.filter(ImageFilter.GaussianBlur(S * 0.12))
tint = Image.new("RGB", (S, S), (26, 60, 48))
img = Image.composite(tint, img, glow)

d = ImageDraw.Draw(img)
u = S / 100.0       # 1 unit = 1% of the canvas

# envelope
stroke = int(5.2 * u)
x0, y0, x1, y1 = 13*u, 20*u, 75*u, 64*u
d.rounded_rectangle((x0, y0, x1, y1), radius=int(6*u), outline=ACCENT, width=stroke)
# flap: V from the top corners to the middle
inset = stroke * 0.9
mid = ((x0 + x1) / 2, 45*u)
d.line([(x0 + inset, y0 + inset), mid, (x1 - inset, y0 + inset)], fill=ACCENT, width=stroke, joint="curve")
for p in [(x0 + inset, y0 + inset), mid, (x1 - inset, y0 + inset)]:
    r = stroke / 2
    d.ellipse((p[0]-r, p[1]-r, p[0]+r, p[1]+r), fill=ACCENT)

# reply badge, bottom right, cut out of the envelope with a background ring
cx, cy, R = 70*u, 66*u, 19*u
ring = 3.2*u
d.ellipse((cx-R-ring, cy-R-ring, cx+R+ring, cy+R+ring), fill=BG)
d.ellipse((cx-R, cy-R, cx+R, cy+R), fill=ACCENT)

# email-style reply arrow: head pointing left, shaft curving down to the right
aw = int(3.8*u)
hw = aw / 2
sy = cy - 2.5*u                 # shaft height
hx = cx - 9.5*u                 # arrowhead tip
bx = cx - 3*u                   # back of the arrowhead
rr = 7*u                        # bend radius
ax = cx + 2*u                   # where the bend starts
d.polygon([(hx, sy), (bx, sy - 6.5*u), (bx, sy + 6.5*u)], fill=DARK)
d.line([(bx - 1*u, sy), (ax, sy)], fill=DARK, width=aw)
d.arc((ax - rr - hw, sy - hw, ax + rr + hw, sy + 2*rr + hw), start=270, end=360, fill=DARK, width=aw)
endx, endy = ax + rr, sy + rr + 2.5*u
d.line([(endx, sy + rr), (endx, endy)], fill=DARK, width=aw)
d.ellipse((endx - hw, endy - hw, endx + hw, endy + hw), fill=DARK)

img = img.resize((OUT, OUT), Image.LANCZOS)
img.save(sys.argv[1])

