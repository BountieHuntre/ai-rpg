"""Makes the weather's sounds (rain, wind, thunder) from noise, so they're the
game's own: python tools/audio/make_weather_sounds.py, then re-import.
Rain and wind are loops whose end runs into their start."""
import math, os, random, struct, wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'audio', 'weather')


def low(samples, hertz):
    """A one-pole low pass; `hertz` is a number or a function of the sample."""
    out, y = [], 0.0
    moving = callable(hertz)
    k = 0.0 if moving else 1.0 - math.exp(-math.tau * hertz / RATE)
    for i, x in enumerate(samples):
        if moving and i % 64 == 0:
            k = 1.0 - math.exp(-math.tau * hertz(i / RATE) / RATE)
        y += k * (x - y)
        out.append(y)
    return out


def high(samples, hertz):
    return [a - b for a, b in zip(samples, low(samples, hertz))]


def noise(rng, seconds):
    return [rng.uniform(-1, 1) for _ in range(int(seconds * RATE))]


def looped(samples, overlap):
    """Fades the last `overlap` seconds into the first, keeping the loudness."""
    n = int(overlap * RATE)
    body = samples[:-n]
    for i in range(n):
        t = i / n
        body[i] = samples[i] * math.sqrt(t) + samples[len(samples) - n + i] * math.sqrt(1 - t)
    return body


def save(name, samples, peak):
    most = max(abs(s) for s in samples)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b''.join(struct.pack('<h', int(s / most * peak * 32767)) for s in samples))
    print(name, round(len(samples) / RATE, 1), 's')


def rain():
    rng = random.Random(1)
    seconds = 11.0
    hiss = high(low(noise(rng, seconds), 5200), 700)
    wash = low(noise(rng, seconds), 420)
    out = [h * 0.75 + w * 0.8 for h, w in zip(hiss, wash)]
    # Single drops over it: short dying rings at pitches of their own.
    for _ in range(int(seconds * 130)):
        at = rng.randrange(len(out) - 900)
        pitch, loud = rng.uniform(900, 4200), rng.uniform(0.03, 0.2) ** 1.3
        fade = rng.uniform(0.002, 0.007) * RATE
        for i in range(int(fade * 5)):
            out[at + i] += math.sin(math.tau * pitch * i / RATE) * loud * math.exp(-i / fade)
    save('rain', looped(out, 1.0), 0.6)


def wind():
    rng = random.Random(2)
    loop, overlap = 14.0, 2.0
    base = noise(rng, loop + overlap)

    def gust(t):  # 0 to 1, the same each time round
        u = t / loop * math.tau
        return 0.5 + 0.22 * math.sin(2 * u) + 0.17 * math.sin(3 * u + 1.7) + 0.11 * math.sin(7 * u + 0.6)

    body = low(low(base, lambda t: 260 + 420 * gust(t)), lambda t: 320 + 520 * gust(t))
    body = high(body, 90)
    # A thin whistle riding the gusts: a narrow band of the same noise.
    whistle, a, b = [], 0.0, 0.0
    for i, x in enumerate(base):
        f = 2 * math.sin(math.pi * (430 + 260 * gust(i / RATE)) / RATE)
        a += f * b
        b += f * (x * 0.12 - a - 0.05 * b)
        whistle.append(b)
    out = [(s * 1.6 + w * 0.22) * (0.35 + 0.8 * gust(i / RATE)) for i, (s, w) in enumerate(zip(body, whistle))]
    save('wind', looped(out, overlap), 0.7)


def thunder(number):
    rng = random.Random(10 + number)
    seconds = 6.5
    rolls = [(0.02, 1.0, 0.5)]
    t = 0.3
    while t < 3.6:
        rolls.append((t, rng.uniform(0.25, 0.85) * math.exp(-t * 0.35), rng.uniform(0.35, 1.1)))
        t += rng.uniform(0.2, 0.75)

    def loud(t):
        return sum(g * min((t - at) / 0.05, 1.0) * math.exp(-(t - at) / fade) for at, g, fade in rolls if t > at)

    deep = low(low(noise(rng, seconds), lambda t: 70 + 330 * math.exp(-t * 1.3)), 260)
    crack = high(low(noise(rng, seconds), 3000), 400)
    out = []
    for i, (d, c) in enumerate(zip(deep, crack)):
        t = i / RATE
        out.append((d * 3.2 * loud(t) + c * 0.22 * math.exp(-t * 9)) * min((seconds - t) / 1.5, 1.0))
    save('thunder_0%d' % number, out, 0.9)


os.makedirs(OUT, exist_ok=True)
rain()
wind()
for n in (1, 2, 3):
    thunder(n)
