"""Render the original Panmunjom 1976 soundtrack. Requires NumPy and FFmpeg."""

import re
import subprocess
from pathlib import Path

import numpy as np


RATE = 32000
TAU = 2 * np.pi
OUT = Path(__file__).resolve().parents[1] / "assets" / "audio" / "score"
LICENSE = "CC0 1.0 Universal | https://creativecommons.org/publicdomain/zero/1.0/"


def clock(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def envelope(t, attack, release):
    return np.minimum(t / attack, 1) ** 1.5 * np.minimum((t[-1] - t) / release, 1) ** 1.5


def band_gain(length, low, high):
    bins = np.fft.rfftfreq(length, 1 / RATE)
    under = (bins / low) ** 4
    over = (bins / high) ** 4
    return np.sqrt(under / ((1 + under) * (1 + over)))


def filtered(samples, low, high):
    return np.fft.irfft(np.fft.rfft(samples) * band_gain(len(samples), low, high), n=len(samples))


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def bow(midi, seconds, rng, staccato=False):
    t = clock(seconds)
    vibrato = np.sin(TAU * rng.uniform(4.5, 5.1) * t + rng.uniform(0, TAU))
    vibrato *= 0.0015 * (1 - np.exp(-2.1 * t))
    pitch = hz(midi) * (1 + vibrato + 0.0035 * np.exp(-23 * t))
    phase = TAU * np.cumsum(pitch) / RATE
    result = np.zeros_like(t)
    bow_pressure = 0.77 + 0.23 * np.exp(-2.8 * t)
    for cents in (-4.5, 1.0, 5.0):
        phi = phase * 2 ** (cents / 1200) + rng.uniform(0, TAU)
        for harmonic in range(1, 10):
            strength = (1 + 0.32 * np.cos(harmonic * 2.3)) / harmonic ** 1.2
            color = 1 - (1 - bow_pressure) * ((harmonic - 1) / 8)
            result += strength * color * np.sin(harmonic * phi)
    rosin = filtered(rng.normal(size=t.size), 750, 3300)
    result = result * 0.34 + (0.028 + 0.055 * np.exp(-7 * t)) * rosin
    if staccato:
        return 0.72 * result * envelope(t, 0.052, 0.12) * (0.54 + 0.46 * np.exp(-4.8 * t))
    swell = 0.66 + 0.34 * np.sin(np.pi * t / seconds) + 0.03 * np.sin(17 * t)
    return result * swell * envelope(t, min(0.32, seconds / 3), min(0.38, seconds / 3))


def horn(midi, seconds, rng):
    t = clock(seconds)
    f = hz(midi)
    vibrato = 0.13 * (1 - np.exp(-2.4 * t)) * np.sin(28 * t)
    phase = TAU * f * (t - 0.00048 * (1 - np.exp(-18 * t))) + vibrato
    swell = envelope(t, min(0.40, seconds * 0.42), min(0.47, seconds * 0.42))
    body = np.sin(phase) + 0.32 * np.sin(2 * phase) + 0.17 * np.sin(3 * phase)
    brass = np.zeros_like(t)
    for harmonic in range(4, 9):
        bell = 0.67 + 0.33 * np.exp(-((f * harmonic - 1120) / 640) ** 2)
        brass += bell * np.sin(harmonic * phase) / (harmonic * 1.65)
    breath = filtered(rng.normal(size=t.size), 600, 1800)
    airflow = 0.97 + 0.03 * np.sin(3.1 * t)
    return 0.80 * airflow * swell * (body + 0.68 * brass * swell + (0.012 + 0.038 * np.exp(-6 * t)) * breath)


def key(midi, seconds):
    t = clock(seconds)
    frequency = hz(midi)
    phase = TAU * frequency * (t + 0.00016 * np.sin(5.2 * t))
    tine = np.sin(phase + 0.075 * np.sin(phase * 2.007) * np.exp(-10 * t))
    tine += 0.26 * np.sin(phase * 2.002) * np.exp(-4 * t)
    tine += 0.09 * np.sin(phase * 3.025) * np.exp(-9 * t)
    return 0.82 * tine * np.exp(-2.42 * t) * envelope(t, 0.075, min(0.32, seconds / 3))


def analog(midi, seconds, rng, sustained=False):
    """A soft-filtered saw pair with slight oscillator drift and tape flutter."""
    t = clock(seconds)
    frequency = hz(midi)
    wow = 0.00036 * np.sin(TAU * 0.57 * t + rng.uniform(0, TAU))
    flutter = 0.00007 * np.sin(TAU * 8.8 * t + rng.uniform(0, TAU))
    phase = TAU * frequency * (t + wow + flutter)
    cutoff = 440 + 690 * (np.sin(np.pi * t / seconds) ** 2 if sustained else np.exp(-9 * t))
    wave = np.zeros_like(t)
    for cents in (-5.5, 4.0):
        oscillator = phase * 2 ** (cents / 1200) + rng.uniform(0, TAU)
        for harmonic in range(1, 13):
            partial = frequency * harmonic
            if partial >= RATE / 2:
                break
            strength = 1 / (harmonic * (1 + (partial / cutoff) ** 4))
            wave += strength * np.sin(harmonic * oscillator)
    wave = 0.46 * wave + 0.27 * np.sin(phase * 0.5)
    if sustained:
        return wave * envelope(t, min(1.12, seconds / 3), min(1.35, seconds / 3))
    return 0.78 * wave * envelope(t, 0.052, min(0.21, seconds / 2)) * (0.62 + 0.38 * np.exp(-5 * t))


def slow_pad(midi, seconds, rng):
    t = clock(seconds)
    pitch = hz(midi)
    drift = 0.0017 * np.sin(TAU * 0.083 * t + rng.uniform(0, TAU))
    drift += 0.00028 * np.sin(TAU * 0.41 * t + rng.uniform(0, TAU))
    phase = TAU * pitch * (t + drift)
    wave = np.zeros_like(t)
    for cents, weight in [(-3.8, 0.51), (2.9, 0.49)]:
        oscillator = phase * 2 ** (cents / 1200) + rng.uniform(0, TAU)
        color = 0.72 + 0.28 * np.sin(TAU * 0.041 * t + rng.uniform(0, TAU))
        wave += weight * (np.sin(oscillator) + color * (
            0.30 * np.sin(2 * oscillator) + 0.13 * np.sin(3 * oscillator)
            + 0.046 * np.sin(4 * oscillator)
        ))
    breath = 0.95 + 0.05 * np.sin(TAU * 0.071 * t + rng.uniform(0, TAU))
    attack = min(rng.uniform(5.0, 7.6), seconds * 0.35)
    fade_in = np.sin(np.minimum(t / attack, 1.0) * np.pi / 2) ** 2
    release = min(8.7, seconds * 0.42)
    fade_out = np.sin(np.minimum((t[-1] - t) / release, 1.0) * np.pi / 2) ** 2
    return wave * breath * fade_in * fade_out


def distant_string(midi, seconds, rng):
    """Swelled electric-string harmonics with a slowly drifting doubled voice."""
    t = clock(seconds)
    frequency = hz(midi)
    vibrato = 0.00017 * np.sin(TAU * 1.85 * t) * (1 - np.exp(-0.71 * t))
    phase = TAU * frequency * (t + vibrato)
    stiffness = 0.00012
    pick = rng.uniform(0.14, 0.21)
    pickup = 0.24
    fundamental = np.sin(np.pi * pick) * np.sin(np.pi * pickup)
    wave = np.zeros_like(t)
    for harmonic in range(1, 11):
        stretch = np.sqrt((1 + stiffness * harmonic ** 2) / (1 + stiffness))
        if frequency * harmonic * stretch >= RATE / 2:
            break
        resonance = np.sin(np.pi * harmonic * pick) * np.sin(np.pi * harmonic * pickup)
        strength = resonance / (fundamental * harmonic ** 1.59)
        damping = 0.12 + 0.12 * harmonic ** 0.84
        main = harmonic * phase * stretch
        doubled = main * 2 ** (-3.4 / 1200) + 0.21 * harmonic
        wave += strength * (0.77 * np.sin(main) + 0.23 * np.sin(doubled)) * np.exp(-damping * t)
    attack = min(rng.uniform(0.96, 1.40), seconds / 3)
    return 0.95 * np.tanh(1.15 * wave) * envelope(t, attack, min(2.75, seconds * 0.46))


def soft_pulse(midi, seconds):
    t = clock(seconds)
    phase = TAU * hz(midi) * (t + 0.00035 * (1 - np.exp(-21 * t)))
    body = np.sin(phase) * (0.77 + 0.23 * np.exp(-0.87 * t))
    color = 0.060 * np.sin(2 * phase) * np.exp(-1.4 * t)
    return (body + color) * envelope(t, min(0.70, seconds * 0.36), min(1.62, seconds / 2))


def drum(low, seconds, rng):
    t = clock(seconds)
    phase = TAU * (low * t + 0.70 * (1 - np.exp(-9 * t)))
    skin = np.sin(phase) + 0.24 * np.sin(phase * 1.47) * np.exp(-5 * t)
    strike = filtered(rng.normal(size=t.size), 140, 760) * np.exp(-25 * t)
    return 0.78 * (skin * np.exp(-3.8 * t) + 0.28 * strike) * envelope(t, 0.063, 0.22)


def wire(rng, seconds=0.25):
    t = clock(seconds)
    noise = rng.normal(size=t.size)
    wires = filtered(noise, 760, 2600) * np.exp(-18 * t)
    shell = filtered(noise, 170, 900) * np.exp(-31 * t)
    skin = np.sin(TAU * (176 * t + 0.26 * (1 - np.exp(-30 * t))))
    fade_in = min(0.037, seconds / 5)
    return (0.62 * wires + 0.56 * shell + 0.43 * skin * np.exp(-21 * t)) * envelope(t, fade_in, 0.082)


def metal(rng, seconds):
    t = clock(seconds)
    sheet = sum(np.sin(TAU * f * t + rng.uniform(0, TAU)) for f in [713, 1070, 1501, 1927, 2719]) / 3
    return 0.67 * sheet * np.exp(-2.1 * t) * envelope(t, 0.14, 0.31)


class Arrangement:
    def __init__(self, bpm, bars, seed):
        self.beat = 60 / bpm
        self.rng = np.random.default_rng(seed)
        self.mix = np.zeros((round(RATE * self.beat * bars * 4), 2), np.float32)

    def put(self, beat, voice, level, pan=0):
        # Folding at bar one preserves the last note's release on repeat.
        start = round(beat * self.beat * RATE) % len(self.mix)
        angle = (pan + 1) * np.pi / 4
        stereo = voice[:, None] * (level * np.array([np.cos(angle), np.sin(angle)]))
        first = min(len(stereo), len(self.mix) - start)
        self.mix[start:start + first] += stereo[:first]
        if first < len(stereo):
            self.mix[:len(stereo) - first] += stereo[first:]

    def answer(self, beat, voice, level, pan):
        self.put(beat, voice, level, pan)
        self.put(beat + 1.07 / self.beat, voice, level * 0.37, -pan)
        self.put(beat + 2.79 / self.beat, voice, level * 0.15, 0.72 * pan)

    def _room_spectrum(self, length, room_seconds, channel):
        # Band-limited late reflections follow a quieter set of distinct early reflections.
        t = clock(room_seconds)
        response = filtered(self.rng.normal(size=len(t)), 162, 2950)
        response *= np.exp(-6.9 * t / room_seconds) * np.clip((t - 0.077) / 0.070, 0, 1)
        response *= 0.22 / np.linalg.norm(response)
        taps = [(0.038, 0.063), (0.058, 0.041), (0.092, 0.029)] if channel == 0 else [
            (0.044, 0.060), (0.066, 0.045), (0.107, 0.031),
        ]
        shape = np.array([0.24, 0.52, 0.24])
        for delay, gain in taps:
            index = round(delay * RATE)
            response[index:index + shape.size] += shape * gain
        return np.fft.rfft(response.astype(np.float32), n=length)

    @staticmethod
    def _integrated_loudness(audio):
        probe = subprocess.run([
            "ffmpeg", "-hide_banner", "-nostats", "-loglevel", "info",
            "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "pipe:0",
            "-af", "ebur128=framelog=verbose", "-f", "null", "-",
        ], input=audio.tobytes(), stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, check=True)
        match = re.search(rb"Integrated loudness:\s+I:\s+(-?\d+(?:\.\d+)?)\s+LUFS", probe.stderr)
        if match is None:
            raise RuntimeError("FFmpeg did not report integrated loudness.")
        return float(match.group(1))

    def finish(self, filename, title, rms=0.125, room_seconds=1.65, quality=5):
        # Render the room cyclically so the ambience carries across the seam.
        length = len(self.mix)
        room_seconds *= 1.55
        spectrum = np.fft.rfft(self.mix, axis=0)
        center = (spectrum[:, 0] + spectrum[:, 1]) * 0.5
        for channel in (0, 1):
            room_send = 0.63 * center + 0.37 * spectrum[:, channel]
            spectrum[:, channel] += room_send * self._room_spectrum(length, room_seconds, channel)
        del room_send, center

        bins = np.fft.rfftfreq(length, 1 / RATE)
        low_shelf = 1 / (1 + (bins / 155) ** 2)
        low_mid_bell = np.exp(-0.5 * (np.log2(np.maximum(bins, 1) / 195) / 0.72) ** 2)
        high_shelf = bins ** 2 / (bins ** 2 + 1540 ** 2)
        equalization = 10 ** ((-1.0 * low_shelf + 1.30 * low_mid_bell - 4.0 * high_shelf) / 20)
        spectrum *= (equalization * band_gain(length, 31, 7600))[:, None]
        del low_shelf, low_mid_bell, high_shelf, equalization
        center = (spectrum[:, 0] + spectrum[:, 1]) * 0.5
        side_gain = (0.5 + 0.07 * bins ** 2 / (bins ** 2 + 510 ** 2)) * bins ** 2 / (bins ** 2 + 110 ** 2)
        side = (spectrum[:, 0] - spectrum[:, 1]) * side_gain.astype(np.float32)
        spectrum[:, 0] = center + side
        spectrum[:, 1] = center - side
        del bins, side_gain, center, side

        self.mix = np.fft.irfft(spectrum, n=length, axis=0)
        del spectrum
        self.mix *= 0.105 / (1.04 * np.sqrt(np.mean(self.mix ** 2)))
        np.tanh(self.mix, out=self.mix)
        result = self.mix.astype("<f4", copy=False)
        result *= 1.04
        # Static gain keeps section dynamics and distinguishes the quieter cues.
        target_lufs = -19.0 + 9.0 * np.log10(rms / 0.125)
        gain = 10 ** ((target_lufs - self._integrated_loudness(result)) / 20)
        result *= min(gain, 10 ** (-2.5 / 20) / np.max(np.abs(result)))
        OUT.mkdir(exist_ok=True, parents=True)
        subprocess.run([
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "f32le", "-ar",
            str(RATE), "-ac", "2", "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", str(quality),
            "-metadata", f"title={title}", "-metadata", "album=Panmunjom 1976",
            "-metadata", f"license={LICENSE}", str(OUT / filename),
        ], input=result.tobytes(), check=True)


def held_harmony(score, harmony, pulse_sections, *, section_beats=8, depth=1.0):
    rng = score.rng
    for index, (root, inner, upper) in enumerate(harmony):
        beat = index * section_beats
        seconds = section_beats * score.beat
        slow_change = 0.86 + 0.14 * np.sin(np.pi * index / len(harmony)) ** 2
        score.put(beat - 2.8, slow_pad(root, seconds + 6.9, rng), 0.166 * depth * slow_change)
        score.put(beat - 0.8, slow_pad(inner, seconds + 6.4, rng), 0.177 * slow_change, -0.39)
        if index % 4 != 0:
            score.put(beat + 1.8, slow_pad(upper, seconds + 6.2, rng), 0.113, 0.49)
        if index in pulse_sections:
            position = 0.75 + rng.uniform(0.2, 0.73) * section_beats
            pitch = root + 12 if root < 36 else root
            score.put(beat + position, soft_pulse(pitch, 3.65), 0.072 * depth)


def theme_responses(score, phrases, level):
    rng = score.rng
    for index, (bar, phrase) in enumerate(phrases.items()):
        for step, (offset, note, beats) in enumerate(phrase[::2]):
            position = 4 * bar + offset + 0.39 * step
            sound = distant_string(note, 4.45 + min(1.8, beats * score.beat), rng)
            pan = 0.35 if (index + step) % 2 else -0.36
            score.answer(position, sound, level * (0.78 if step else 1.0), pan)


def night_watch():
    score = Arrangement(bpm=72, bars=24, seed=19760820)
    rng = score.rng
    harmony = [(45, 52, 60), (45, 55, 64), (41, 57, 64), (43, 59, 62),
               (38, 57, 65), (40, 56, 62), (41, 57, 60), (43, 59, 64),
               (45, 52, 60), (41, 57, 64), (38, 57, 65), (45, 52, 59)]
    held_harmony(score, harmony, (3, 7, 10))

    # The A–C–G sharp–E subject falls quiet in the middle, then returns slower.
    subject = {
        2: [(0.1, 69, 1.7), (2.05, 72, 0.95), (3.55, 68, 1.1), (5.05, 64, 2.2)],
        16: [(0.45, 69, 2.4), (3.23, 72, 1.3), (5.0, 68, 0.75), (6.05, 64, 1.9)],
    }
    theme_responses(score, subject, 0.159)
    echoes = {6: [(0.8, 67), (3.15, 62), (5.5, 64)],
              10: [(1.3, 71), (3.1, 74), (6.15, 68)],
              19: [(0.5, 64), (3.2, 67)], 22: [(0.8, 64), (4.7, 59)]}
    for bar, phrase in echoes.items():
        offset, note = phrase[-1]
        score.answer(4 * bar + offset, distant_string(note, 5.1, rng), 0.092, 0.41)
    score.finish("night_watch.ogg", "경계 근무 / Night Watch")


def dispatch():
    score = Arrangement(bpm=84, bars=24, seed=19760818)
    # The pedal stays on D while the strings move between D minor, E-flat and B-flat.
    chords = [(38, 53, 57), (38, 52, 58), (39, 55, 58), (34, 53, 57),
              (36, 52, 55), (38, 53, 57), (43, 53, 58), (33, 52, 55),
              (38, 53, 57), (41, 53, 60), (39, 55, 58), (33, 52, 55)]
    calls = {2: [(0.5, 62, 1.6), (2.75, 65, 0.8)], 3: [(0.36, 64, 2.35)],
             8: [(1.2, 57, 1.45), (3.05, 60, 0.65)], 9: [(0.48, 62, 2.5)],
             14: [(0.2, 65, 1.7), (2.6, 69, 1.15)], 15: [(0.3, 67, 2.6)],
             19: [(0.75, 65, 1.25), (2.82, 64, 0.7)], 20: [(0.2, 62, 2.8)]}
    held_harmony(score, chords, (1, 5, 9), depth=1.12)
    theme_responses(score, calls, 0.166)
    score.finish("dispatch_on_hold.ogg", "보류된 전문 / Dispatch on Hold")


def listening_watch():
    score = Arrangement(bpm=96, bars=28, seed=19760819)
    harmony = [(40, 55, 59), (40, 54, 60), (43, 55, 62), (38, 54, 57),
               (40, 55, 59), (41, 57, 60), (40, 54, 62), (35, 54, 57),
               (40, 55, 59), (36, 55, 62), (38, 57, 62), (41, 60, 64),
               (40, 55, 59), (35, 54, 57)]
    lead_phrases = {
        4: [(0.75, 64, 1.4), (2.75, 62, 1.1), (4.45, 67, 1.8), (6.8, 66, 0.8)],
        10: [(0.65, 69, 1.5), (2.65, 67, 0.8), (4.3, 66, 1.65), (6.9, 62, 0.72)],
        18: [(0.75, 64, 1.7), (3.11, 62, 0.8), (4.55, 67, 1.7), (6.9, 69, 0.8)],
        24: [(1.45, 67, 1.8), (4.7, 66, 1.5), (6.72, 64, 0.80)],
    }
    held_harmony(score, harmony, (2, 6, 9, 12), depth=1.04)
    theme_responses(score, lead_phrases, 0.145)
    score.finish("listening_watch.ogg", "전파 감시 / Listening Watch")


def border_clock():
    score = Arrangement(bpm=128, bars=32, seed=19760821)
    harmony = [(38, 53, 57), (38, 52, 58), (34, 53, 58), (43, 53, 58),
               (39, 55, 58), (41, 53, 60), (36, 52, 55), (33, 52, 58)]
    signal_phrases = {
        4: [(0.15, 62, 1.65), (2.3, 65, 0.68), (3.25, 64, 0.5), (4.22, 62, 2.0), (6.8, 58, 0.8)],
        12: [(0.26, 60, 1.7), (2.6, 63, 0.8), (3.7, 58, 1.0), (5.75, 57, 1.9)],
        20: [(0.18, 62, 1.65), (2.32, 65, 0.68), (3.28, 64, 0.56), (4.22, 62, 1.7), (6.47, 67, 1.2)],
        28: [(0.23, 64, 1.55), (2.2, 60, 0.8), (3.5, 58, 1.04), (5.72, 57, 1.7)],
    }
    held_harmony(score, harmony, (1, 4, 6), section_beats=16, depth=1.22)
    theme_responses(score, signal_phrases, 0.178)
    score.finish("border_clock.ogg", "경계선의 시계 / Border Clock")


def signal_in_the_fog():
    score = Arrangement(bpm=68, bars=24, seed=19760822)
    rng = score.rng
    harmony = [(37, 55, 62), (37, 56, 64), (33, 57, 63), (39, 54, 61),
               (42, 57, 64), (37, 56, 62), (40, 55, 61), (35, 54, 62),
               (33, 57, 64), (38, 57, 63), (39, 54, 61), (37, 56, 62)]
    calls = {1: [(0.5, 73), (1.95, 76), (3.23, 74)],
             5: [(0.68, 68), (2.7, 73)],
             9: [(0.36, 74), (1.9, 72), (3.25, 68)],
             13: [(1.4, 71)],
             17: [(0.5, 73), (1.8, 76), (3.0, 79)],
             19: [(0.42, 77), (2.15, 73)], 22: [(1.27, 68)]}
    held_harmony(score, harmony, (1, 6, 10), depth=0.91)
    for bar, phrase in calls.items():
        offset, note = phrase[0]
        pan = -0.38 if bar % 4 == 1 else 0.33
        score.answer(4 * bar + offset, distant_string(note, 6.1, rng), 0.14, pan)
    score.finish("signal_in_the_fog.ogg", "안개 속 신호 / Signal in the Fog")


def relay_station():
    score = Arrangement(bpm=112, bars=32, seed=19760823)
    harmony = [(40, 55, 59), (36, 55, 60), (38, 54, 60), (43, 55, 62),
               (40, 55, 62), (41, 53, 60), (36, 55, 59), (35, 54, 60)]
    phrases = {
        4: [(0.44, 67, 0.75), (1.6, 64, 0.55), (2.87, 66, 0.95),
            (4.46, 60, 0.75), (5.82, 59, 0.5), (6.95, 64, 0.96)],
        10: [(1.15, 64, 0.6), (2.82, 62, 1.25), (4.95, 60, 0.95), (6.9, 62, 1.06)],
        18: [(0.42, 67, 0.68), (1.52, 64, 0.65), (3.03, 66, 1.0),
             (4.82, 69, 1.3), (6.7, 67, 1.15)],
        26: [(0.5, 65, 0.85), (2.08, 64, 1.3), (4.1, 59, 0.82), (6.03, 60, 1.64)],
    }
    held_harmony(score, harmony, (0, 4, 7), section_beats=16, depth=1.18)
    theme_responses(score, phrases, 0.150)
    score.finish("relay_station.ogg", "중계소 / Relay Station")


def beyond_the_checkpoint():
    score = Arrangement(bpm=92, bars=28, seed=19760824)
    rng = score.rng
    harmony = [(41, 56, 60), (37, 56, 63), (39, 55, 60), (36, 55, 61),
               (41, 56, 63), (34, 53, 60), (42, 57, 61), (36, 55, 63),
               (41, 56, 60), (39, 55, 62), (37, 56, 64), (34, 53, 60),
               (42, 54, 61), (36, 55, 61)]
    opening_line = [(0.3, 68, 1.8), (2.25, 67, 0.76), (3.45, 65, 1.55),
                    (5.3, 60, 0.96), (6.8, 63, 1.52), (9.3, 61, 1.07),
                    (10.52, 60, 1.65), (13.2, 65, 2.65)]
    return_line = [(0.33, 68, 1.9), (2.5, 67, 0.8), (3.72, 65, 2.02),
                    (6.5, 62, 1.4), (9.13, 64, 1.5), (11.2, 60, 1.1),
                    (13.5, 65, 2.38)]
    responses = {9: [(0.45, 65, 1.7), (2.6, 67, 1.1), (5.05, 65, 2.25)],
                 22: [(0.4, 60, 1.25), (2.6, 63, 1.35), (4.75, 62, 1.22), (6.5, 60, 1.8)]}
    held_harmony(score, harmony, (2, 5, 11), depth=0.98)
    theme_responses(score, {2: opening_line, 16: return_line}, 0.151)
    for bar, phrase in responses.items():
        offset, note, length = phrase[-1]
        tone = bow(note, 4.0 + length * score.beat, rng)
        score.put(4 * bar + offset, tone, 0.064, 0.38)
    score.finish("beyond_the_checkpoint.ogg", "초소 너머 / Beyond the Checkpoint")


def first_light_watch():
    score = Arrangement(bpm=60, bars=32, seed=19760825)
    rng = score.rng
    # Shared tones bridge the chords while the foreground moves in and out.
    harmony = [(38, 50, 57, 64), (34, 53, 57, 60), (43, 55, 58, 62), (36, 55, 57, 64),
               (38, 53, 57, 59), (39, 55, 58, 65), (33, 52, 57, 60), (38, 52, 57, 64)]
    string_phrases = (
        [(4.5, 64), (7.2, 69), (10.4, 71)], [(6.9, 69), (11.8, 65)],
        [(5.2, 65), (9.1, 67), (12.0, 62)], [(8.6, 64)],
        [(4.0, 64), (6.1, 69), (10.6, 71), (13.4, 65)], [(8.0, 70), (10.8, 67)],
        [(5.5, 67), (11.25, 64)], [(5.1, 69), (10.3, 64)],
    )
    pad_parts = [(-3.5, 0.155, 0.0), (-1.8, 0.17, -0.47), (-0.9, 0.15, 0.44), (0.7, 0.09, 0.20)]
    for index, notes in enumerate(harmony):
        start = index * 16
        for voice, (note, (offset, level, pan)) in enumerate(zip(notes, pad_parts)):
            if voice == 3 and index in (0, 3, 7):
                continue
            seconds = 25.70 if voice < 2 else 22.4
            score.put(start + offset, slow_pad(note, seconds, rng), level, pan)
        if index in (1, 4, 5):
            score.put(start + 6.15 + rng.uniform(-1.6, 1.6), soft_pulse(notes[0], 3.9), 0.055)
        for beat, note in string_phrases[index][::2]:
            string = distant_string(note, 6.35, rng)
            score.answer(start + beat, string, 0.15, -0.32 if index % 2 else 0.37)
    score.finish("first_light_watch.ogg", "새벽 관측 / First Light Watch", rms=0.091, room_seconds=3.2)


def quiet_frequency():
    score = Arrangement(bpm=56, bars=28, seed=19760826)
    rng = score.rng
    harmony = [(33, 52, 60, 71), (33, 55, 59, 67), (29, 53, 60, 69), (31, 50, 57, 62),
               (33, 52, 60, 70), (34, 53, 60, 67), (33, 52, 57, 71)]
    pad_parts = [(-3.1, 0.161, 0.02), (-1.4, 0.16, -0.45), (0.1, 0.123, 0.46), (1.45, 0.047, -0.26)]
    pulse_times = {1: 7.0, 4: 3.9, 6: 10.25}
    for index, notes in enumerate(harmony):
        start = index * 16
        for note, (offset, level, pan) in zip(notes, pad_parts):
            score.put(start + offset, slow_pad(note, 25.4, rng), level, pan)
        if index in pulse_times:
            score.put(start + pulse_times[index], soft_pulse(notes[0] + 12, 3.8), 0.064, -0.035)
        if index in (1, 3, 4, 6):
            note = notes[-1] - 12
            score.answer(start + 5.1, distant_string(note, 6.65, rng), 0.115, 0.35 if index % 2 else -0.32)
        if index in (0, 2, 3, 5, 6):
            t = clock(11.2)
            static = filtered(rng.normal(size=len(t)), 370, 1420) * envelope(t, 2.5, 3.8)
            score.put(start + 3.2, static, 0.032, 0.17 if index % 2 == 0 else -0.17)
    score.finish("quiet_frequency.ogg", "빈 주파수 / Quiet Frequency", rms=0.089, room_seconds=3.6)


if __name__ == "__main__":
    night_watch()
    dispatch()
    listening_watch()
    border_clock()
    signal_in_the_fog()
    relay_station()
    beyond_the_checkpoint()
    first_light_watch()
    quiet_frequency()
