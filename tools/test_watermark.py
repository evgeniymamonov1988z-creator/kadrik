"""Check that the demo watermark covers every grid cell of extracted frames."""
import os
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import demo_mark


def check():
    from PIL import Image
    with tempfile.TemporaryDirectory(prefix='kadrik-watermark-') as tmp:
        for language in ('ru', 'en'):
            for width, height in ((640, 360), (1280, 720)):
                path = os.path.join(tmp, f'{language}-{width}.png')
                Image.new('RGB', (width, height), (20, 20, 20)).save(path)
                demo_mark.stamp_image(path, language)
                im = Image.open(path).convert('L')
                for row in range(demo_mark.GRID):
                    for col in range(demo_mark.GRID):
                        cell = im.crop((width * col // demo_mark.GRID, height * row // demo_mark.GRID,
                                        width * (col + 1) // demo_mark.GRID,
                                        height * (row + 1) // demo_mark.GRID))
                        lo, hi = cell.getextrema()
                        assert hi > 60, (language, width, row, col, hi)
    print('watermark ok')


if __name__ == '__main__':
    check()
