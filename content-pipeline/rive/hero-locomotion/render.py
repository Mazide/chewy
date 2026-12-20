"""Record the same walk that runs in the interactive preview."""

import argparse
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parent
cli = os.getenv("RIVE_CLI") or shutil.which("rive")
if not cli:
    raise SystemExit("Set RIVE_CLI or add rive to PATH.")
parser = argparse.ArgumentParser()
parser.add_argument("--walk", action="store_true", help="Record the ordinary walk")
walk = parser.parse_args().walk
filename = "chewy-motion.mp4" if walk else "chewy-bound.mp4"
timeline = """
import {crossing,endFrame,heading,commandClock} from './travel.mjs';
const gait=Number(process.argv[1]);
let prev={},remaining=0;
const tick=commandClock();
for(let f=0;f<=endFrame(gait);f+=2){
  const pose=crossing(f,gait);
  if(prev.view!==pose.view)remaining=40;
  remaining=Math.max(0,remaining-2);
  const kit=gait===2?0:f<166?0:f<210?1:f<254?2:3;
  const frame={...pose,heading:heading(pose.view,remaining),outfit:kit,hat:[0,2,3,4][kit]};
  for(const line of tick(frame,2))console.log(line);
  console.log('screenshot '+String(f/2).padStart(4,'0')+'.png');
  prev=frame;
}
"""
with tempfile.TemporaryDirectory() as folder:
    commands = subprocess.check_output(
        ["node", "--input-type=module", "-e", timeline, "1" if walk else "2"],
        cwd=root,
        text=True,
    )
    result = subprocess.run(
        [cli, str(root), "--commands", "--scale=0.36"],
        cwd=folder,
        input=commands,
        capture_output=True,
        text=True,
        check=True,
    )
    errors = [line for line in result.stdout.splitlines() if line.startswith("err ")]
    if errors:
        raise RuntimeError(errors[:3])
    subprocess.run(
        [
            "ffmpeg",
            "-loglevel",
            "error",
            "-y",
            "-framerate",
            "30",
            "-i",
            folder + "/%04d.png",
            "-c:v",
            "libx264",
            "-crf",
            "15",
            "-pix_fmt",
            "yuv420p",
            "-movflags",
            "+faststart",
            str(root / "exports" / filename),
        ],
        check=True,
    )
