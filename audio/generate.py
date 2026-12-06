import array
import math
import pathlib
import random
import wave

root = pathlib.Path(__file__).resolve().parent
rate = 22050
random.seed(1029)

def make(name, duration, signal, loop=False):
    pcm = array.array("h")
    for i in range(round(duration * rate)):
        t = i / rate
        edge = 1 if loop else min(t * 48, 1, (duration - t) * 23)
        sample = max(-0.96, min(0.96, signal(t, i) * edge))
        pcm.append(int(sample * 32767))
    with wave.open(str(root / f"{name}.wav"), "wb") as file:
        file.setparams((1, 2, rate, 0, "NONE", "not compressed"))
        file.writeframes(pcm.tobytes())

tau = math.tau
def tone(t, f):
    return math.sin(tau * f * t)

def noise(t, i):
    return random.uniform(-1, 1)

def pulse(t, f, length=0.25):
    age = t % length
    return tone(t, f * (1 + math.exp(-age * 35) * 0.44)) * math.exp(-age * 20)

make("party", 8, lambda t, i: pulse(t, 51, 0.5) * 0.42 + pulse(t + 0.25, 117, 0.5) * 0.13 + noise(t, i) * math.exp(-(t % 0.25) * 50) * 0.14 + sum(tone(t, f) for f in [116.5, 146.75, 174.5]) * (0.03 + tone(t, 0.5) * 0.017), True)
for name, base, mode in [("menu", 43, 0), ("road", 53, 1), ("night", 36, 2), ("chase", 54, 3), ("dawn", 56, 4), ("honesty", 62, 5), ("denial", 49, 6), ("ruthless", 41, 7)]:
    make(name, 12, lambda t, i, b=base, m=mode: (0.1 + tone(t, 0.25) * 0.066) * (tone(t,b) + 0.42 * tone(t, b * 1.5) + 0.28 * tone(t, b * (2 if m == 5 else 1.418))) + (pulse(t, 42, 0.36) * 0.33 if m == 3 else 0.029 * tone(tau * t, 8.44)), True)

make("rain", 8, lambda t,i: noise(t,i) * (0.15 + tone(t, 0.375) * 0.045) + tone(t, 71) * 0.025 * tone(t, 0.25), True)
make("motor", 4, lambda t,i: 0.2 * tone(t, 38) + 0.10 * tone(t, 76) + 0.05 * tone(t, 114) + 0.08 * noise(t,i), True)
make("step", 0.31, lambda t,i: (noise(t,i) * 0.45 + tone(t, 65) * 0.3) * math.exp(-t * 13))
make("gravel", 0.45, lambda t,i: (noise(t,i) * 0.48 + tone(t, 75) * 0.19) * (0.45 + 0.55 * math.sin(t * 24)**2) * math.exp(-t * 10))
make("radio", 0.91, lambda t,i: (noise(t,i) * 0.34 + tone(t, 1070) * 0.12) * (0.16 + math.sin(t * 33)**2) * math.exp(-t * 1.7))
make("alarm", 2.8, lambda t,i: (tone(t, 430) * 0.36 + tone(t, 860) * 0.12) * (0.02 if t % 0.49 > 0.27 else 0.79))
make("breath", 2.6, lambda t,i: (0.28 * noise(t,i) + 0.19 * tone(t, 47) + 0.13 * tone(t, 93)) * math.sin(math.pi * t / 2.6)**2)
make("roar", 2.0, lambda t,i: (0.33 * tone(t, 48 - t * 9) + 0.22 * tone(t, 106 - t * 13) + 0.17 * noise(t,i)) * (0.7 + 0.3 * tone(t,15)) * math.exp(-t * 0.4))
make("hit", 0.87, lambda t,i: (noise(t,i) * 0.49 + tone(t, 42) * 0.4) * math.exp(-t * 5.3))
make("switch", 0.35, lambda t,i: (tone(t, 450) * 0.19 + noise(t,i) * 0.23) * math.exp(-t * 12.0))
make("phone", 1.61, lambda t,i: (tone(t, 556) + tone(t, 685)) * 0.15 if t % 0.5 < 0.22 else 0.0)
