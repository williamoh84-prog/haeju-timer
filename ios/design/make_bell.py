#!/usr/bin/env python3
# '반짝 오르골' 알람 벨 생성 — 웹 미리듣기와 같은 사양
#   사인파 + 4배 배음(음량 25%, 음 길이의 40%에서 감쇠)
#   음(MIDI, 시작초): 84@0.0 88@0.2 91@0.4 96@0.6 91@0.9 93@1.1 96@1.3
#   각 음 1.1초, 10ms 어택 후 지수 감쇠, 음량 0.3
#   이 구절을 1.8초 간격으로 2번 반복
import numpy as np, wave, struct, sys

SR = 44100
NOTE_DUR = 1.1
ATTACK = 0.01
PEAK = 0.3
HARM_LEVEL = 0.25          # 4배 배음 상대 음량
HARM_FRAC = 0.40           # 배음은 음 길이의 40%에서 감쇠 완료
PHRASE_GAP = 1.8
REPEATS = 2
NOTES = [(84,0.0),(88,0.2),(91,0.4),(96,0.6),(91,0.9),(93,1.1),(96,1.3)]

def midi_hz(m): return 440.0 * 2**((m-69)/12.0)

def exp_ramp(t, t0, t1, v0, v1):
    # WebAudio exponentialRamp 과 동일: v0*(v1/v0)^((t-t0)/(t1-t0))
    x = np.clip((t - t0) / (t1 - t0), 0.0, 1.0)
    return v0 * (v1 / v0) ** x

def env(t, decay_end, peak):
    # 0~ATTACK 지수 상승 → decay_end 까지 지수 감쇠
    g = np.where(t < ATTACK,
                 exp_ramp(t, 0.0, ATTACK, 0.0001, peak),
                 exp_ramp(t, ATTACK, decay_end, peak, 0.0001))
    g = np.where(t > decay_end, 0.0, g)
    return g

def render_note(midi):
    n = int(NOTE_DUR * SR)
    t = np.arange(n) / SR
    f = midi_hz(midi)
    fund = env(t, NOTE_DUR, PEAK) * np.sin(2*np.pi*f*t)
    harm = env(t, NOTE_DUR*HARM_FRAC, PEAK*HARM_LEVEL) * np.sin(2*np.pi*4*f*t)
    return fund + harm

def render_phrase():
    end = max(s for _, s in NOTES) + NOTE_DUR
    buf = np.zeros(int(end * SR) + 1)
    for midi, start in NOTES:
        s = int(start * SR)
        w = render_note(midi)
        buf[s:s+len(w)] += w
    return buf

phrase = render_phrase()
total = int(((REPEATS-1)*PHRASE_GAP) * SR) + len(phrase) + 1
out = np.zeros(total)
for r in range(REPEATS):
    s = int(r * PHRASE_GAP * SR)
    out[s:s+len(phrase)] += phrase

# 끝단 클릭 방지 50ms 페이드아웃
fade = int(0.05 * SR)
out[-fade:] *= np.linspace(1, 0, fade)

peak = np.max(np.abs(out))
out = out / peak * 0.9          # 클리핑 방지 정규화
pcm = (out * 32767).astype(np.int16)

path = sys.argv[1]
with wave.open(path, "w") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(pcm.tobytes())
print(f"wrote {path}  len={len(out)/SR:.2f}s  samples={len(out)}")
