"""Voices of the farm animals, made from a buzzing source and the resonances of a throat: python gen_farm_sounds.py ../assets/audio"""
import sys
import numpy as np, soundfile as sf
from scipy.signal import lfilter
R = 44100
def voice(sec, f0, formants, rough, shake, breath, seed):
    """f0(t 0..1) in Hz; formants(t) -> [(frequency, width, gain)]; shake: (rate Hz, depth) of the tremble"""
    g = np.random.default_rng(seed); n = int(sec * R); t = np.arange(n) / n; s = np.arange(n) / R; drift = np.interp(s, np.arange(0, sec + .03, .03), g.normal(0, rough, len(np.arange(0, sec + .03, .03)))); tr = np.sin(2 * np.pi * shake[0] * s + 1.0)
    ph = np.cumsum(f0(t) * (1 + drift + .035 * shake[1] * tr)) / R; x = 2 * (ph % 1) - 1; x = x * .7 + .3 * np.sign(np.sin(2 * np.pi * ph)) + breath * g.normal(size=n); out = np.zeros(n); B = 512
    for i in range(3):      # each resonance glides, block by block
        z = np.zeros(2)
        for a in range(0, n, B): f, w, k = formants(t[a])[i]; r = np.exp(-np.pi * w / R); y, z = lfilter([k * (1 - r)], [1, -2 * r * np.cos(2 * np.pi * f / R), r * r], x[a:a + B], zi=z); out[a:a + B] += y
    env = np.minimum(1, t / .08) * np.minimum(1, (1 - t) / .22) ** 1.3 * (1 - shake[1] * .5 * (1 + tr)); out *= env; out = np.r_[out, np.zeros(R // 4)]; echo = np.zeros_like(out); d = int(.09 * R); echo[d:] = out[:-d] * .12; out += echo; return (out / abs(out).max() * .8).astype(np.float32)
O = sys.argv[1]
sheep = lambda t: [(620 + 260 * np.sin(np.pi * t), 110, 1.0), (1500 + 250 * t, 170, .7), (2700, 260, .35)]
cow = lambda t: [(260 + 330 * np.sin(np.pi * min(t * 1.25, 1)) ** 1.5, 80, 1.0), (760 + 420 * np.sin(np.pi * min(t * 1.2, 1)), 130, .5), (2300, 300, .10)]
for i, (sec, f) in enumerate([(.95, 315), (.75, 390), (1.15, 270)]): sf.write(f'{O}/sheep{i + 1}.wav', voice(sec, lambda t: f * (1 + .10 * np.sin(np.pi * t) - .08 * t), sheep, .012, (8.5 + i, .55), .10, i), R)
for i, (sec, f) in enumerate([(2.1, 112), (1.6, 128)]): sf.write(f'{O}/cow{i + 1}.wav', voice(sec, lambda t: f * (1 + .32 * np.sin(np.pi * np.minimum(t * 1.15, 1)) ** 2 - .12 * t), cow, .008, (5.0, .06), .05, 9 + i), R)
print('ok')
