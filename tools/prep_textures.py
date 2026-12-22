"""Packs scanned ground textures into array atlases, prepares leaf/bark/rock textures.
  python prep_textures.py <downloaded tex dir> <model dir> <ez-tree assets dir> <out assets dir>  [bb: pack billboards]"""
import colorsys, glob, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
Image.MAX_IMAGE_PIXELS = None
TEX, MDL, EZ, OUT = sys.argv[1:5]
L = 'leafy_grass forrest_ground_01 mud_forest rocky_trail_02 mossy_rock snow_02 coast_sand_01 river_small_rocks'.split()
op = lambda f, m='RGB': np.asarray(Image.open(f).convert(m))

def bleed(a):
    """extend leaf colour under transparent pixels so mipmaps have no dark halo"""
    i = nd.distance_transform_edt(a[..., 3] < 128, return_distances=False, return_indices=True)
    a = a.copy(); a[..., :3] = a[i[0], i[1], :3]; return a

if 'bb' in sys.argv:
    fs = [f'{OUT}/plants/_bb{i}.png' for i in range(6)]; W = np.zeros((1024, 2048, 4), np.uint8)
    for i, f in enumerate(fs): W[i // 4 * 512:i // 4 * 512 + 512, i % 4 * 512:i % 4 * 512 + 512] = bleed(op(f, 'RGBA')); os.remove(f)
    Image.fromarray(W).save(f'{OUT}/plants/billboards.png'); sys.exit()
al, nr = [], []
for t in L:
    d = op(f'{TEX}/{t}_Diffuse.jpg'); h = op(f'{TEX}/{t}_Displacement.jpg', 'L').astype(float); lo, hi = np.percentile(h, [1, 99]); h = np.clip((h - lo) / (hi - lo + 1e-6), 0, 1) * 255
    n = op(f'{TEX}/{t}_nor_gl.jpg'); a = op(f'{TEX}/{t}_arm.jpg')
    al.append(np.dstack([d, h.astype(np.uint8)])); nr.append(np.dstack([n[..., 0], n[..., 1], a[..., 1], a[..., 0]])); print(t, d.reshape(-1, 3).mean(0).round())
# 2 x 4 slices, lossless WebP without the lowest bit: GitHub refuses files over 100 MB
for n, a in (('albedo_h', al), ('normal_ra', nr)): Image.fromarray(np.vstack([np.hstack(a[i:i + 2]) for i in range(0, 8, 2)]) & 0xFE).save(f'{OUT}/ground/{n}.webp', lossless=True, quality=30, method=2)
def leaf(n, out, f=None):
    a = np.asarray(Image.open(f'{EZ}/leaves/{n}_color.png').convert('RGBA').resize((1024, 1024), Image.LANCZOS)); a = bleed(a)
    if f: a = np.dstack([np.clip(f(a[..., :3] / 255.0), 0, 1) * 255, a[..., 3]]).astype(np.uint8)
    # drop a little of the bare stem side margins by using the full card
    Image.fromarray(a).save(f'{OUT}/plants/leaf_{out}.png')
def green(c):                      # autumn aspen -> summer birch
    l = c.mean(-1, keepdims=True); y = np.clip((c[..., :1] - c[..., 2:]) * 1.6, 0, 1); return c * (1 - y) + y * l * np.array([.72, 1.18, .28]) 
leaf('pine', 'pine', lambda c: c * np.array([.80, .86, .82])); leaf('aspen', 'birch', green); leaf('oak', 'oak', lambda c: c * np.array([.72, .80, .62])); leaf('ash', 'ash', lambda c: c * np.array([.9, .95, .8]))
for b in ('pine', 'birch', 'oak'):
    for s, k in (('color', ''), ('normal', '_n')): Image.open(f'{EZ}/bark/{b}_{s}_1k.jpg').convert('RGB').save(f'{OUT}/plants/bark_{b}{k}.jpg', quality=92)
for m, o in dict(rock_moss_set_01='mossa', rock_moss_set_02='mossb', boulder_01='boulder', namaqualand_boulder_03='nama', namaqualand_cliff_02='cliffa', mountainside='cliffb', fern_02='fern', dead_tree_trunk='log', tree_stump_01='stump').items():
    D = f'{OUT}/' + ('plants' if o in ('fern', 'log', 'stump') else 'rocks')
    for k, q in (('diff', ''), ('nor', '_n'), ('arm', '_arm'), ('rough', '_arm')):
        f = glob.glob(f'{MDL}/{m}/**/*_{k}_*.jpg', recursive=True) + glob.glob(f'{MDL}/{m}/**/*_{k}_*.png', recursive=True)
        if f: im = Image.open(f[0]); im.convert('RGBA' if im.mode == 'RGBA' and k == 'diff' else 'RGB').save(f'{D}/{o}{q}.png' if o == 'fern' and k == 'diff' else f'{D}/{o}{q}.jpg', **({} if o == 'fern' and k == 'diff' else dict(quality=92)))
        else: print('no', k, m)
fa = f'{os.path.dirname(TEX)}/fern/a.png'
if os.path.exists(fa):
    d = np.asarray(Image.open(f'{OUT}/plants/fern.png').convert('RGB')); Image.fromarray(bleed(np.dstack([d, op(fa, 'L')]))).save(f'{OUT}/plants/fern.png')
