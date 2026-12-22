"""Cuts CC0 field recordings (bigsoundbank.com, Joseph Sardin) into seamless loops and one-shots for the game.
  python gen_sounds.py <folder with 0698.ogg, 1451.ogg ...> ../assets/audio"""
import subprocess, sys
import numpy as np, soundfile
SRC, OUT = sys.argv[1:3]; SR = 44100; g = np.random.default_rng(6)


def load(i, a=0, n=None):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(a), '-i', f'{SRC}/{i}.ogg'] + (['-t', str(n)] if n else []) + ['-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'], stdout=subprocess.PIPE).stdout
    return np.frombuffer(raw, '<f4').reshape(-1, 2).astype(float)


def band(x, lo, hi):
    F = np.fft.rfftfreq(len(x), 1 / SR)[:, None]; return np.fft.irfft(np.fft.rfft(x, axis=0) / (1 + (lo / np.maximum(F, 1)) ** 4) / (1 + (F / hi) ** 4), len(x), axis=0)


def loop(x, fade=2.0):
    """folds the end over the beginning with equal power, so the join cannot be heard"""
    f = int(fade * SR); t = np.linspace(0, np.pi / 2, f)[:, None]; y = x[:-f].copy(); y[:f] = x[:f] * np.sin(t) + x[-f:] * np.cos(t); return y


def even(x, win=1.5, k=.7):
    """evens out slow changes in level: a loop with one loud moment gives itself away"""
    n = int(win * SR); e = np.sqrt(np.convolve((x ** 2).mean(1), np.ones(n) / n, 'same') + 1e-9); return x * ((e.mean() / e) ** k)[:, None]


def save(name, x, rms=None, peak=.85):
    x = x - x.mean(0)
    if rms: x = x * 10 ** (rms / 20) / np.sqrt((x ** 2).mean()); x = np.where(abs(x) > .7, np.sign(x) * (.7 + .3 * np.tanh((abs(x) - .7) / .3)), x)
    else: x = x / abs(x).max() * peak
    with soundfile.SoundFile(f'{OUT}/{name}.ogg', 'w', SR, 2, format='OGG', subtype='VORBIS') as f:
        for a in range(0, len(x), SR): f.write(np.clip(x[a:a + SR], -1, 1))    # libsndfile overflows its stack on long blocks
    print(name, round(len(x) / SR, 1), 's')


def grains(parts, sec, rate, size=(.12, .4)):
    """a rolling tyre from footsteps: many short overlapping pieces of the loud parts"""
    n = int(sec * SR); out = np.zeros((n, 2)); e = np.convolve((parts ** 2).mean(1), np.ones(2205) / 2205, 'same'); good = np.where(e > np.quantile(e, .6))[0]
    for _ in range(int(sec * rate)):
        L = int(g.uniform(*size) * SR); a = min(int(g.choice(good)), len(parts) - L - 1); i = (int(g.uniform(0, n)) + np.arange(L)) % n; p = g.uniform(.3, .7); out[i] += parts[a:a + L] * np.hanning(L)[:, None] * np.array([1 - p, p]) * g.uniform(.5, 1.2)
    return out


def rumble(sec, lo, hi): return band(g.normal(size=(int(sec * SR), 2)), lo, hi)


L = [('breeze', 908, 6, 34, -24), ('leaves', 904, 0, 34, -25), ('surf', 698, 4, 62, -19), ('lap', 1447, 0, 50, -24), ('stream', 2754, 5, 30, -22), ('falls', 3222, 5, 30, -20), ('dawn', 1906, 0, 80, -25), ('birds', 2749, 0, 80, -25),
     ('nightingale', 3085, 0, 80, -26), ('crickets', 1020, 0, 34, -27), ('night', 3187, 1, 23, -28), ('frogs', 998, 20, 50, -26), ('rain', 1294, 45, 34, -21), ('gulls', 2573, 0, 70, -26)]
for n, i, a, d, r in L: x = load(f'{i:04d}', a, d); save(n, loop(even(x) if n in ('breeze', 'leaves', 'stream', 'falls', 'rain') else x), r)
gale = even(load('1451', 28, 50), 3, .4); save('gale', loop(gale), -19); howl = load('0155', 0, 42); save('howl', loop(band(howl, 180, 4000)), -23)
# tornado: the gale slowed to 45 %, a freight-train rumble that beats, and the howl on top
slow = np.stack([np.interp(np.arange(0, 20 * SR) * .45, np.arange(len(gale)), gale[:, c]) for c in (0, 1)], 1); t = np.arange(20 * SR) / SR
def nz(x): return x / np.sqrt((x ** 2).mean())
save('tornado', loop(nz(slow) + nz(rumble(20, 22, 95)) * (1.2 + .5 * np.sin(2 * np.pi * 3.1 * t) * np.sin(2 * np.pi * .23 * t))[:, None] * 1.1 + nz(band(howl[:20 * SR], 300, 2500)) * .35), -15)
fire = load('0988', 0, 40); save('fire', loop(even(fire, 3, .8)), -24)
save('mud', loop(band(grains(load('0495'), 7, 26), 60, 5000), 1), -20); save('gravel', loop(grains(np.concatenate([load('1284', 4, 12), load('3216')]), 9, 60, (.08, .3)), 1), -20)
save('snow', loop(grains(load('3363'), 8, 34), 1), -20); save('idle', loop(load('1145', 3, 28)), -18)
for k, i in enumerate(('3113', '3114', '3115', '3179', '3180')):
    x = load(i); e = abs(x).max(1); s = max(0, int(np.argmax(e > .12)) - 2000); save(f'thunder{k + 1}', x[s:])
for k, (i, a, d) in enumerate((('1763', 0, 8), ('1764', 0, 7), ('0429', 14, 13))): save(f'owl{k + 1}', load(i, a, d), None, .6)
for k, i in enumerate(('1519', '1521', '1520')): x = load(i); s = max(0, int(np.argmax(abs(x).max(1) > .15)) - 800); save(f'splash{k + 1}', x[s:s + 3 * SR])


def thump(f, dec, sec=.7): q = np.arange(int(sec * SR)) / SR; return (np.sin(2 * np.pi * f * q * (1 - .18 * np.minimum(q * 4, 1))) * np.exp(-q * dec))[:, None] * np.ones((1, 2))
def lay(sec, *p):
    o = np.zeros((int(sec * SR), 2))
    for x, at, v in p: i = int(at * SR); n = min(len(x), len(o) - i); o[i:i + n] += x[:n] / max(abs(x[:n]).max(), 1e-6) * v
    return o * np.minimum(1, (len(o) - np.arange(len(o))) / (.15 * SR))[:, None]
def onset(x, d, k=0): e = np.convolve(abs(x).max(1), np.ones(200) / 200, 'same'); i = int(np.argsort(e)[-1 - k]); return x[max(0, i - 500):i + int(d * SR)]
twig, twig2, metal, metal2, metal3, stones, ice = load('1299'), load('1300'), load('1771'), load('1773'), load('1775'), load('1022'), load('2205')
body = lambda s: band(g.normal(size=(int(.5 * SR), 2)) * np.exp(-np.arange(int(.5 * SR)) / SR * s)[:, None], 70, 900)
def rustle(k): x = even(load('0904', 4 + k, 2.2)); return x * np.hanning(len(x))[:, None]
# hitting a tree: body thud, trunk crack, twigs, then leaves raining down
for k, (f, tw) in enumerate(((58, twig), (49, twig2), (66, twig))):
    save(f'tree{k + 1}', lay(2.4, (thump(f, 11), 0, .9), (body(14), 0, .7), (onset(tw, .6), .015, .75), (onset(metal, .5), .01, .22), (onset(band(twig, 900, 9000), 1.5), .12, .3), (rustle(k), .15, .35)))
for k, m in enumerate((metal, metal2, metal3)): save(f'rock{k + 1}', lay(1.8, (thump(72 + 9 * k, 14), 0, .8), (body(20), 0, .6), (onset(m, 1.2), .004, .6), (onset(band(stones, 200, 9000), 1.4), .03, .45)))
save('scrape', lay(1.2, (thump(52, 13), 0, .8), (body(9), 0, .8), (onset(stones, 1.0), .02, .35)))
save('door', load('1276', 0, 3.2))
