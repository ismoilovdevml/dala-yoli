"""Water normals, 3D cloud noise, sound effects and music, all synthesised.
  python gen_media.py <out assets dir>"""
import os, sys, wave
import numpy as np
SR = 44100
OUT = sys.argv[1]
rng = np.random.default_rng(3)

# tileable water normals from a random-phase wave spectrum
n = 512; k = np.fft.fftfreq(n, 1 / n); KX, KY = np.meshgrid(k, k); K = np.hypot(KX, KY) + 1e-6
amp = K ** -1.9 * np.exp(-(3.0 / K) ** 2) * (.35 + .65 * (KX / K) ** 2); h = np.fft.ifft2(amp * np.exp(2j * np.pi * rng.random((n, n)))).real; h /= h.std()
gy, gx = [(np.roll(h, -1, a) - np.roll(h, 1, a)) for a in (0, 1)]; s = 1.6 / gx.std() * .35
N = np.stack([-gx * s, gy * s, np.ones_like(h)], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
from PIL import Image
hn = np.clip((h - h.min()) / (h.max() - h.min()), 0, 1)
Image.fromarray(np.dstack([(N * .5 + .5) * 255, hn * 255]).astype(np.uint8)).save(f'{OUT}/ground/water_n.png')

# 96^3 tileable Perlin-Worley noise for the clouds
def worley(n, c, seed):
    g = np.random.default_rng(seed); pts = g.random((c, c, c, 3)); a = (np.arange(n) + .5) / n * c; Z, Y, X = np.meshgrid(a, a, a, indexing='ij'); best = np.full((n,) * 3, 9.0)
    for dz in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                iz, iy, ix = [np.floor(q).astype(int) + d for q, d in ((Z, dz), (Y, dy), (X, dx))]; p = pts[iz % c, iy % c, ix % c]
                best = np.minimum(best, (iz + p[..., 0] - Z) ** 2 + (iy + p[..., 1] - Y) ** 2 + (ix + p[..., 2] - X) ** 2)
    return 1 - np.clip(np.sqrt(best), 0, 1)
CN = 96
k3 = np.fft.fftfreq(CN, 1 / CN); K3 = np.sqrt(sum(q ** 2 for q in np.meshgrid(k3, k3, k3))) + 1e-6
P3 = np.fft.ifftn(K3 ** -2.6 * (K3 > 1.5) * np.exp(2j * np.pi * rng.random((CN,) * 3))).real; P3 = np.clip(P3 / P3.std() * .17 + .5, 0, 1)
W3 = worley(CN, 4, 1) * .55 + worley(CN, 8, 2) * .3 + worley(CN, 16, 3) * .15; W3 = (W3 - W3.min()) / (W3.max() - W3.min())
C3 = P3 * .5 + W3 * .5; C3 = np.clip((C3 - np.percentile(C3, .5)) / np.ptp(np.percentile(C3, [.5, 99.5])), 0, 1); (C3 * 255).astype(np.uint8).tofile(f'{OUT}/world/cloud.bin')

def save(name, x, loop=True):
    if loop:                                    # crossfade tail into head
        f = int(.12 * SR); t = np.linspace(0, 1, f); y = x[:-f].copy(); y[:f] = x[:f] * np.sqrt(t) + x[-f:] * np.sqrt(1 - t); x = y
    x = x / np.abs(x).max() * .85
    with wave.open(f'{OUT}/audio/{name}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
def band(x, lo, hi):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR); X *= 1 / (1 + (f / hi) ** 4) * (1 - 1 / (1 + (f / max(lo, 1)) ** 4)); return np.fft.irfft(X, len(x))
noise = lambda s: rng.normal(size=int(s * SR))

# six-cylinder engine: one combustion pulse train per loop, integer cycles so it repeats perfectly
def engine(name, rpm, load):
    cyc = rpm / 120.0; ncy = max(4, int(round(cyc * 2.0))); L = int(round(ncy / cyc * SR)); x = np.zeros(L); ph = np.arange(L) / L * ncy
    jit = 1 + rng.normal(size=6) * .10
    for c in range(6):
        p = (ph + c / 6 + rng.normal() * .003) % 1.0; per = 120 / rpm
        x += jit[c] * np.exp(-p * per * (55 if load else 75)) * np.sin(2 * np.pi * (68 + 9 * c % 13) * p * per)
        x += jit[c] * .55 * np.exp(-p * per * 160) * np.sin(2 * np.pi * (185 + 14 * c) * p * per) * (1.4 if load else .6)
    X = np.fft.rfft(x); f = np.fft.rfftfreq(L, 1 / SR); X *= 1 / (1 + (f / (2600 if load else 1100)) ** 2); x = np.fft.irfft(X, L)
    nz = np.fft.irfft(np.fft.rfft(rng.normal(size=L)) / (1 + (f / 900) ** 2) * (f > 60), L); x = x / x.std() + nz / nz.std() * (.16 if load else .10) * (1 + .6 * np.sin(2 * np.pi * ph * 3))
    x = np.tanh(x * (.9 if load else .55)); x = x / np.abs(x).max() * .8
    with wave.open(f'{OUT}/audio/{name}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
engine('engine_low', 1200, False); engine('engine_mid', 2400, True); engine('engine_high', 4200, True)
t = np.arange(8 * SR) / SR
save('wind', band(noise(8), 90, 520) * (1 + .5 * np.sin(2 * np.pi * t / 4) + .25 * np.sin(2 * np.pi * t / 1.6)))
save('water', band(noise(6), 350, 3200) * (1 + .3 * band(noise(6), 1, 9) / band(noise(6), 1, 9).std() * .4) + band(noise(6), 120, 500) * .8)
g = band(noise(4), 250, 2600); c = (rng.random(4 * SR) > .9965) * rng.exponential(1, 4 * SR); k = np.exp(-np.arange(500) / 60) * np.sin(np.arange(500) * .35); save('gravel', g / g.std() * .35 + np.convolve(c, k)[:4 * SR] * 2.2)
m = band(noise(4), 60, 700); save('mud', m * (1 + .8 * np.sin(2 * np.pi * np.arange(4 * SR) / SR * 5.5)))
b = np.zeros(14 * SR)
for _ in range(34):                              # sparse bird calls
    s0 = int(rng.uniform(0, 12.8) * SR); f0 = rng.uniform(2300, 5200); v = rng.uniform(.1, 1) ** 1.5
    for r in range(rng.integers(1, 6)):
        d = rng.uniform(.05, .15); q = np.arange(int(d * SR)) / SR; f = f0 * (1 + rng.uniform(-.2, .25) * q / d + .03 * np.sin(2 * np.pi * 28 * q)); y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * q / d) ** 1.5 * v
        a = s0 + int(r * (d + .05) * SR); b[a:a + len(y)] += y[:max(0, len(b) - a)]
rv = band(noise(1.1), 800, 6000) * np.exp(-np.arange(int(1.1 * SR)) / SR * 5); b = b + np.convolve(b, rv / np.abs(rv).sum() * 5)[:len(b)]; save('birds', b)
q = np.arange(int(.5 * SR)) / SR; save('hit', np.sin(2 * np.pi * 62 * q) * np.exp(-q * 16) + band(noise(.5), 100, 1800)[:len(q)] * np.exp(-q * 26) * .8, False)
q = np.arange(int(1.6 * SR)) / SR; save('discover', sum(np.sin(2 * np.pi * f * np.clip(q - d, 0, 9)) * np.exp(-np.clip(q - d, 0, 9) * 3.2) * (q > d) for f, d in ((523, 0), (784, .12), (1046, .24))), False)

save('rain', band(noise(6), 900, 9000) + band(noise(6), 150, 900) * .5)
save('skid', band(noise(3), 500, 1500) * (1 + .5 * np.sin(2 * np.pi * np.arange(3 * SR) / SR * 31)) + band(noise(3), 1500, 5000) * .5)
save('snow', band(noise(4), 180, 1600) * (.7 + .5 * np.abs(band(noise(4), 5, 40)) / np.abs(band(noise(4), 5, 40)).max()))
q = np.arange(int(1.4 * SR)) / SR; save('splash', band(noise(1.4), 220, 5200)[:len(q)] * (np.minimum(q * 40, 1) * np.exp(-q * 4.2)), False)
q = np.arange(5 * SR) / SR; th = band(noise(5), 20, 260) * np.exp(-q * .9) * (1 + 1.6 * np.exp(-((q - .35) / .12) ** 2) + np.exp(-((q - 1.1) / .3) ** 2)); save('thunder', th * np.minimum(q * 25, 1), False)
q = np.arange(int(.32 * SR)) / SR; save('clunk', np.sin(2 * np.pi * 95 * q) * np.exp(-q * 38) + np.sin(2 * np.pi * 410 * q) * np.exp(-q * 70) * .3 + band(noise(.4), 200, 1200)[:len(q)] * np.exp(-q * 60) * .4, False)
q = np.arange(2 * SR) / SR; t2 = 4 * SR; q = np.arange(t2) / SR; save('crickets', np.sin(2 * np.pi * 4300 * q) * np.clip(np.sin(2 * np.pi * 26 * q), 0, 1) ** 2 * (np.sin(2 * np.pi * .75 * q) > -.1) + .6 * np.sin(2 * np.pi * 3900 * q) * np.clip(np.sin(2 * np.pi * 21 * q), 0, 1) ** 2 * (np.sin(2 * np.pi * q * .5 + 1) > .2))
q = np.arange(int(1.6 * SR)) / SR; f = 320 + 260 * np.sin(np.pi * np.clip(q / 1.3, 0, 1)) ** .7; save('elk', sum(np.sin(2 * np.pi * np.cumsum(f * m) / SR) / m ** 1.4 for m in (1, 2, 3, 4, 5)) * np.sin(np.pi * np.clip(q / 1.5, 0, 1)) ** .6, False)

# music: slow generative pieces for soft piano, pads and plucks, rendered in stereo
def music(name, root, prog, bpm, seed, bright):
    g = np.random.default_rng(seed); beat = 60 / bpm; L = int((len(prog) * 8 * beat + 5) * SR); mix = np.zeros((L, 2)); hz = lambda n: 440 * 2 ** ((n - 69) / 12)
    def put(x, at, pan): i = int(at * SR); n = min(len(x), L - i); mix[i:i + n, 0] += x[:n] * np.sqrt(.5 - pan / 2); mix[i:i + n, 1] += x[:n] * np.sqrt(.5 + pan / 2)
    def piano(n, dur, vel):
        t = np.arange(int(dur * SR)) / SR; f = hz(n); B = 4e-4; x = sum(np.sin(2 * np.pi * f * m * np.sqrt(1 + B * m * m) * t + m) * np.exp(-t * (.55 + .32 * m + f / 900)) / m ** (1.75 - bright) for m in range(1, 9)); return x * vel * np.minimum(t * 220, 1) * np.minimum((dur - t) * 6, 1)
    def pad(n, dur, vel):
        t = np.arange(int(dur * SR)) / SR; f = hz(n); x = sum(np.sin(2 * np.pi * f * (1 + d) * m * t + g.uniform(0, 6)) / m ** 2.1 for d in (-.0028, 0, .0031) for m in (1, 2, 3, 4)); return x * vel * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** .7
    for i, (deg, ch) in enumerate(prog):
        t0 = i * 8 * beat; ns = [root + deg + c for c in ch]
        for j, n in enumerate(ns): put(pad(n, 8 * beat + 2.6, .055), t0, (j - 1.5) * .4)
        put(piano(root + deg - 12, 7 * beat, .30), t0, -.1); put(pad(root + deg - 24 + 12, 8 * beat + 1.5, .10), t0, 0)
        sc = sorted(ns + [n + 12 for n in ns])
        for b in np.arange(0, 8, .5):
            if g.random() < (.55 if b % 1 == 0 else .38): put(piano(sc[int(np.clip(g.normal(len(sc) * .55, 1.8), 0, len(sc) - 1))] + 12 * (g.random() < .25), 3.2, g.uniform(.07, .19)), t0 + b * beat + g.uniform(0, .025), g.uniform(-.6, .6))
    ir = rng.normal(size=(int(3.2 * SR), 2)) * np.exp(-np.arange(int(3.2 * SR)) / SR * 1.9)[:, None]; n = L + len(ir)
    for c in (0, 1): F = np.fft.rfft(ir[:, c], n); f = np.fft.rfftfreq(n, 1 / SR); w = np.fft.irfft(np.fft.rfft(mix[:, c], n) * F / (1 + (f / 3500) ** 2), n)[:L]; mix[:, c] += w / np.abs(w).max() * np.abs(mix[:, c]).max() * .55
    mix = mix / np.abs(mix).max() * .8; mix[-SR * 3:] *= np.linspace(1, 0, SR * 3)[:, None]
    p = f'{OUT}/audio/{name}'
    with wave.open(p + '.wav', 'wb') as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix * 32767).astype('<i2').tobytes())
    os.system(f'ffmpeg -v error -y -i "{p}.wav" -c:a libmp3lame -q:a 4 "{p}.mp3"'); os.remove(p + '.wav')
M7, m7, A9 = (0, 4, 7, 11), (0, 3, 7, 10), (0, 4, 7, 14)
music('music_dawn', 60, [(0, M7), (9, m7), (5, M7), (7, A9)] * 3 + [(4, m7), (9, m7), (5, M7), (0, A9)], 62, 1, .15)
music('music_road', 57, [(0, m7), (8, M7), (3, A9), (10, A9)] * 4, 84, 2, .35)
music('music_dusk', 62, [(0, M7), (4, m7), (7, A9), (5, M7), (2, m7), (9, m7), (5, M7), (7, A9)] * 2, 56, 3, .05)
