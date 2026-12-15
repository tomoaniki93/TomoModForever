"""Usage: python3 Tools/optimize_tga.py Assets  -- RLE-compresses every TGA (lossless) and resizes the listed oversized ones."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tga_rle as tga
from PIL import Image
root = sys.argv[1]
SCALE = {  # path suffix -> target size (w,h)
 'Textures/icons/infopanel_addons.tga': (64, 64),
 'Textures/AFK/Logo.tga': (512, 512),
 'Textures/Logo.tga': (256, 256),
 'Textures/ClassPower/chi.tga': (256, 288),
 'Textures/ClassPower/holypower.tga': (256, 256),
 'Textures/ClassPower/arcane.tga': (256, 256),
 'Textures/ClassPower/soulshardflare.tga': (256, 256),
 'Textures/Animation/RingTri.tga': (256, 256),
 'Textures/Animation/RingDash.tga': (256, 256),
 'iconskin/Normal.tga': (128, 128), 'iconskin/Pushed.tga': (128, 128),
 'iconskin/Checked.tga': (128, 128), 'iconskin/Flash.tga': (128, 128),
 'iconskin/Gloss.tga': (128, 128), 'iconskin/Highlight.tga': (128, 128),
}
before = after = 0
for d, _, fs in os.walk(root):
    for f in fs:
        if not f.lower().endswith('.tga'): continue
        p = os.path.join(d, f); rel = os.path.relpath(p, root).replace('\\', '/')
        size0 = os.path.getsize(p); before += size0
        im = tga.load(p)
        tgt = SCALE.get(rel)
        if tgt and im.size != tgt:
            im = im.convert('RGBA').resize(tgt, Image.LANCZOS)
        tmp = p + '.new'
        tga.save_rle(im, tmp)
        if os.path.getsize(tmp) < size0 or tgt:
            os.replace(tmp, p)
        else:
            os.remove(tmp)
        after += os.path.getsize(p)
print(f"TGA {before/1e6:.1f} MB -> {after/1e6:.1f} MB")
