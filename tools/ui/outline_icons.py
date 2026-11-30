"""Blender 로 렌더링한 자원 아이콘에 진한 갈색 외곽선을 둘러 UI용으로 저장합니다.
실행: python tools/ui/outline_icons.py <렌더 폴더> assets/ui/icons
"""
import os
import sys
from PIL import Image, ImageFilter

src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
INK = (43, 29, 20)
for name in sorted(os.listdir(src)):
    if not name.endswith(".png"):
        continue
    im = Image.open(os.path.join(src, name)).convert("RGBA")
    # 여백을 두고 자른 뒤 외곽선
    bbox = im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    im = im.crop(bbox)
    side = max(im.size) + 16
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(im, ((side - im.size[0]) // 2, (side - im.size[1]) // 2))
    alpha = canvas.getchannel("A").point(lambda a: 255 if a > 40 else 0)
    ring = alpha.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(0.6))
    outline = Image.new("RGBA", canvas.size, INK + (0,))
    outline.putalpha(ring)
    out = Image.alpha_composite(outline, canvas).resize((96, 96), Image.LANCZOS)
    out.save(os.path.join(dst, name))
    print("icon", name, out.size)
