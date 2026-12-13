from runpy import run_path
from tempfile import TemporaryDirectory
from pathlib import Path
g=run_path('n1x-auto-brightness')
s=g['main'].__globals__
with TemporaryDirectory() as t:
 d=Path(t)
 p=d/'brightness'
 p.write_text('32')
 s.update(STATE_DIR=t, AUTO=str(d/'auto'), OFFSET=str(d/'offset'), BL=t, find_als=lambda:t,read_lux=lambda a:sample,lid_closed=lambda:lid)
 tick=0
 def advance(seconds):
  global sample,lid,tick
  if seconds < 1:return
  tick+=1
  sample=40;lid=False
  if tick==1:return
  if tick==2:
   assert p.read_text()=='32'
   p.write_text('25')
  if tick==3:assert p.read_text()=='25'
  if tick>=3:sample=1000
  if tick>=4:
   assert p.read_text()=='30'
   lid=True
  if tick==5:
   (d/'auto').write_text('0');lid=False
  if tick==6:raise StopIteration
 s['time'].sleep=advance
 try:s['main']()
 except StopIteration:pass
 print('PASS current level preserved, manual level accepted, lux response bounded, lid and off respected')
