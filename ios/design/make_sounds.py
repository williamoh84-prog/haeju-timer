#!/usr/bin/env python3
# 해주 타이머 음원 묶음 생성 — 일반 벨 2종 + 상황별 종료음 4종
# (반짝 오르골 bell_sparkle.wav 는 기존 파일 유지)
import numpy as np, wave, os

SR = 44100
ATTACK = 0.01

def midi_hz(m): return 440.0 * 2**((m-69)/12.0)

def exp_ramp(t, t0, t1, v0, v1):
    x = np.clip((t - t0) / (t1 - t0), 0.0, 1.0)
    return v0 * (v1 / v0) ** x

def partial_env(t, dur, decay_frac, peak):
    end = dur * decay_frac
    g = np.where(t < ATTACK,
                 exp_ramp(t, 0.0, ATTACK, 0.0001, peak),
                 exp_ramp(t, ATTACK, end, peak, 0.0001))
    return np.where(t > end, 0.0, g)

# partials: [(배수, 음량, 감쇠구간비율)]
def render_note(midi, dur, partials, amp):
    n = int(dur * SR); t = np.arange(n) / SR; f = midi_hz(midi)
    out = np.zeros(n)
    for mult, lvl, frac in partials:
        out += partial_env(t, dur, frac, amp*lvl) * np.sin(2*np.pi*f*mult*t)
    return out

def synth(notes, dur, partials, amp=0.3, repeats=1, gap=0.0):
    span = max(s for _, s in notes) + dur
    phrase_n = int(span * SR) + 1
    phrase = np.zeros(phrase_n)
    for midi, start in notes:
        s = int(start * SR); w = render_note(midi, dur, partials, amp)
        phrase[s:s+len(w)] += w
    total = int((repeats-1)*gap*SR) + phrase_n + 1
    out = np.zeros(total)
    for r in range(repeats):
        s = int(r*gap*SR); out[s:s+phrase_n] += phrase
    fade = int(0.04*SR); out[-fade:] *= np.linspace(1, 0, fade)
    peak = np.max(np.abs(out)) or 1.0
    return out / peak * 0.9

# 음색
MUSIC_BOX = [(1,1.0,1.0),(4,0.25,0.40)]
BELL      = [(1,1.0,1.0),(2,0.5,0.7),(3,0.25,0.5)]
XYLO      = [(1,1.0,0.5),(3,0.5,0.25),(4,0.3,0.20)]
FANFARE   = [(1,1.0,1.0),(2,0.6,0.9),(3,0.3,0.8)]

SOUNDS = {
  # 일반 벨
  "bell_doremi": dict(notes=[(72,0),(76,.18),(79,.36),(84,.54)], dur=1.2, partials=BELL, repeats=2, gap=1.1),
  "bell_xylo":   dict(notes=[(79,0),(81,.14),(84,.28),(86,.42),(84,.56),(81,.70),(79,.84)], dur=.5, partials=XYLO),
  # 상황별 종료음
  "end_brush":   dict(notes=[(84,0),(88,.10),(91,.20),(96,.32),(96,.55)], dur=.9, partials=MUSIC_BOX),
  "end_meal":    dict(notes=[(72,0),(76,.12),(79,.24),(84,.45)], dur=1.1, partials=BELL),
  "end_wash":    dict(notes=[(91,0),(88,.12),(84,.24),(91,.40)], dur=.6, partials=XYLO),
  "end_tidy":    dict(notes=[(72,0),(76,.10),(79,.20),(84,.30),(88,.42),(91,.60)], dur=.9, partials=FANFARE),
}

here = os.path.dirname(__file__)
dst = os.path.join(here, "..", "HaejuTimer", "Resources")
for name, cfg in SOUNDS.items():
    pcm = (synth(**cfg) * 32767).astype(np.int16)
    path = os.path.join(dst, name + ".wav")
    with wave.open(path, "w") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    print(f"{name}.wav  {len(pcm)/SR:.2f}s")
