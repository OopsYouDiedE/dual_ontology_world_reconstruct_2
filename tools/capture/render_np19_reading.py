"""Render the four NP-19 sheets in order. Run from the repository root with FFmpeg."""
import array
import json
import math
import random
import re
import subprocess
import tempfile
import wave
from pathlib import Path

root = Path("assets/newspaper/proofs")
issue = next(r for r in json.loads((root / "index.json").read_text(encoding="utf8")) if r["id"]=="NP-19")
sheets = [issue, *issue["continuations"]]
digits = "〇一二三四五六七八九"
groups = re.findall(f"[{digits}]{{4}}",issue["reading"].split("所發僅四字。")[1].split("艇上")[0])
codes = ["".join(str(digits.index(c)) for c in g) for g in groups]
assert len(sheets)==4 and codes==["0132","1170","0013","3954"]
signals = ["-----",".----","..---","...--","....-",".....","-....","--...","---..","----."]
rate, unit = 48000, 2600
audio = array.array("h",[0])*(24*rate)
rng = random.Random(192)
for i,code in enumerate(codes):
    # One character on each leaf. Leave the turn clear of the last dash.
    pattern = " ".join(signals[int(c)] for c in code)
    length = sum(1 if c=="." else 3 if c=="-" else 2 for c in pattern)+19
    pos = i*6*rate+(6*rate-length*unit)//2
    for c in pattern:
        if c==" ":
            pos+=2*unit
            continue
        n=unit if c=="." else 3*unit
        for t in range(n):
            phase=2*math.pi*660*t/rate
            envelope=min(1,t/240,(n-t)/240)
            audio[pos+t]=int(6800*envelope*(math.sin(phase)+.04*math.sin(2*phase)))
        pos+=n+unit
    if i:
        # Short filtered noise bursts for the lift, sweep and settling of paper.
        slow=fast=0
        for j in range(int(rate*.64)):
            t=j/rate
            x=rng.uniform(-1,1)
            slow+=.07*(x-slow)
            fast+=.64*(x-fast)
            gain=sum(a*math.exp(-((t-b)/w)**2) for a,b,w in [(1000,.08,.035),(2400,.29,.115),(1700,.46,.023),(560,.52,.04)])
            audio[i*6*rate-14400+j]=int(gain*(fast-slow)*(1+.22*math.sin(t*106)))
with tempfile.TemporaryDirectory() as folder:
    sound=Path(folder)/"wire.wav"
    with wave.open(str(sound),"wb") as out:
        out.setparams((1,2,rate,0,"NONE","NONE"))
        out.writeframes(audio.tobytes())
    args=["ffmpeg","-v","error","-y"]
    filters=[]
    for i,sheet in enumerate(sheets):
        args+=["-i",str(root / sheet["file"])]
        filters.append(f"[{i}:v]scale=1440:2084:flags=lanczos,setsar=1,format=yuv444p,loop=loop=192:size=1:start=0,settb=1/30,setpts=N[p{i}]")
    for i in range(1,4):
        prior="p0" if i==1 else f"turn{i-1}"
        filters.append(f"[{prior}][p{i}]xfade=transition=slideright:duration=0.4:offset={6*i-.2}[turn{i}]")
    filters.append("[turn3]trim=duration=24,fps=30,format=yuv420p[video]")
    subprocess.run(args+["-i",str(sound),"-filter_complex",";".join(filters),"-map","[video]","-map","4:a","-t","24","-c:v","libx264","-preset","veryfast","-crf","15","-c:a","aac","-b:a","160k","-movflags","+faststart","docs/trailer/NP19_reading.mp4"],check=True)
