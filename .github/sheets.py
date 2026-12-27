"""Puts pictures side by side and prints them as text, without those that look like the one before."""
import base64, glob, io, os, sys
from PIL import Image, ImageChops, ImageStat

for folder in sorted(glob.glob(sys.argv[1] + '/*')):
    kept, last = [], None
    files = sorted(glob.glob(folder + '/*.png'))
    for f in files:
        try:
            im = Image.open(f).convert('RGB')
        except Exception:
            continue
        im = im.resize((264, round(264 * im.height / im.width)), Image.LANCZOS)
        if last is not None and last.size == im.size:
            if max(ImageStat.Stat(ImageChops.difference(im, last)).mean) < 1.2:
                continue
        kept.append(im); last = im
    print('FOLDER', folder, len(files), 'pictures,', len(kept), 'different')
    for n in range(0, min(len(kept), 105), 21):
        some = kept[n:n + 21]
        w, h = some[0].size
        sheet = Image.new('RGB', (7 * (w + 6), ((len(some) + 6) // 7) * (h + 6)), (20, 20, 20))
        for i, im in enumerate(some):
            sheet.paste(im, (i % 7 * (w + 6), i // 7 * (h + 6)))
        out = io.BytesIO(); sheet.save(out, 'JPEG', quality=74, optimize=True)
        text = base64.b64encode(out.getvalue()).decode()
        name = f'{os.path.basename(folder)}_{n // 21}'
        for k in range(0, len(text), 900):
            print(f'PIC {name} {text[k:k + 900]}')
