"""Synthesizes the voice of every engine: three loops each (low, middle, high revs) from the firing order, the exhaust and the intake.
  python gen_engines.py <audio dir> [names]. scripts/sound.gd blends the loops; the revs they are made for are in REVS there."""
import sys, wave
import numpy as np
SR = 32000; OUT = sys.argv[1]
# cyl: cylinders; bank: loudness of the pulses in firing order (uneven banks make the burble); pipe: exhaust resonances Hz, width; dark: how fast overtones die; knock: diesel clatter; whine: gear or blower whistle [turns per crank turn, loudness]; hiss: turbo and intake air; boom: the deep rumble of a big exhaust felt in the chest; cut: how much of the bright end is left
V = {
    'diesel': dict(cyl=4, revs=(900, 1900, 3400), bank=[1, .94, 1.04, .97], pipe=[(95, 45), (230, 90), (900, 500)], dark=1.25, knock=.34, whine=(0, 0), hiss=0.05, boom=.9, cut=.6),
    'diesel5': dict(cyl=8, revs=(800, 1700, 3200), bank=[1, .8, 1.1, .9, .82, 1.06, .9, 1], pipe=[(80, 40), (190, 80), (800, 500)], dark=1.15, knock=.26, whine=(0, 0), hiss=0.03, boom=1.0, cut=.55),
    'turbo': dict(cyl=6, revs=(1100, 2600, 4800), bank=[1, .72, 1, .74, 1.02, .7], pipe=[(110, 50), (310, 120), (1300, 700)], dark=1.0, knock=0, whine=(0, 0), hiss=0.05, boom=1.7, cut=.55),
    'six': dict(cyl=6, revs=(1100, 2600, 4800), bank=[1, .86, .98, .88, 1.02, .84], pipe=[(120, 60), (350, 140), (1500, 800)], dark=1.05, knock=0, whine=(0, 0), hiss=0.03, boom=1.5, cut=.6),
    'crawler': dict(cyl=8, revs=(1000, 2500, 5000), bank=[1, .55, .9, 1.1, .5, 1.05, .6, .95], pipe=[(75, 35), (210, 80), (900, 500)], dark=.92, knock=0, whine=(3.1, .05), hiss=0.03, boom=1.0, cut=.65),
    'race': dict(cyl=8, revs=(1300, 3300, 6200), bank=[1, .6, .92, 1.08, .56, 1.04, .66, .96], pipe=[(95, 40), (260, 100), (1400, 800)], dark=.78, knock=0, whine=(2.3, .05), hiss=.05, boom=.7, cut=.8),
    'flat6': dict(cyl=6, revs=(1300, 3400, 6500), bank=[1, .80, 1.05, .78, .98, .84], pipe=[(150, 60), (470, 170), (2100, 900)], dark=.74, knock=0, whine=(5.5, .035), hiss=.10),
    'v8': dict(cyl=8, revs=(1100, 3200, 6300), bank=[1, .52, .9, 1.12, .48, 1.06, .58, .98], pipe=[(85, 35), (240, 90), (1200, 700)], dark=.80, knock=0, whine=(0, 0), hiss=.04, boom=.7, cut=.8),
    'v8sc': dict(cyl=8, revs=(1000, 2800, 5500), bank=[1, .46, .92, 1.15, .42, 1.08, .52, 1], pipe=[(70, 30), (200, 80), (1000, 600)], dark=.84, knock=0, whine=(11.8, .08), hiss=.05, boom=.8, cut=.75),
    'v10': dict(cyl=10, revs=(1500, 4200, 7800), bank=[1, .84, 1.02, .82, 1, .86, 1.04, .8, .98, .85], pipe=[(190, 70), (560, 200), (2600, 1100)], dark=.62, knock=0, whine=(7.3, .03), hiss=.05),
    'v8t': dict(cyl=8, revs=(1400, 3800, 7200), bank=[1, .93, 1.02, .92, .99, .95, 1.03, .9], pipe=[(170, 60), (520, 190), (2300, 1000)], dark=.68, knock=0, whine=(6.1, .03), hiss=.12),
    'six_m': dict(cyl=6, revs=(1200, 3400, 6500), bank=[1, .92, 1.03, .95, .98, .9], pipe=[(135, 50), (420, 150), (1800, 800)], dark=.76, knock=0, whine=(0, 0), hiss=.14)}
V |= {
    'gt3': dict(cyl=6, revs=(1400, 4200, 8000), bank=[1, .86, 1.04, .84, .99, .88], pipe=[(175, 65), (610, 210), (2700, 1100)], dark=.60, knock=0, whine=(6.4, .04), hiss=.07),
    'v8s': dict(cyl=8, revs=(1100, 3200, 6500), bank=[1, .50, .92, 1.13, .46, 1.07, .55, .99], pipe=[(80, 33), (225, 85), (1250, 700)], dark=.78, knock=0, whine=(9.2, .06), hiss=.05, boom=.75, cut=.8),
    'v8old': dict(cyl=8, revs=(1000, 2900, 5700), bank=[1, .40, .88, 1.18, .38, 1.10, .46, 1.02], pipe=[(65, 28), (180, 70), (850, 520)], dark=.86, knock=0, whine=(0, 0), hiss=0.04, boom=.9, cut=.75),
    'ev': dict(cyl=0, revs=(1500, 4500, 9000), hiss=.05)}
def hum(n, q, rpm, k): # an electric truck: the deep growl it plays through its speakers, with only a trace of gear whine
    turns = int(round(2.0 * rpm / 60)); N = int(round(turns * 60 / rpm * SR)); r = np.random.default_rng(sum(map(ord, n)) + k); t = np.arange(N) / N; y = np.zeros(N); L = N / SR; base = [58, 74, 96][k]
    for o, l in ((1, 1.0), (1.5, .55), (2, .8), (3, .5), (4, .28), (5, .16), (7, .07)): h = round(base * o * L); y += l * np.sin(2 * np.pi * h * t + .7 * np.sin(2 * np.pi * round(5 * L) * t + o) + r.uniform(0, 6))
    y = np.tanh(y * .9) + .035 * np.sin(2 * np.pi * 11 * turns * t) * (rpm * 11 / 60 < 2500)
    f = np.fft.rfftfreq(N, 1 / SR); air = np.fft.irfft(np.fft.rfft(r.normal(0, 1, N)) * np.exp(-((np.log(f + 1) - np.log(260)) / .7) ** 2), N); return y + air / np.abs(air).max() * q['hiss'] * 3
def save(n, k, y):
    y = y - y.mean(); y *= .17 / np.sqrt((y ** 2).mean()); y = np.clip(y, -.98, .98); s = wave.open(f'{OUT}/eng_{n}_{k}.wav', 'wb'); s.setnchannels(1); s.setsampwidth(2); s.setframerate(SR); s.writeframes((y * 32767).astype('<i2').tobytes()); s.close(); return y
def voice(n, q, rpm, k):
    if q['cyl'] == 0: y = save(n, k, hum(n, q, rpm, k) * .8); return round(len(y) / SR, 2), round(float(np.abs(y[0] - y[-1])), 3)
    turns = int(round(2.0 * rpm / 60 / 2)) * 2; N = int(round(turns * 60 / rpm * SR)); f0 = SR / N; r = np.random.default_rng(abs(hash(n)) % 1000 + k) if False else np.random.default_rng(sum(map(ord, n)) + k); t = np.arange(N) / N
    # combustion pulses: every cycle a little different, so that it breathes instead of buzzing
    x = np.zeros(N); cyc = turns // 2; c = q['cyl']; w = SR * 60 / rpm * 2 / c * (.16 if q['knock'] == 0 else .10)
    for i in range(cyc * c):
        at = (i + r.normal(0, .012)) / (cyc * c) * N; a = q['bank'][i % c] * (1 + r.normal(0, .055)); j = np.arange(int(w * 7)); p = np.exp(-j / w) * np.sin(np.pi * np.minimum(j / w, 6) * .5) ; np.add.at(x, (int(at) + j) % N, a * p)
    X = np.fft.rfft(x - x.mean()); f = np.fft.rfftfreq(N, 1 / SR); g = np.zeros_like(f)
    for i, (p, b) in enumerate(q['pipe']): g += [1.0, .75, .42 + .16 * k][i] / (1 + ((f - p * (1 + .10 * k)) / (b * 1.6)) ** 2)
    g += .16; g *= 1 / (1 + (f / ((2600 + 2300 * k) * q.get('cut', 1))) ** 2) ** (q['dark'] * .9) * (f / (f + 28)); y = np.fft.irfft(X * g, N); y /= np.abs(y).max()
    y = np.tanh(y * (1.5 + .8 * k)) # the exhaust distorts under load
    if q.get('boom'):
        low = np.fft.irfft(X * f ** 1.5 / (f ** 1.5 + 30) / (1 + ((f - 74) / 42) ** 4), N); low = np.tanh(low / np.abs(low).max() * 2.2); y += low * q['boom'] * [.22, .55, .65][k]
    noise = np.fft.rfft(r.normal(0, 1, N)); air = np.fft.irfft(noise * np.exp(-((np.log(f + 1) - np.log(1500 + 900 * k)) / .7) ** 2), N); air /= np.abs(air).max(); y += air * q['hiss'] * (.5 + .4 * k) * (.7 + .3 * np.abs(y))
    if q['knock']:
        z = np.zeros(N); cl = np.fft.irfft(noise * np.exp(-((f - 1900) / 1100) ** 2), N); cl /= np.abs(cl).max()
        for i in range(cyc * c): j = np.arange(int(SR * .010)); at = int(i / (cyc * c) * N); z[(at + j) % N] += cl[(at * 3 + j) % N] * np.exp(-j / (SR * .0022)) * (1 + r.normal(0, .25))
        y += z * q['knock'] * [1.5, 1.1, .7][k]
    o, l = q['whine']
    if l: h = round(o * turns); y += l * (.5 + .5 * k) * (np.sin(2 * np.pi * h * t + .6 * np.sin(2 * np.pi * turns * t)) + .35 * np.sin(4 * np.pi * h * t))
    y = save(n, k, y)
    Y = np.abs(np.fft.rfft(y)) ** 2; return round(N / SR, 2), int((Y * f).sum() / Y.sum()), round(float(np.abs(y[0] - y[-1])), 3)
for n, q in V.items():
    if len(sys.argv) < 3 or n in sys.argv[2:]: print('KM', n, [voice(n, q, rpm, k) for k, rpm in enumerate(q['revs'])])
print('REVS = {' + ', '.join('"%s": %s' % (n, [float(x) for x in q['revs']]) for n, q in V.items()) + '}')
