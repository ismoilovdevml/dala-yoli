"""Synthesises the wiper stroke, the crack of a breaking trunk, the fall of a tree, the geyser and the lava lake.
  python gen_fx_sounds.py ../assets/audio"""
import sys
import numpy as np, soundfile
SR = 44100; g = np.random.default_rng(11); out = sys.argv[1]


def band(x, lo, hi): F = np.fft.rfftfreq(len(x), 1 / SR); return np.fft.irfft(np.fft.rfft(x) / (1 + (lo / np.maximum(F, 1)) ** 4) / (1 + (F / hi) ** 4), len(x))


def nz(sec, lo, hi): x = band(g.normal(size=int(sec * SR)), lo, hi); return x / np.sqrt((x ** 2).mean())


def save(n, x, peak): x = x / abs(x).max() * peak; k = 400; x[:k] *= np.linspace(0, 1, k); x[-2000:] *= np.linspace(1, 0, 2000); soundfile.write(f'{out}/{n}.wav', x, SR, subtype='PCM_16')


def snaps(sec, times, amp):
    x = np.zeros(int(sec * SR))
    for t, a in zip(times, amp):
        n = int(.09 * SR); q = np.arange(n) / SR; y = nz(.09, 300, 7000)[:n] * np.exp(-q * 85)
        for f in g.uniform(260, 1900, 5): y += .8 * np.sin(2 * np.pi * f * q + g.uniform(0, 6)) * np.exp(-q * g.uniform(45, 110))
        i = int(t * SR); m = min(n, len(x) - i); x[i:i + m] += a * y[:m]
    return x


t = np.arange(int(1.1 * SR)) / SR; e = np.sin(np.pi * np.clip(t / .5, 0, 1)) ** 1.5 + .8 * np.sin(np.pi * np.clip((t - .55) / .5, 0, 1)) ** 1.5
save('wiper', nz(1.1, 250, 1500) * e + .5 * np.sin(2 * np.pi * 62 * t) * np.exp(-((t - .52) / .025) ** 2) * 3, .5)
ts = np.concatenate([[0, .02, .045], np.sort(g.uniform(.05, 1.1, 26))]); n = np.arange(int(1.6 * SR)) / SR
save('crack', snaps(1.6, ts, np.concatenate([[3, 2.4, 1.8], g.uniform(.2, 1, 26) * np.exp(-ts[3:] * 1.6)])) + 2.2 * np.sin(2 * np.pi * 75 * n) * np.exp(-n * 14), .85)
n = np.arange(int(2.2 * SR)) / SR; sw = nz(2.2, 900, 7000) * np.exp(-n * 2.6) * .8
save('fall', sw + 5 * np.sin(2 * np.pi * 48 * n * (1 - .1 * n)) * np.exp(-n * 8) + nz(2.2, 40, 220) * np.exp(-n * 7) * 1.8 + snaps(2.2, np.sort(g.uniform(.02, .9, 18)), g.uniform(.2, .8, 18)), .85)


def loop(x, sec=1.0): k = int(sec * SR); w = np.linspace(0, 1, k); y = x[:-k].copy(); y[:k] = y[:k] * np.sqrt(w) + x[-k:] * np.sqrt(1 - w); return y   # the end flows into the start


def seamless(n, x, peak): x = loop(x); soundfile.write(f'{out}/{n}.wav', x / abs(x).max() * peak, SR, subtype='PCM_16')


sec = 9.0; n = np.arange(int(sec * SR)) / SR; sl = np.repeat(g.uniform(.5, 1, 40), len(n) // 40 + 1)[:len(n)]; sl = np.convolve(sl, np.ones(9000) / 9000, 'same')
seamless('geyser', nz(sec, 500, 6500) * sl + nz(sec, 60, 400) * .8 * sl[::-1], .5)
x = nz(sec, 22, 90) * (.6 + .4 * sl) + nz(sec, 90, 500) * .18
for _ in range(46):                                      # slow, fat bubbles bursting
    i = int(g.uniform(0, sec - .5) * SR); q = np.arange(int(.35 * SR)) / SR; x[i:i + len(q)] += g.uniform(.5, 2.2) * np.sin(2 * np.pi * (g.uniform(45, 95) * q + 60 * q ** 2)) * np.exp(-q * 13) * np.clip(q * 90, 0, 1)
seamless('lava', x, .6)
# starter motor: compression strokes over the whine of the gears
n = np.arange(int(1.05 * SR)) / SR; beat = .35 + .65 * np.abs(np.sin(np.pi * 8.5 * n)) ** .7
save('starter', (nz(1.05, 90, 900) * 1.1 + .7 * np.sin(2 * np.pi * 95 * n) + .35 * np.sin(2 * np.pi * (430 + 25 * np.sin(2 * np.pi * 8.5 * n)) * n) + .25 * nz(1.05, 1500, 4000)) * beat * np.clip(n / .04, 0, 1), .6)


# ---- animals
def voice(sec, f, a, partials, breath=.0):  # f(t) pitch, a(t) loudness
    q = np.arange(int(sec * SR)) / SR; ph = 2 * np.pi * np.cumsum(f(q)) / SR; x = sum(k * np.sin(ph * (i + 1) + i * .7) for i, k in enumerate(partials)); return (x + breath * nz(sec, 400, 5000)[:len(q)]) * a(q)


bump = lambda q, c, w: np.exp(-((q - c) / w) ** 2)
n = np.arange(int(2.4 * SR)) / SR; save('blow', nz(2.4, 160, 2600) * (np.clip(n / .05, 0, 1) * np.exp(-np.maximum(n - .35, 0) * 3.2)) + .5 * nz(2.4, 60, 260) * np.exp(-n * 3) + .25 * nz(2.4, 900, 5200) * bump(n, 1.75, .28), .7)
x = np.zeros(int(2.2 * SR))
for c, a in ((.12, 1), (.52, .8), (1.0, 1.1)):
    m = int(.5 * SR); q = np.arange(m) / SR; e = np.clip(q / .05, 0, 1) * np.exp(-q * 7); r = 1 + .7 * np.sign(np.sin(2 * np.pi * 27 * q)) * np.exp(-q * 3); i = int(c * SR); x[i:i + m] += a * e * r * (nz(.5, 90, 620)[:m] + .9 * band(np.sign(np.sin(2 * np.pi * np.cumsum(72 - 24 * q) / SR)), 60, 520))
save('bear', x, .8)
x = np.zeros(int(2.6 * SR))
for i, c in enumerate((.02, .30, .50, .68, .85, 1.02, 1.20, 1.42)):  # thin falling whistles
    d = .26 if i == 0 else .13; y = voice(d, lambda q: 3350 - 90 * i - 2600 * q + 260 * np.sin(2 * np.pi * 38 * q), lambda q: np.sin(np.pi * q / d) ** .8 * (1 if i else .7), (1, .28, .08), .05); j = int(c * SR); x[j:j + len(y)] += y * (1 - .07 * i)
save('eagle', x, .6)
x = np.zeros(int(1.9 * SR))
for c in (.05, .48, .90): y = voice(.20, lambda q: 760 - 1500 * np.abs(q - .05), lambda q: np.clip(q / .015, 0, 1) * np.exp(-q * 16), (1, .8, .6, .45, .3, .2, .1), .35); j = int(c * SR); x[j:j + len(y)] += y
save('fox', x, .6)
# washer: a small pump and the hiss of the jets
n = np.arange(int(1.15 * SR)) / SR; e = np.clip(n / .05, 0, 1) * np.clip((1.15 - n) / .10, 0, 1)
save('washer', (.55 * np.sin(2 * np.pi * (212 * n + 3 * np.sin(2 * np.pi * 3 * n) / 6)) + .3 * np.sin(2 * np.pi * 424 * n) + .18 * np.sin(2 * np.pi * 848 * n) + .5 * nz(1.15, 2500, 9000) * np.clip((n - .12) / .1, 0, 1)) * e, .5)

# tyres on asphalt: rubber that sticks and slips sings a few wandering notes over a rough scrape; and the dull rub of pads and tread under braking
sec = 5.0; n = np.arange(int(sec * SR)) / SR; x = np.zeros(len(n))
for f, a in ((640, 1.0), (715, .8), (860, .55)):
    wander = np.convolve(np.repeat(g.normal(0, 1, 60), len(n) // 60 + 1)[:len(n)], np.ones(5000) / 5000, 'same'); ph = 2 * np.pi * np.cumsum(f * (1 + .045 * wander)) / SR + nz(sec, 5, 60) * .35
    swell = .65 + .35 * np.convolve(np.repeat(g.uniform(-1, 1, 45), len(n) // 45 + 1)[:len(n)], np.ones(6000) / 6000, 'same'); x += a * swell * (np.sin(ph) + .45 * np.sin(2 * ph) + .22 * np.sin(3 * ph) + .08 * np.sin(4 * ph))
seamless('squeal', x + nz(sec, 500, 2600) * .55 + nz(sec, 80, 300) * .35, .7)
seamless('scrub', nz(sec, 70, 420) * (1 + .3 * np.sin(2 * np.pi * 23 * n)) + nz(sec, 500, 1800) * .22, .7)
