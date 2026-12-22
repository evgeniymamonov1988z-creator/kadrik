"""Build-time edition and demo watermark for extracted frames.

DEMO_EDITION is changed to False only by the full-edition build before compilation.
No trial dates, activation files or keys are used.
"""
import os

# Changed to False only by the full-edition build, before compilation.
DEMO_EDITION = True
WATERMARK_TEXTS = {'ru': 'Кадрик — ДЕМО', 'en': 'Kadrik — DEMO'}
GRID = 3


def watermark_text(language='ru'):
    return WATERMARK_TEXTS['en' if str(language).lower().startswith('en') else 'ru']


def _font_path():
    if os.name == 'nt':
        fonts = os.path.join(os.environ.get('WINDIR', r'C:\Windows'), 'Fonts')
        candidates = [os.path.join(fonts, name) for name in ('arial.ttf', 'segoeui.ttf')]
    else:
        candidates = ['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
                      '/usr/share/fonts/truetype/liberation2/LiberationSans-Regular.ttf']
    for path in candidates:
        if os.path.isfile(path):
            return path
    raise RuntimeError('Watermark font not found; DEMO extraction cannot continue without a watermark')


def stamp_image(path, language='ru'):
    """Draw a permanent translucent tiled watermark onto an extracted frame (PNG/JPG)."""
    from PIL import Image, ImageDraw, ImageFont
    font_path = _font_path()
    text = watermark_text(language)
    base = Image.open(path)
    w, h = base.size
    rgba = base.convert('RGBA')
    overlay = Image.new('RGBA', rgba.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    size = max(12, int(min(w, h) / 12))
    font = ImageFont.truetype(font_path, size)
    try:
        box = draw.textbbox((0, 0), text, font=font)
        tw = box[2] - box[0]
        th = box[3] - box[1]
    except Exception:
        tw, th = font.getsize(text)
    stroke = max(1, size // 40)
    for row in range(GRID):
        for col in range(GRID):
            cx = w * (col + 0.5) / GRID
            cy = h * (row + 0.5) / GRID
            draw.text((cx - tw / 2.0, cy - th / 2.0), text, font=font,
                      fill=(255, 255, 255, 80),
                      stroke_width=stroke, stroke_fill=(0, 0, 0, 70))
    out = Image.alpha_composite(rgba, overlay).convert('RGB')
    ext = os.path.splitext(str(path))[1].lower()
    if ext in ('.jpg', '.jpeg'):
        out.save(path, quality=95)
    else:
        out.save(path)
    return path


def verify_frame(path, language='ru'):
    """True if the frame contains the expected watermark pattern (for self-tests)."""
    from PIL import Image, ImageStat
    im = Image.open(path).convert('L')
    w, h = im.size
    text = watermark_text(language)
    # The watermark area must contain bright pixels in every grid cell.
    hit_cells = 0
    for row in range(GRID):
        for col in range(GRID):
            cell = im.crop((int(w * col / GRID), int(h * row / GRID),
                            int(w * (col + 1) / GRID), int(h * (row + 1) / GRID)))
            extrema = cell.getextrema()
            if extrema and extrema[1] > 160:
                hit_cells += 1
    return hit_cells >= GRID * GRID
