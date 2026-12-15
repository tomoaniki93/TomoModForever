"""TGA helpers: read (via Pillow), write RLE-compressed truecolour TGA (type 10)."""
import struct, numpy as np
from PIL import Image

def rle_encode_rows(px, bpp):
    # px: HxWxC uint8 in BGR(A) order, rows in file order. Packets may not cross rows (safer).
    out = bytearray()
    for row in px:
        n = row.shape[0]
        pix = [bytes(row[i]) for i in range(n)]
        i = 0
        while i < n:
            # run length
            j = i + 1
            while j < n and j - i < 128 and pix[j] == pix[i]:
                j += 1
            if j - i >= 2:
                out.append(0x80 | (j - i - 1)); out += pix[i]; i = j; continue
            # raw packet
            j = i + 1
            while j < n and j - i < 128 and not (j + 1 < n and pix[j] == pix[j + 1]):
                j += 1
            out.append(j - i - 1)
            for k in range(i, j): out += pix[k]
            i = j
    return bytes(out)

def save_rle(img, path):
    img = img.convert("RGBA") if img.mode in ("RGBA", "LA", "P") or "transparency" in img.info else img.convert("RGB")
    a = np.asarray(img)
    h, w = a.shape[:2]
    if a.shape[2] == 4:
        bgr = a[:, :, [2, 1, 0, 3]]; bpp = 32; desc = 8
    else:
        bgr = a[:, :, [2, 1, 0]]; bpp = 24; desc = 0
    rows = bgr[::-1]  # bottom-up origin (standard)
    data = rle_encode_rows(np.ascontiguousarray(rows), bpp)
    hdr = struct.pack("<BBBHHBHHHHBB", 0, 0, 10, 0, 0, 0, 0, 0, w, h, bpp, desc)
    with open(path, "wb") as f:
        f.write(hdr); f.write(data)

def load(path):
    im = Image.open(path); im.load(); return im
