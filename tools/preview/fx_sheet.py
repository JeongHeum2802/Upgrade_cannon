"""fx_capture 로 찍은 장면 PNG 들을 한 장으로 모읍니다 (가운데를 잘라 확대).
python tools/preview/fx_sheet.py <폴더> <장면> [자를 폭 비율]"""
import sys, glob, os
from PIL import Image

folder, scene = sys.argv[1], sys.argv[2]
crop = float(sys.argv[3]) if len(sys.argv) > 3 else 0.6
files = sorted(glob.glob(os.path.join(folder, scene + "_*.png")))
tiles = []
for f in files:
    im = Image.open(f)
    w, h = im.size
    cw, ch = int(w * crop), int(h * crop)
    x0, y0 = (w - cw) // 2, int((h - ch) * 0.35)
    tiles.append(im.crop((x0, y0, x0 + cw, y0 + ch)).resize((640, int(640 * ch / cw))))
if not tiles:
    sys.exit("no frames")
cols = 1 if len(tiles) == 1 else (2 if len(tiles) <= 4 else 3)
rows = (len(tiles) + cols - 1) // cols
tw, th = tiles[0].size
sheet = Image.new("RGB", (tw * cols, th * rows))
for i, t in enumerate(tiles):
    sheet.paste(t, ((i % cols) * tw, (i // cols) * th))
out = os.path.join(folder, "sheet_" + scene + ".jpg")
sheet.save(out, quality=85)
print(out)
