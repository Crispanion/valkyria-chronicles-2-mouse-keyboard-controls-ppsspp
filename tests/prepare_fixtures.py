from pathlib import Path
import argparse
from PIL import Image
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'tests' / 'fixtures'
OUT.mkdir(exist_ok=True)
parser = argparse.ArgumentParser(description='Normalize game viewport images for recognition tests.')
for name in ('camera', 'aim', 'deployment'):
    parser.add_argument('--' + name, type=Path, default=OUT / (name + '.png'),
                        help='Input viewport image; defaults to the bundled normalized reference.')
parser.add_argument('--deployment-crop', nargs=4, type=int, metavar=('LEFT', 'TOP', 'RIGHT', 'BOTTOM'),
                    help='Optional game viewport crop for a replacement deployment screenshot.')
args = parser.parse_args()
sources = {name: getattr(args, name) for name in ('camera', 'aim', 'deployment')}
for name, source in sources.items():
    im = Image.open(source).convert('RGB')
    if name == 'deployment' and args.deployment_crop:
        im = im.crop(tuple(args.deployment_crop))
    im = im.resize((480, 270), Image.Resampling.BOX)
    im.save(OUT / f'{name}.png')
    if name != 'deployment':
        im.crop((185, 202, 295, 224)).resize((880, 176)).save(OUT / f'{name}-label.png')
    rgba = np.array(im.convert('RGBA'))[:, :, [2, 1, 0, 3]]
    (OUT / f'{name}.bgra').write_bytes(rgba.tobytes())
print('Prepared normalized reference frames and label crops.')
