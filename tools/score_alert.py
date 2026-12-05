"""Render the six original alert cues with NumPy and FFmpeg.

Run python tools/score_alert.py [cue ...]. All pitched parts, drum heads, wires
and metal are synthesized here or in compose_score, without external samples.
Times are quarter notes, including in the compound and asymmetric meters.
"""

import argparse
from dataclasses import dataclass
from functools import lru_cache

import numpy as np

from compose_score import Arrangement, TAU, analog, bow, clock, envelope, filtered, horn, hz, key


@dataclass(frozen=True)
class Cue:
    slug: str
    title: str
    bpm: int
    meter: float
    bars: int
    tonic: int
    seed: int
    # Chromatic bass offsets for an eight-bar harmonic phrase.
    bass: tuple
    # Each section spans eight bars. Levels describe the entrance and retreat of players.
    sections: tuple
    # Offset, chord tone (0=root, 1=fifth, 2=octave, 3=third), accent.
    ostinato: tuple
    # Offset in a two-bar phrase, semitones above the tonic, note length.
    call: tuple
    reply: tuple
    # Offset, instrument and striking strength.
    kit: tuple
    lead: str
    pulse: str


CUES = (
    Cue("watchword", "영시의 암구호 / Watchword at Zero Hour", 100, 4, 48, 38, 760801,
        (0, 0, -2, -5, -4, -4, -2, 0), (.61, .73, .90, .57, 1., .66),
        ((0, 0, 1), (.75, 1, .64), (1.5, 2, .79), (2, 0, .89), (2.5, 1, .56), (3.5, 3, .75)),
        ((.5, 7, 1.4), (2.5, 5, .74), (3.5, 8, 1.2), (5.25, 7, 2.1)),
        ((0, 10, 1.55), (2.25, 8, .83), (3.5, 5, 2.1), (6.5, 3, .95)),
        ((0, "floor", 1), (1.5, "stick", .56), (2, "field", .69), (3.5, "tom", .60)),
        "brass", "short"),
    Cue("sealed_dispatch", "봉인된 전문 / Sealed Dispatch", 96, 5, 40, 40, 760802,
        (0, 0, -3, -2, -5, -5, -2, 0), (.53, .71, .59, .84, .57),
        ((0, 0, 1), (1, 1, .54), (2.5, 3, .79), (3, 0, .88), (4.5, 1, .54)),
        ((0, 10, 2.35), (3.5, 7, .77), (5, 8, 1.75), (7.5, 5, 1.9)),
        ((1., 3, 1.35), (3.5, 5, 1.05), (5, 2, 2.65), (8.5, 0, .98)),
        ((0, "tom", .62), (1.5, "stick", .54), (3, "stick", .79), (4., "brush", .52)),
        "piano", "pluck"),
    Cue("muster_clock", "집결 시각 / Muster Clock", 120, 4, 56, 35, 760803,
        (0, -2, -2, 0, 3, 0, -4, -2), (.67, .80, .68, .94, .61, .90, .68),
        ((0, 0, 1), (.5, 2, .63), (1.5, 1, .83), (2.5, 0, 1), (3.25, 1, .67), (3.75, 3, .72)),
        ((0, 3, .82), (1.5, 7, .80), (3., 5, 1.86), (5.5, 2, 1.60)),
        ((.75, 8, 1.61), (3.0, 7, 1.40), (5.25, 3, .82), (6.5, 5, 1.2)),
        ((0, "floor", .83), (1, "stick", .64), (1.75, "tom", .69), (2.5, "floor", .75), (3, "field", .74)),
        "brass", "pluck"),
    Cue("red_minute", "붉은 분침 / Red Minute", 144, 4, 72, 38, 760804,
        (0, 0, -4, -4, -2, 3, -5, -1), (.79, .91, .73, 1., .70, .85, .95, 1., .74),
        ((0, 0, 1), (.5, 2, .60), (1., 1, .71), (1.5, 0, 1), (2., 3, .70), (2.5, 1, .65), (3., 2, .97), (3.5, 1, .70)),
        ((0, 7, .91), (1.5, 8, .88), (3, 12, 1.50), (5., 10, 1.10), (6.5, 7, .84)),
        ((.5, 5, 1.8), (3, 7, .74), (4., 3, 2.13), (7., 2, .72)),
        ((0, "floor", 1), (1., "field", .87), (1.5, "tom", .72), (2.5, "floor", .80), (3., "field", 1), (3.75, "stick", .62)),
        "brass", "short"),
    Cue("crosscurrent", "교차 신호 / Crosscurrent", 128, 3.5, 80, 41, 760805,
        (0, -2, 0, 3, -5, -4, -2, 0), (.72, .91, .78, .96, .65, .87, 1., .76, .98, .72),
        ((0, 0, 1), (.5, 1, .70), (1, 2, .68), (1.5, 0, .98), (2., 3, .62), (2.5, 1, .94), (3., 0, .70)),
        ((.5, 2, .75), (1.5, 3, 1.35), (3.5, 10, .95), (5., 7, 1.50)),
        ((0, 8, 1.1), (1.5, 7, .70), (2.5, 5, .63), (3.5, 3, 1.90), (6., 2, .68)),
        ((0, "floor", 1), (.75, "stick", .65), (1.5, "field", .86), (2.5, "tom", 1), (3.0, "brush", .76)),
        "string", "pluck"),
    Cue("last_corridor", "마지막 회랑 / The Last Corridor", 150, 3, 96, 36, 760806,
        (0, -5, -4, -2, 0, 3, -2, -1), (.79, .89, .74, .94, .83, .67, .88, 1., .74, .92, 1., .73),
        ((0, 0, 1), (.5, 1, .65), (1, 3, .77), (1.5, 2, 1), (2., 1, .68), (2.5, 0, .76)),
        ((0, 0, 1.27), (1.5, 3, .88), (3., 7, 2.40)),
        ((0, 10, .96), (1.5, 8, 1.2), (3., 5, 1.1), (4.5, 3, 1.11)),
        ((0, "floor", 1), (.75, "tom", .60), (1.5, "field", .96), (2., "tom", .67), (2.5, "tom", .84)),
        "string", "short"),
)


def pluck(midi, seconds, rng):
    t = clock(seconds)
    phase = TAU * hz(midi) * (t + .00016 * (1 - np.exp(-30 * t)))
    position = rng.uniform(.18, .25)
    wave = np.zeros_like(t)
    for partial in range(1, 13):
        weight = np.sin(np.pi * partial * position) / partial ** 1.36
        wave += weight * np.sin(partial * phase * (1 + partial ** 2 * .00006)) * np.exp(-(3.2 + .95 * partial) * t)
    return 1.4 * wave * envelope(t, .007, min(seconds / 3, .085))


def bass_reed(midi, seconds, rng):
    t = clock(seconds)
    pitch = hz(midi)
    phase = TAU * pitch * (t - .0005 * (1 - np.exp(-18 * t))) + .035 * np.sin(22 * t)
    wave = np.sin(phase) + .36 * np.sin(3 * phase) + .20 * np.sin(5 * phase) + .08 * np.sin(7 * phase)
    reed = filtered(rng.standard_normal(len(t)), 520, 2500)
    return (wave + .047 * reed) * envelope(t, min(.072, seconds / 3), min(.16, seconds / 3))


def percussion(name, rng):
    duration = {"floor": 1.1, "tom": .60, "field": .37, "stick": .115, "brush": .15, "cymbal": 1.85}[name]
    t = clock(duration)
    noise = rng.standard_normal(len(t))
    if name == "cymbal":
        wash = filtered(noise, 1900, 9300) * np.exp(-3.1 * t)
        plate = sum(np.sin(TAU * pitch * t + rng.uniform(0, TAU)) for pitch in (834, 1197, 1681, 2844)) / 10
        return (wash + plate * np.exp(-5 * t)) * envelope(t, .026, .25)
    if name == "stick":
        wood = np.sin(TAU * 894 * t) + .44 * np.sin(TAU * 1559 * t)
        return wood * np.exp(-61 * t) * envelope(t, .001, .04)
    if name in ("field", "brush"):
        rattle = filtered(noise, 900, 6700)
        head = np.sin(TAU * (174 * t + .40 * (1 - np.exp(-35 * t))))
        if name == "brush":
            return rattle * np.exp(-24 * t) * envelope(t, .012, .06)
        return (.98 * rattle * np.exp(-15 * t) + .72 * head * np.exp(-23 * t)) * envelope(t, .0028, .11)
    low = (49 if name == "floor" else 94) * rng.uniform(.98, 1.02)
    phase = TAU * (low * t + .90 * (1 - np.exp(-20 * t)))
    skin = np.sin(phase) + .29 * np.sin(1.52 * phase) * np.exp(-4 * t) + .16 * np.sin(2.17 * phase)
    stick = filtered(noise, 650, 3700) * np.exp(-42 * t)
    return (skin * np.exp(-4.7 * t) + .51 * stick) * envelope(t, .0038, .16)


def render(cue):
    score = Arrangement(cue.bpm, cue.bars * cue.meter / 4, cue.seed)
    rng = score.rng
    voices = {
        "short": lambda p, s: bow(p, s, rng, staccato=True),
        "pluck": lambda p, s: pluck(p, s, rng),
        "string": lambda p, s: bow(p, s, rng),
        "brass": lambda p, s: horn(p, s, rng),
        "piano": key,
        "electric": lambda p, s: analog(p, s, rng),
        "reed": lambda p, s: bass_reed(p, s, rng),
    }

    @lru_cache(maxsize=480)
    def note_sample(instrument, pitch, ticks, variation):
        return voices[instrument](pitch, ticks / 24 * score.beat).astype(np.float32)

    drums = {name: [percussion(name, rng) for _ in range(5)] for name in ("floor", "tom", "field", "stick", "brush", "cymbal")}
    pan = {"floor": .03, "tom": -.29, "field": .25, "stick": -.38, "brush": .37, "cymbal": -.26}

    def play(beat, instrument, pitch, duration, gain, position):
        variant = int(rng.integers(3))
        sample = note_sample(instrument, pitch, max(2, round(duration * 24)), variant)
        score.put(beat + rng.uniform(-.012, .012), sample, gain * rng.uniform(.92, 1.04), position + rng.uniform(-.03, .03))

    def hit(beat, name, gain):
        score.put(beat + rng.uniform(-.013, .013), drums[name][rng.integers(5)], gain * rng.uniform(.91, 1.05), pan[name])

    for bar in range(cue.bars):
        block, index = divmod(bar, 8)
        heat = cue.sections[block]
        start = bar * cue.meter
        shift = cue.bass[index]
        # Change the order of the middle two harmonies on alternate statements.
        if block % 3 == 1 and 2 <= index <= 3:
            shift = cue.bass[5 - index]
        root = cue.tonic + shift
        third = 4 if shift in (-5, -4, -2, 3) else 3
        chord = (root, root + 7, root + 12, root + third)
        break_bar = index == 7 and block % 2 == 0

        for step, (offset, tone, accent) in enumerate(cue.ostinato):
            if (break_bar and offset >= cue.meter - 1) or (heat < .72 and accent < .70):
                continue
            length = .58 if accent >= .90 else .40
            pitch = chord[tone] + (12 if heat >= .90 and index in (5, 6) and step % 3 == 1 else 0)
            play(start + offset, cue.pulse, pitch, length, .33 * accent * heat, -.22)
            if heat >= .86 and accent >= .90:
                play(start + offset + .018, "short", pitch + 12, length * .78, .115 * heat, .37)

        # A quiet long bass connects the gaps left by the rhythmic section.
        play(start, "brass", root - 5 if shift == -1 else root, cue.meter * .84, .11 * heat, .07)
        if cue.slug == "red_minute":
            for offset in (0, 1.5, 3):
                play(start + offset + .04, "electric", root, .90 if offset == 0 else .58, .24 * heat, .02)
        if cue.slug == "last_corridor" and index in (1, 3, 5, 7):
            play(start, "reed", root + 12, 1.35, .30 * heat, -.26)
            play(start + 1.5, "reed", root + third + 12, .87, .24 * heat, -.26)
        if index % 2 == 0 or heat >= .84:
            length = cue.meter * (.96 if heat >= .84 else 1.60)
            play(start + .07, "string", root + 19, length, .119 * heat, .42)
            play(start + .15, "string", root + 12 + third, length * .95, .10 * heat, -.47)

        # Leave space between the two-bar call and its answer. The middle
        # statements pass to a second instrument in a different register.
        if index in (0, 4) or (index == 2 and heat >= .88):
            answer = index == 4
            phrase = cue.reply if answer else cue.call
            instrument = cue.lead
            if (block % 3 == 1 and answer) or index == 2:
                instrument = "piano" if cue.lead == "string" else "string"
            octave = 24 if instrument in ("piano", "string") else 12
            for offset, interval, duration in phrase:
                if heat < .60 and duration < 1:
                    continue
                timing = start + offset
                pitch = cue.tonic + octave + interval
                play(timing, instrument, pitch, duration, .30 * heat + .038, -.03 if answer else .12)
                if heat >= .90 and duration > 1.3:
                    play(timing + .032, "brass", pitch - 12, duration * .93, .16, -.28)

        for offset, name, strength in cue.kit:
            if (heat < .72 and strength < .69) or (break_bar and offset >= cue.meter - 1):
                continue
            hit(start + offset, name, strength * heat * (.33 if name in ("floor", "field") else .23))
        if heat >= .77:
            for step in range(int(2 * cue.meter)):
                if step % 2 or (index + step) % 3 == 0:
                    hit(start + .5 * step, "brush", heat * (.082 if step % 2 else .048))
        if index in (3, 7):
            end = start + cue.meter
            if heat >= .78:
                for offset, strength in ((.75, .22), (.48, .25), (.36, .15), (.22, .31)):
                    hit(end - offset, "field" if index == 7 else "tom", strength * heat)
            elif not break_bar:
                hit(end - .50, "tom", .17)
        if index == 0:
            if block and cue.sections[block - 1] < heat:
                hit(start, "cymbal", .24 * heat)
            elif bar == 0 and cue.bpm >= 128:
                hit(start, "cymbal", .32)
                hit(start + .20, "field", .14)

    print(f"Mastering {cue.slug}", flush=True)
    score.finish("alert_" + cue.slug + ".ogg", cue.title, rms=.152 if cue.bpm >= 128 else .128,
                 room_seconds=1.25 if cue.lead == "piano" else 1.55, quality=3)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cues", nargs="*", help="Optional cue slugs")
    requested = parser.parse_args().cues
    unknown = set(requested) - {cue.slug for cue in CUES}
    if unknown:
        parser.error("unknown cues: " + ", ".join(sorted(unknown)))
    for selected in CUES:
        if not requested or selected.slug in requested:
            print(f"Scoring {selected.slug}", flush=True)
            render(selected)
