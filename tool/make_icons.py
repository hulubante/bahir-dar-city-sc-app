"""Builds the launcher icon images from the club crest on the website."""
from PIL import Image
crest = Image.open('assets/crest.png').convert('RGBA')
crest = crest.crop(crest.getbbox())
def place(size, frac, bg):
    c = Image.new('RGBA', (size, size), bg)
    w, h = crest.size; k = size * frac / max(w, h)
    im = crest.resize((round(w * k), round(h * k)), Image.LANCZOS)
    c.alpha_composite(im, ((size - im.width) // 2, (size - im.height) // 2))
    return c
place(1024, 0.80, (255, 255, 255, 255)).save('assets/icon.png')
place(1024, 0.50, (0, 0, 0, 0)).save('assets/icon_fg.png')
place(512, 0.70, (0, 0, 0, 0)).save('assets/crest_splash.png')
print('icons ok')
