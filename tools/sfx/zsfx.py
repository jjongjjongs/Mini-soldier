#!/usr/bin/env python3
"""Zombie / boss voice + action sounds, synthesized offline (numpy + scipy).

    python3 tools/sfx/zsfx.py [outdir]      (default game/assets/sfx/z)

Every sound is built from scratch here (glottal pulse -> formant filters -> grit), no samples.
Each boss has its own sound "signature" so they are told apart by ear:
  zombie   rasping mid groans, wet gurgle, shuffling feet
  brute    huge sub-bass bellow, concrete + rebar (metal clank / rattle)
  fire     voice inside a gas mask (boxy, muffled) + regulator breathing, gas valves, flame jet, PASS alarm
  armor    voice through a broken radio (squelch, static, band-limited), shield clangs, ricochets, grenade pin
  scream   thin high shriek, insect chitter, rattling inhale
"""
import sys, os, wave
import numpy as np
from scipy import signal

SR = 32000
RNG = np.random.default_rng(7)
OUT = {}


# ---------------------------------------------------------------- basics
def N(d): return int(d * SR)
def tt(d): return np.arange(N(d)) / SR


def curve(pts, d):
    """piecewise-linear curve over d seconds; pts = [(t_sec, value), ...]"""
    t = tt(d)
    xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
    return np.interp(t, xs, ys)


def env(d, a, r, hold=None, shape=1.0):
    """attack a, release r (seconds); sustain in between"""
    n = N(d); e = np.ones(n)
    na = max(1, N(a)); nr = max(1, N(r))
    e[:na] = np.linspace(0, 1, na) ** shape
    e[n - nr:] *= np.linspace(1, 0, nr) ** shape
    return e


def noise(d): return RNG.uniform(-1, 1, N(d))


def smooth_noise(d, rate, depth=1.0):
    """slow random wobble (rate Hz)"""
    k = max(2, int(d * rate) + 2)
    pts = RNG.uniform(-1, 1, k)
    return np.interp(np.linspace(0, k - 1, N(d)), np.arange(k), pts) * depth


def bp(x, lo, hi, order=2):
    sos = signal.butter(order, [lo / (SR / 2), min(hi, SR / 2 - 100) / (SR / 2)], btype="band", output="sos")
    return signal.sosfilt(sos, x)


def lp(x, f, order=2):
    sos = signal.butter(order, min(f, SR / 2 - 100) / (SR / 2), output="sos")
    return signal.sosfilt(sos, x)


def hp(x, f, order=2):
    sos = signal.butter(order, f / (SR / 2), btype="high", output="sos")
    return signal.sosfilt(sos, x)


def norm(x, peak=0.9):
    m = np.max(np.abs(x)) + 1e-9
    return x / m * peak


def mix(*parts, d=None):
    """parts = (start_sec, array[, gain])"""
    end = max(p[0] + len(p[1]) / SR for p in parts)
    if d: end = max(end, d)
    o = np.zeros(N(end) + 2)
    for p in parts:
        s = N(p[0]); g = p[2] if len(p) > 2 else 1.0
        o[s:s + len(p[1])] += p[1] * g
    return o


def drive(x, k):
    return np.tanh(x * k) / np.tanh(k)


def reso(x, f, q):
    """single resonant peak (2-pole)"""
    b, a = signal.iirpeak(f / (SR / 2), q)
    return signal.lfilter(b, a, x)


def verb(x, mix_=0.25, size=1.0, damp=3500):
    """small Schroeder room so big voices have weight (kept short: the game is 3D, the world adds space)"""
    out = np.zeros(len(x) + N(0.6 * size))
    xin = np.concatenate([x, np.zeros(len(out) - len(x))])
    acc = np.zeros_like(out)
    for dl, g in [(0.0297, 0.77), (0.0371, 0.75), (0.0411, 0.73), (0.0437, 0.71)]:
        D = int(dl * size * SR)
        b = np.zeros(D + 1); b[0] = 1
        a = np.zeros(D + 1); a[0] = 1; a[D] = -g
        acc += signal.lfilter(b, a, xin)
    acc = lp(acc, damp)
    for dl, g in [(0.005, 0.7), (0.0017, 0.7)]:
        D = int(dl * SR)
        b = np.zeros(D + 1); b[0] = -g; b[D] = 1
        a = np.zeros(D + 1); a[0] = 1; a[D] = -g
        acc = signal.lfilter(b, a, acc)
    return xin * (1 - mix_) + acc * mix_ * 0.25


# ---------------------------------------------------------------- voice
VOW = {  # F1 F2 F3 (adult male), bandwidths widened later for rough voices
    "a": (730, 1090, 2440), "o": (570, 840, 2410), "u": (300, 870, 2240), "uh": (640, 1190, 2390),
    "er": (490, 1350, 1690), "ae": (660, 1720, 2410), "i": (270, 2290, 3010), "e": (530, 1840, 2480),
    "aw": (680, 1000, 2500), "ng": (300, 1500, 2600)}


def glottal(f0, jitter=0.02, shimmer=0.15, fry=0.0, oq=0.55):
    """Rosenberg pulse train following f0 (array, Hz); fry = alternate-pulse dropout (creaky / vocal fry)"""
    n = len(f0)
    f = f0 * (1 + smooth_noise(n / SR, 30, jitter))
    ph = np.cumsum(f / SR)
    k = np.floor(ph).astype(int); p = ph - k
    tp = oq * 0.68; tn = oq * 0.32
    g = np.where(p < tp, 0.5 * (1 - np.cos(np.pi * p / tp)),
                 np.where(p < tp + tn, np.cos(np.pi * (p - tp) / (2 * tn)), 0.0))
    nk = k.max() + 2
    amp = 1 + RNG.uniform(-shimmer, shimmer, nk)
    if fry > 0:
        amp[1::2] *= (1 - fry)
        amp *= 1 + RNG.uniform(-fry, fry, nk) * 0.6
    g = g * amp[k]
    dg = np.diff(g, prepend=0)                      # lip radiation
    return dg / (np.max(np.abs(dg)) + 1e-9), g


def formants(src, vowels, d, scale=1.0, bw=1.0, block=128, extra=None):
    """time-varying 3-formant filter; vowels = [(t, 'a'), ...] crossfaded; scale <1 = bigger throat"""
    n = len(src)
    ts = [v[0] for v in vowels]
    F = np.array([[VOW[v[1]][i] for v in vowels] for i in range(3)])
    tgrid = np.arange(n) / SR
    out = np.zeros(n)
    bws = [90 * bw, 110 * bw, 160 * bw]
    gains = [1.0, 0.6, 0.35]
    for i in range(3):
        fi = np.interp(tgrid, ts, F[i]) * scale
        zi = np.zeros(2); y = np.zeros(n)
        for s in range(0, n, block):
            fc = fi[min(n - 1, s + block // 2)]
            r = np.exp(-np.pi * bws[i] / SR)
            th = 2 * np.pi * fc / SR
            a = [1, -2 * r * np.cos(th), r * r]
            b = [1 - r]
            y[s:s + block], zi = signal.lfilter(b, a, src[s:s + block], zi=zi)
        out += y / (np.max(np.abs(y)) + 1e-9) * gains[i]
    if extra:                                         # fixed extra resonances (chest, mask box...)
        for f, q, g in extra: out += norm(reso(src, f, q)) * g
    return out


def voice(d, f0pts, vowels, scale=1.0, rasp=0.5, fry=0.2, breath=0.15, grit=2.0, bw=1.6,
          jitter=0.03, shimmer=0.2, oq=0.55, a=0.08, r=0.25, extra=None, sub=0.0, trem=None):
    """a monster vocalisation: pulse + pulsed rasp noise through moving formants, then driven"""
    f0 = curve(f0pts, d)
    dg, g = glottal(f0, jitter, shimmer, fry, oq)
    nz = noise(d)
    src = dg + rasp * nz * (0.08 + g) * 1.1 + breath * 0.45 * nz   # rasp rides on each pulse = growl
    if sub > 0:                                                 # subharmonic (period doubling): huge chests
        dg2, _ = glottal(f0 * 0.5, jitter, shimmer, 0.0, oq)
        src = src + dg2 * sub
    v = formants(src, vowels, d, scale, bw, extra=extra)
    v = lp(drive(norm(v), grit), min(SR / 2 - 200, 3800 * scale ** 1.5), order=2)   # throat: dark, no fizz on top
    e = env(d, a, r)
    if trem: e = e * (1 - trem[1] + trem[1] * (0.5 + 0.5 * np.sin(2 * np.pi * trem[0] * tt(d))))
    return norm(v * e * (0.75 + 0.25 * (1 + smooth_noise(d, 6)) / 2))


def gurgle(d, rate=14, f=(180, 520), level=1.0):
    """wet bubbling: random short resonant blips"""
    o = np.zeros(N(d))
    tcur = 0.0
    while tcur < d - 0.05:
        fr = RNG.uniform(*f); ln = RNG.uniform(0.015, 0.05)
        t = tt(ln)
        blip = np.sin(2 * np.pi * (fr * t + fr * 0.8 * t * t / ln)) * np.exp(-t / (ln * 0.35))
        s = N(tcur); o[s:s + len(blip)] += blip[:len(o) - s] * RNG.uniform(0.4, 1.0)
        tcur += RNG.exponential(1 / rate)
    return o * level


# ---------------------------------------------------------------- things
def thud(d=0.35, f0=90, f1=38, noise_lp=500, nz=0.5):
    t = tt(d)
    ph = 2 * np.pi * np.cumsum(np.interp(t, [0, d], [f0, f1])) / SR
    s = np.sin(ph) * np.exp(-t / (d * 0.3))
    n = lp(noise(d), noise_lp) * np.exp(-t / (d * 0.12)) * nz * 3
    return norm(s + n)


def scrape(d=0.3, lo=700, hi=3500, grain=40):
    """foot drag / shoe scuff: grainy band noise"""
    x = bp(noise(d), lo, hi)
    g = (smooth_noise(d, grain) * 0.5 + 0.5) ** 2
    return norm(x * g * env(d, 0.04, d * 0.6))


def clang(f=420, d=1.2, partials=(1, 2.76, 5.40, 8.93, 13.3), decay=0.35, hit=0.6):
    """struck metal: inharmonic partials"""
    t = tt(d); o = np.zeros(len(t))
    for i, p in enumerate(partials):
        fr = f * p * RNG.uniform(0.99, 1.01)
        if fr > SR / 2 - 200: continue
        o += np.sin(2 * np.pi * fr * t + RNG.uniform(0, 6)) * np.exp(-t / (decay / (1 + i * 0.6))) / (1 + i * 0.5)
    o += hp(noise(d), 1500) * np.exp(-t / 0.012) * hit * 3
    return norm(o)


def crumble(d=1.0, density=60, lo=300, hi=4000, fall=2.5):
    """concrete / rubble: lots of small grains thinning out"""
    o = np.zeros(N(d)); tcur = 0.0
    while tcur < d - 0.03:
        ln = RNG.uniform(0.006, 0.03); t = tt(ln)
        g = bp(noise(ln), RNG.uniform(lo, hi * 0.5), hi) * np.exp(-t / (ln * 0.3))
        s = N(tcur); o[s:s + len(g)] += g[:len(o) - s] * RNG.uniform(0.2, 1.0) * np.exp(-tcur * fall / d)
        tcur += RNG.exponential(1 / (density * np.exp(-tcur * 1.2 / d) + 1))
    return norm(o)


def boom(d=1.8, f0=70, f1=28, crack=1.0, tail=1.0):
    t = tt(d)
    body = np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, 0.3, d], [f0, f1 * 1.4, f1])) / SR) * np.exp(-t / 0.35)
    rumble = lp(noise(d), 260) * np.exp(-t / (0.6 * tail)) * 4
    snap = hp(noise(d), 900) * np.exp(-t / 0.05) * crack * 1.5
    return norm(drive(norm(body * 1.2 + rumble + snap), 2.2))


def whoosh(d=0.35, f0=500, f1=2200, peak=0.5, q=3.0):
    """swing through the air: resonant band sweeping"""
    x = noise(d); o = np.zeros(len(x)); blk = 64
    fc = curve([(0, f0), (d * peak, f1), (d, f0 * 0.8)], d); zi = np.zeros(4)
    for s in range(0, len(x), blk):
        f = fc[min(len(x) - 1, s)]
        sos = signal.butter(2, [max(60, f / (1 + 1 / q)) / (SR / 2), min(SR / 2 - 200, f * (1 + 1 / q)) / (SR / 2)], btype="band", output="sos")
        z = zi.reshape(2, 2)
        o[s:s + blk], z = signal.sosfilt(sos, x[s:s + blk], zi=z); zi = z.reshape(-1)
    e = np.sin(np.pi * np.clip(np.where(tt(d) < d * peak, tt(d) / (d * peak) * 0.5, 0.5 + (tt(d) - d * peak) / (d * (1 - peak)) * 0.5), 0, 1)) ** 2
    return norm(o * e)


def tone(f, d, decay=None, glide=0.0):
    t = tt(d)
    fr = f * 2 ** (glide * t / d)
    s = np.sign(np.sin(2 * np.pi * np.cumsum(fr) / SR)) * 0.5 + np.sin(2 * np.pi * np.cumsum(fr) / SR) * 0.5
    e = np.exp(-t / decay) if decay else env(d, 0.005, 0.02)
    return lp(s, 6000) * e


def fire_noise(d, rumble=1.0, roar=1.0, crackle=1.0):
    """burning gas: brown rumble + band roar + crackles"""
    b = np.cumsum(noise(d)); b = hp(b - np.mean(b), 25); b = lp(b, 180)
    r = bp(noise(d), 300, 2400) * (0.7 + 0.3 * smooth_noise(d, 9))
    c = np.zeros(N(d)); k = int(d * 45)
    for _ in range(k):
        s = RNG.integers(0, max(1, N(d) - 300)); ln = RNG.integers(20, 160)
        c[s:s + ln] += hp(noise(ln / SR), 2500) * np.exp(-np.arange(ln) / (ln * 0.2)) * RNG.uniform(0.3, 1)
    return norm(norm(b) * rumble + norm(r) * roar * 0.8 + norm(c) * crackle * 0.5)


def loopify(x, xf=0.25):
    """make a seamless loop: crossfade the tail into the head"""
    n = N(xf); head = x[:n].copy(); tail = x[-n:].copy()
    w = np.linspace(0, 1, n)
    y = x[n:].copy()
    y[-n:] = tail * (1 - w) + head * w
    return y


def radio(x, crush=10, rate=7000, clip=3.0):
    """broken handheld radio: band-limited, clipped, decimated + crushed"""
    y = bp(x, 380, 2900, order=3)
    y = drive(norm(y), clip)
    step = max(1, int(SR / rate)); y = np.repeat(y[::step], step)[:len(x)]
    q = 2 ** crush; y = np.round(y * q) / q
    return norm(y + bp(noise(len(y) / SR), 800, 5000) * 0.06)


def squelch(d=0.18):
    n = bp(noise(d), 600, 6000)
    e = env(d, 0.002, 0.06)
    click = np.zeros(N(d)); click[:40] = np.linspace(1, 0, 40)
    return norm(n * e + click * 2)


def mask(x):
    """voice heard through a gas mask: boxy resonances, no air above ~2.6 kHz, a little plastic ring"""
    y = lp(x, 2600, order=3)
    y = norm(y) + norm(reso(x, 820, 4)) * 0.8 + norm(reso(x, 1500, 6)) * 0.5
    D = int(0.0019 * SR)                             # tiny comb = the plastic box
    b = np.zeros(D + 1); b[0] = 1
    a = np.zeros(D + 1); a[0] = 1; a[D] = -0.45
    return norm(signal.lfilter(b, a, y))


def regulator(d, inhale=True):
    """SCBA regulator breath: valve click then hiss (inhale = higher, fluttering)"""
    t = tt(d)
    if inhale:
        x = bp(noise(d), 1800, 7000) * (0.75 + 0.25 * np.sin(2 * np.pi * 31 * t))
        e = env(d, d * 0.35, d * 0.3, shape=1.5)
    else:
        x = bp(noise(d), 500, 3500) * (0.7 + 0.3 * np.sin(2 * np.pi * 22 * t))
        e = env(d, 0.03, d * 0.7)
    click = np.zeros(N(d)); m = 60; click[:m] = np.sin(np.linspace(0, 30, m)) * np.linspace(1, 0, m)
    return norm(x * e + click * 0.7)


def ricochet(f0=None, d=0.6):
    f0 = f0 or RNG.uniform(2600, 4200)
    t = tt(d)
    fr = f0 * (1 - 0.45 * t / d) * (1 + 0.02 * np.sin(2 * np.pi * 37 * t))
    s = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t / (d * 0.35))
    hit = clang(RNG.uniform(900, 1400), 0.25, decay=0.08) * 0.6
    return norm(mix((0, hit), (0.01, s * 0.8)))


def pass_alarm(d=2.4):
    """firefighter PASS device going off: shrill rising triple chirps"""
    o = np.zeros(N(d)); tcur = 0.0
    while tcur < d - 0.4:
        for k, f in enumerate([2900, 3300, 3800]):
            c = tone(f, 0.09, glide=0.15) * 0.8
            s = N(tcur + k * 0.11); o[s:s + len(c)] += c[:len(o) - s]
        tcur += 0.55
    return norm(o)


def chitter(d=1.0, rate=38, lo=2200, hi=5200):
    """screamer: wet insect clicking in bursts"""
    o = np.zeros(N(d)); tcur = 0.0
    burst = 0
    while tcur < d - 0.02:
        ln = 0.006; t = tt(ln)
        f = RNG.uniform(lo, hi)
        c = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.0015)
        s = N(tcur); o[s:s + len(c)] += c[:len(o) - s] * RNG.uniform(0.5, 1)
        burst += 1
        tcur += 1 / rate * RNG.uniform(0.6, 1.4)
        if burst > RNG.integers(4, 9): burst = 0; tcur += RNG.uniform(0.06, 0.18)
    return norm(o)


# ================================================================ the sound list
def put(name, x, peak=0.9):
    OUT[name] = norm(x, peak)


def zombies():
    # approach groans: four takes, different pitch / vowel / texture (the game also pitches each zombie)
    put("z_groan1", voice(1.6, [(0, 95), (0.5, 112), (1.6, 82)], [(0, "uh"), (0.7, "aw"), (1.6, "o")], 0.92, 0.6, 0.35, a=0.18, r=0.5)
        + gurgle(1.6, 8, level=0.15))
    put("z_groan2", voice(1.9, [(0, 120), (0.3, 132), (1.0, 104), (1.9, 88)], [(0, "a"), (0.6, "uh"), (1.9, "u")], 0.95, 0.7, 0.45, a=0.1, r=0.7, jitter=0.06))
    put("z_groan3", voice(1.3, [(0, 78), (0.6, 92), (1.3, 70)], [(0, "er"), (0.6, "uh"), (1.3, "o")], 0.88, 0.55, 0.6, grit=3.0, a=0.15, r=0.4)
        + gurgle(1.3, 16, level=0.25))
    put("z_groan4", voice(2.1, [(0, 105), (0.4, 150), (0.8, 118), (2.1, 90)], [(0, "ng"), (0.3, "a"), (1.2, "aw"), (2.1, "uh")], 0.93, 0.65, 0.3, a=0.25, r=0.8, trem=(5.5, 0.35)))
    # close-range snarls (within a few metres): shorter, rougher, breathier
    put("z_snarl1", voice(0.75, [(0, 140), (0.15, 175), (0.75, 120)], [(0, "a"), (0.4, "ae"), (0.75, "uh")], 0.95, 1.0, 0.3, breath=0.4, grit=4.0, a=0.03, r=0.3))
    put("z_snarl2", voice(0.9, [(0, 115), (0.2, 160), (0.9, 100)], [(0, "uh"), (0.3, "a"), (0.9, "er")], 0.9, 1.1, 0.5, breath=0.5, grit=4.5, a=0.04, r=0.35))
    # attack: lunging bark + the swipe
    for i, (f, v) in enumerate([(190, "a"), (165, "ae")], 1):
        bark = voice(0.45, [(0, f), (0.08, f * 1.15), (0.45, f * 0.7)], [(0, v), (0.45, "uh")], 0.97, 1.0, 0.2, breath=0.6, grit=5.0, a=0.01, r=0.2)
        put(f"z_attack{i}", mix((0, bark), (0.12, whoosh(0.26, 600, 2600, 0.45), 0.55)))
    # hit by bullets: short pain grunt
    put("z_hurt1", voice(0.32, [(0, 150), (0.32, 95)], [(0, "uh"), (0.32, "o")], 0.95, 0.8, 0.3, grit=3.5, a=0.01, r=0.15))
    put("z_hurt2", voice(0.28, [(0, 175), (0.28, 120)], [(0, "a"), (0.28, "uh")], 0.95, 0.9, 0.2, grit=4.0, a=0.01, r=0.12))
    # death: choking gurgle sliding down + body hits the ground
    for i, (f, dd) in enumerate([(130, 1.1), (110, 1.3)], 1):
        v = voice(dd, [(0, f), (0.2, f * 1.2), (dd, f * 0.45)], [(0, "a"), (0.4, "uh"), (dd, "u")], 0.9, 0.7, 0.7, grit=3.0, a=0.02, r=0.5)
        put(f"z_die{i}", mix((0, v), (0.1, gurgle(dd * 0.8, 22, level=0.6)), (dd * 0.75, thud(0.4, 110, 45), 0.8)))
    # shuffling feet (only heard near)
    put("z_step1", mix((0, scrape(0.32, 500, 2600)), (0.02, thud(0.15, 120, 60, 900), 0.5)), 0.7)
    put("z_step2", mix((0, scrape(0.4, 400, 2200, 30)), (0.0, thud(0.15, 105, 55, 800), 0.45)), 0.7)


def brute():
    chest = [(110, 3, 0.7), (230, 4, 0.4)]
    roar = voice(2.6, [(0, 52), (0.3, 66), (1.2, 60), (2.6, 38)], [(0, "uh"), (0.5, "a"), (1.6, "aw"), (2.6, "o")], 0.62, 0.8, 0.4,
                 breath=0.2, grit=3.0, a=0.12, r=0.9, extra=chest, sub=0.9, bw=2.0)
    rattle = mix(*[(RNG.uniform(0.2, 2.2), clang(RNG.uniform(380, 900), 0.4, decay=0.06), 0.25) for _ in range(9)])
    put("br_roar", verb(mix((0, roar), (0, rattle, 0.6)), 0.35, 1.4))
    put("br_step", mix((0, thud(0.5, 70, 30, 400, 0.8)), (0.01, crumble(0.35, 60, 300, 2500, 4), 0.25), (0.02, clang(520, 0.3, decay=0.05), 0.12)))
    put("br_swing", mix((0, voice(0.6, [(0, 70), (0.2, 85), (0.6, 60)], [(0, "uh"), (0.6, "u")], 0.62, 1.0, 0.3, grit=3.5, sub=0.6, a=0.02, r=0.2), 0.7),
                         (0.08, whoosh(0.55, 180, 900, 0.5, 2.0)), (0.1, clang(160, 0.6, decay=0.25, hit=0.0), 0.25)))
    put("br_hit", mix((0, thud(0.4, 120, 50, 800)), (0, clang(300, 0.7, decay=0.15), 0.45)))
    put("br_slam_wind", voice(0.9, [(0, 48), (0.9, 72)], [(0, "ng"), (0.6, "uh"), (0.9, "a")], 0.62, 0.9, 0.6, breath=0.3, grit=3.0, sub=0.8, a=0.3, r=0.1, extra=chest))
    put("br_slam", verb(mix((0, boom(2.0, 55, 25, 0.8)), (0.02, crumble(1.8, 90, 250, 4500, 2.0), 0.6),
                            (0.0, clang(240, 1.5, decay=0.4), 0.35), (0.05, voice(0.5, [(0, 80), (0.5, 55)], [(0, "a"), (0.5, "uh")], 0.62, 1.0, 0.3, grit=4, sub=0.8, a=0.01, r=0.2), 0.5)), 0.3, 1.3))
    snort = mix((0, norm(bp(noise(0.35), 150, 1500)) * env(0.35, 0.02, 0.25)), (0.45, norm(bp(noise(0.3), 150, 1500)) * env(0.3, 0.02, 0.2)))
    put("br_charge_wind", mix((0, snort, 0.8), (0.75, voice(0.9, [(0, 55), (0.3, 75), (0.9, 70)], [(0, "uh"), (0.3, "a"), (0.9, "a")], 0.62, 1.0, 0.3, grit=3.5, sub=0.8, a=0.05, r=0.2, extra=chest)),
                              (0.1, scrape(0.6, 200, 1500, 20), 0.5)))
    put("br_crash", verb(mix((0, thud(0.6, 85, 30, 700, 1.0)), (0, crumble(1.5, 110, 300, 5000, 2.0), 0.8),
                             (0.02, clang(180, 1.2, decay=0.3), 0.3), (0.3, voice(0.8, [(0, 60), (0.8, 40)], [(0, "aw"), (0.8, "u")], 0.62, 0.8, 0.7, grit=3, sub=0.7, a=0.05, r=0.4), 0.5)), 0.3, 1.2))
    put("br_throw", mix((0, scrape(0.5, 200, 2000, 25), 0.5), (0.05, crumble(0.5, 40, 300, 3000, 3), 0.4),
                        (0.35, voice(0.55, [(0, 60), (0.12, 90), (0.55, 55)], [(0, "uh"), (0.15, "a"), (0.55, "uh")], 0.62, 1.0, 0.3, grit=4, sub=0.8, a=0.01, r=0.2, extra=chest)),
                        (0.45, whoosh(0.45, 150, 700, 0.4, 2), 0.6)))
    put("br_debris", mix((0, thud(0.45, 95, 40, 900)), (0, crumble(1.2, 100, 300, 5000, 2.5), 0.9)))
    dv = voice(3.0, [(0, 60), (0.4, 70), (3.0, 28)], [(0, "a"), (1.0, "aw"), (3.0, "u")], 0.62, 0.8, 0.8, breath=0.3, grit=3, sub=1.0, a=0.05, r=1.4, extra=chest)
    put("br_die", verb(mix((0, dv), (2.2, thud(1.0, 60, 22, 400, 1.0), 1.2), (2.25, crumble(1.4, 80, 300, 4500, 2), 0.6),
                           *[(2.3 + RNG.uniform(0, 0.8), clang(RNG.uniform(300, 800), 0.6, decay=0.12), 0.25) for _ in range(6)]), 0.35, 1.5))


def fire():
    def mvoice(*a, **k): return mask(voice(*a, **k))
    roar = mvoice(2.2, [(0, 85), (0.3, 102), (1.3, 92), (2.2, 70)], [(0, "uh"), (0.5, "a"), (1.4, "aw"), (2.2, "o")], 0.85, 0.7, 0.3, grit=3.0, a=0.1, r=0.7)
    put("fi_roar", mix((0, regulator(0.7, True), 0.7), (0.65, roar), (2.7, regulator(0.9, False), 0.8)))
    # idle: the regulator breathing (heard within ~15 m), one in + out cycle
    put("fi_breath", mix((0, regulator(0.85, True)), (1.05, regulator(1.1, False), 0.85)), 0.7)
    # flame windup: valve crack open + igniter ticks
    ticks = mix(*[(0.25 + i * 0.12, hp(noise(0.012), 3000) * np.exp(-tt(0.012) / 0.003), 1.0) for i in range(3)])
    put("fi_wind", mix((0, norm(bp(noise(0.7), 1200, 6000)) * env(0.7, 0.05, 0.2), 0.6), (0, ticks, 0.9),
                       (0.05, mvoice(0.5, [(0, 90), (0.5, 120)], [(0, "uh"), (0.5, "a")], 0.85, 0.9, 0.3, grit=4, a=0.1, r=0.1), 0.5)))
    # flame jet: loop while spraying
    jet = fire_noise(2.6, 1.0, 1.2, 0.8)
    put("fi_flame", loopify(drive(jet, 1.5), 0.3), 0.8)
    put("fi_ignite", mix((0, norm(lp(noise(0.6), 900)) * np.exp(-tt(0.6) / 0.15) * 1.0), (0.05, fire_noise(0.8, 0.6, 0.8, 1.2) * env(0.8, 0.05, 0.5), 0.5)))
    put("fi_swat", mix((0, mvoice(0.45, [(0, 110), (0.1, 140), (0.45, 90)], [(0, "a"), (0.45, "uh")], 0.85, 1.0, 0.2, grit=4.5, a=0.01, r=0.15), 0.7),
                       (0.05, whoosh(0.4, 300, 1600, 0.5, 2.5)), (0.3, clang(700, 0.4, decay=0.06), 0.25)))
    put("fi_hit", mix((0, thud(0.3, 140, 60, 1000)), (0, clang(650, 0.4, decay=0.05), 0.4)))
    hiss = norm(bp(noise(0.9), 1500, 9000)) * env(0.9, 0.02, 0.2)
    put("fi_tank", verb(mix((0, hiss, 0.6), (0.0, clang(900, 0.3, decay=0.05), 0.4), (0.55, boom(2.2, 75, 26, 1.4)), (0.6, fire_noise(1.6, 0.5, 1, 1.5) * env(1.6, 0.05, 1.0), 0.5),
                            (0.58, clang(520, 1.4, decay=0.4), 0.3)), 0.3, 1.3))
    dv = mvoice(2.0, [(0, 100), (0.3, 115), (2.0, 45)], [(0, "a"), (0.8, "uh"), (2.0, "u")], 0.85, 0.8, 0.7, grit=3, a=0.03, r=0.9)
    put("fi_die", mix((0, dv), (0.6, norm(bp(noise(2.4), 2000, 9000)) * env(2.4, 0.05, 1.4), 0.35), (1.6, thud(0.6, 80, 35, 600), 0.9),
                      (1.65, clang(600, 0.7, decay=0.1), 0.3), (2.2, pass_alarm(3.0), 0.55)))


def armor():
    def rvoice(*a, **k): return radio(voice(*a, **k))
    v = rvoice(1.8, [(0, 100), (0.3, 125), (1.1, 110), (1.8, 80)], [(0, "uh"), (0.4, "a"), (1.2, "er"), (1.8, "uh")], 0.9, 0.7, 0.35, grit=3.5, a=0.05, r=0.4)
    put("ar_roar", mix((0, squelch(0.15), 0.8), (0.12, v), (1.95, squelch(0.25), 0.7),
                       *[(RNG.uniform(0.2, 1.8), clang(RNG.uniform(1200, 2500), 0.2, decay=0.03), 0.12) for _ in range(6)]))
    # idle radio chatter: garbled syllables between squelches (heard within ~20 m)
    for i in (1, 2):
        sy = []; tcur = 0.15
        for _ in range(RNG.integers(4, 7)):
            dd = RNG.uniform(0.12, 0.26); f = RNG.uniform(95, 140)
            vv = list(VOW.keys())
            sy.append((tcur, voice(dd, [(0, f), (dd, f * RNG.uniform(0.8, 1.15))], [(0, vv[RNG.integers(0, 8)]), (dd, vv[RNG.integers(0, 8)])], 1.0, 0.5, 0.2, grit=2.5, a=0.02, r=0.05, bw=1.2)))
            tcur += dd + RNG.uniform(0.02, 0.12)
        body = radio(mix(*sy, d=tcur + 0.1))
        put(f"ar_radio{i}", mix((0, squelch(0.12), 0.7), (0.1, body), (tcur + 0.15, squelch(0.3), 0.6)), 0.7)
    put("ar_step", mix((0, thud(0.25, 130, 60, 1200, 0.6)), (0.0, scrape(0.12, 1500, 5000), 0.3),
                       *[(RNG.uniform(0, 0.08), clang(RNG.uniform(1500, 2800), 0.15, decay=0.02), 0.15) for _ in range(3)]), 0.7)
    for i in (1, 2, 3): put(f"ar_block{i}", ricochet(), 0.8)
    put("ar_bash", mix((0, rvoice(0.4, [(0, 140), (0.4, 100)], [(0, "a"), (0.4, "uh")], 0.9, 1.0, 0.2, grit=4, a=0.01, r=0.1), 0.5),
                       (0.1, clang(210, 1.1, decay=0.3, hit=1.0)), (0.1, thud(0.35, 120, 50, 900), 0.8)))
    pin = mix((0, clang(2600, 0.08, decay=0.01), 0.6), (0.18, clang(1900, 0.5, (1, 2.1, 3.9), decay=0.12), 0.5))
    put("ar_pin", mix((0, pin), (0.45, rvoice(0.35, [(0, 120), (0.35, 150)], [(0, "uh"), (0.35, "a")], 0.9, 0.9, 0.2, grit=4, a=0.01, r=0.1), 0.6), (0.55, whoosh(0.3, 500, 2200, 0.4), 0.5)))
    put("ar_nade", mix((0, boom(1.6, 95, 35, 2.0, 0.8)), *[(RNG.uniform(0.02, 0.4), hp(noise(0.01), 3000) * np.exp(-tt(0.01) / 0.002), 0.4) for _ in range(14)]))
    dv = rvoice(1.4, [(0, 120), (1.4, 50)], [(0, "a"), (1.4, "u")], 0.9, 0.8, 0.7, grit=3, a=0.02, r=0.5)
    st = radio(noise(1.6) * 0.5) * env(1.6, 0.01, 0.8)
    put("ar_die", mix((0, dv), (1.2, st, 0.6), (1.2, thud(0.5, 100, 40, 700), 0.9), (1.35, clang(260, 1.4, decay=0.35, hit=0.8), 0.6),
                      *[(1.25 + RNG.uniform(0, 0.5), clang(RNG.uniform(1300, 2600), 0.2, decay=0.03), 0.2) for _ in range(6)]))


def shriek(d, f0, vow, layers=3, ring=220, a=0.04, r=0.4, trem=7.5):
    o = np.zeros(N(d))
    for k in range(layers):
        det = 1 + (k - layers // 2) * 0.035
        pts = [(t, f * det) for t, f in f0]
        v = voice(d, pts, vow, 1.35, 0.5, 0.0, breath=0.3, grit=3.5, bw=1.3, jitter=0.05, oq=0.45, a=a, r=r, trem=(trem * det, 0.45))
        o += v
    o = norm(o)
    o = o * (0.65 + 0.35 * np.sin(2 * np.pi * ring * tt(d)))       # ring-mod = the unnatural edge
    return norm(drive(o, 2.0))


def screamer():
    put("sc_roar", verb(shriek(1.4, [(0, 520), (0.2, 780), (1.4, 560)], [(0, "a"), (0.4, "ae"), (1.4, "e")]), 0.3, 1.0))
    put("sc_chitter1", mix((0, chitter(1.0)), (0, norm(bp(noise(1.0), 2500, 8000)) * env(1.0, 0.1, 0.4), 0.15)), 0.6)
    put("sc_chitter2", mix((0, chitter(1.3, 46, 1800, 4500)), (0.2, gurgle(0.9, 25, (300, 900), 0.4))), 0.6)
    # windup: rattling inhale, getting tighter
    t = tt(1.1)
    inh = bp(noise(1.1), 1500, 6000) * env(1.1, 0.9, 0.08, shape=2.0)
    rat = (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, 1.1], [18, 45])) / SR)))
    put("sc_wind", mix((0, norm(inh * (0.5 + 0.5 * rat))), (0.1, chitter(0.9, 60), 0.3)))
    put("sc_scream", verb(shriek(2.4, [(0, 700), (0.25, 1150), (1.0, 980), (1.7, 1250), (2.4, 800)], [(0, "a"), (0.5, "ae"), (1.2, "i"), (2.4, "e")], layers=4, ring=310, a=0.06, r=0.7, trem=9.0), 0.35, 1.2))
    put("sc_claw", mix((0, shriek(0.35, [(0, 900), (0.35, 700)], [(0, "ae"), (0.35, "e")], 2, a=0.01, r=0.15), 0.5),
                       (0.05, whoosh(0.2, 1200, 4500, 0.4, 4)), (0.2, whoosh(0.2, 1300, 5000, 0.4, 4), 0.8)))
    dv = shriek(1.8, [(0, 900), (0.3, 1100), (1.0, 500), (1.8, 200)], [(0, "i"), (0.8, "a"), (1.8, "u")], 3, a=0.02, r=0.6)
    put("sc_die", mix((0, dv), (0.9, gurgle(1.0, 30, (250, 800), 0.7)), (1.5, thud(0.4, 110, 50), 0.6)))


def hits():
    """what the shooter hears when a round lands (replaces the old electronic beep): impacts, not UI"""
    def thup(f=130, dec=0.035, d=0.2):
        t = tt(d); return np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, d], [f, f * 0.55])) / SR) * np.exp(-t / dec)
    def smack(lo=900, hi=3200, dec=0.008, d=0.08):
        return bp(noise(d), lo, hi) * np.exp(-tt(d) / dec)
    def wet(d=0.18, lo=350, hi=1400, rate=60):
        g = gurgle(d, rate, (lo, hi), 1.0) * np.exp(-tt(d) / (d * 0.35))
        return g + bp(noise(d), lo, hi * 1.5) * np.exp(-tt(d) / (d * 0.25)) * 0.6
    for i in range(1, 5):
        f = RNG.uniform(105, 160)
        put(f"hit_flesh{i}", mix((0, thup(f), 1.0), (0, smack(RNG.uniform(700, 1100), RNG.uniform(2600, 3600)), 0.9), (0.006, wet(RNG.uniform(0.12, 0.2)), 0.22)))
    for i in range(1, 4):
        crack = hp(noise(0.02), 2500) * np.exp(-tt(0.02) / 0.0015)
        imp = np.r_[1.0, np.zeros(N(0.12) - 1)]
        knock = norm(reso(imp, RNG.uniform(650, 850), 12) + reso(imp, RNG.uniform(1250, 1500), 14) * 0.6) * np.exp(-tt(0.12) / 0.025)
        splat = bp(noise(0.25), 700, 4500) * (crumble(0.25, 160, 600, 4500, 3) * 0.7 + 0.3) * np.exp(-tt(0.25) / 0.07)
        put(f"hit_head{i}", mix((0, crack, 1.2), (0.001, knock, 0.9), (0.004, thup(170, 0.03), 0.7), (0.01, splat, 0.8), (0.03, wet(0.22, 400, 1600, 90), 0.2)))
    for i in range(1, 4):                              # rounds on a steel shield: hard tick + short ring
        put(f"hit_shield{i}", mix((0, hp(noise(0.01), 3000) * np.exp(-tt(0.01) / 0.0012), 1.4),
                                   (0, clang(RNG.uniform(1100, 1700), 0.35, decay=0.09, hit=0.4), 0.8),
                                   (0.0, thup(220, 0.015, 0.06), 0.4)))
    for i in range(1, 3):                              # a weak point: deeper crunch, cracks, more meat
        put(f"hit_weak{i}", mix((0, hp(noise(0.02), 2000) * np.exp(-tt(0.02) / 0.002), 1.1), (0, thup(90, 0.06, 0.3), 1.0),
                                 (0.005, crumble(0.2, 200, 500, 3000, 3), 0.7), (0.01, wet(0.3, 250, 1100, 70), 0.3)))
    hiss = bp(noise(0.5), 2500, 9000) * env(0.5, 0.005, 0.35)
    put("hit_tank", mix((0, clang(780, 0.4, decay=0.07, hit=0.7), 0.9), (0.005, hiss, 0.6), (0, thup(160, 0.02, 0.1), 0.5)))
    for i in range(1, 3):
        put(f"hit_ice{i}", mix((0, hp(noise(0.015), 3000) * np.exp(-tt(0.015) / 0.0015), 1.0), (0, crumble(0.3, 260, 1800, 7000, 4), 0.9),
                                (0, clang(RNG.uniform(2400, 3200), 0.25, (1, 2.3, 3.7), decay=0.05, hit=0.2), 0.35)))


def hurts():
    """bosses in pain (shot): short, each in its own voice - big chest / gas mask / radio / shriek"""
    chest = [(110, 3, 0.7), (230, 4, 0.4)]
    for i, (f, v) in enumerate([(68, "uh"), (78, "a")], 1):
        g = voice(0.55, [(0, f), (0.08, f * 1.35), (0.55, f * 0.8)], [(0, v), (0.15, "a"), (0.55, "uh")], 0.62, 0.9, 0.4,
                  breath=0.3, grit=3.5, sub=0.8, a=0.01, r=0.3, extra=chest)
        put(f"br_hurt{i}", mix((0, g), (0.02, clang(RNG.uniform(400, 700), 0.3, decay=0.06), 0.15)))
    for i, (f, v) in enumerate([(105, "a"), (120, "ae")], 1):
        g = mask(voice(0.45, [(0, f), (0.07, f * 1.4), (0.45, f * 0.8)], [(0, v), (0.45, "uh")], 0.85, 1.0, 0.3, grit=4, a=0.01, r=0.2))
        put(f"fi_hurt{i}", mix((0, g), (0.35, regulator(0.4, True), 0.35)))
    for i, (f, v) in enumerate([(125, "a"), (140, "uh")], 1):
        g = radio(voice(0.4, [(0, f), (0.06, f * 1.35), (0.4, f * 0.85)], [(0, v), (0.4, "er")], 0.9, 1.0, 0.3, grit=4, a=0.01, r=0.15))
        put(f"ar_hurt{i}", mix((0, squelch(0.06), 0.5), (0.03, g), (0.45, squelch(0.1), 0.4)))
    for i, (f, v) in enumerate([(950, "ae"), (1150, "i")], 1):
        put(f"sc_hurt{i}", shriek(0.38, [(0, f), (0.06, f * 1.3), (0.38, f * 0.7)], [(0, v), (0.38, "e")], 2, ring=280, a=0.01, r=0.2, trem=11))


def write(outdir):
    os.makedirs(outdir, exist_ok=True)
    for k, x in OUT.items():
        x = np.concatenate([x, np.zeros(N(0.02))])
        x = np.concatenate([np.linspace(0, 1, 32) * x[:32], x[32:]])
        pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
        with wave.open(os.path.join(outdir, k + ".wav"), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    print(len(OUT), "sounds ->", outdir)


if __name__ == "__main__":
    zombies(); brute(); fire(); armor(); screamer(); hits(); hurts()
    only = os.environ.get("ONLY")                     # e.g. ONLY=hit_  (prefixes, comma separated)
    if only: OUT = {k: v for k, v in OUT.items() if any(k.startswith(p) for p in only.split(","))}
    write(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "../../game/assets/sfx/z"))
