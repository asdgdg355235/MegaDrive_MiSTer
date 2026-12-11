"""Run the native conditioner/mixer test on Verilator 5.054 or newer."""
import os
import subprocess
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp)
    # The stock Blend.Result is a net assigned inside an always block.
    # Give only this verification copy its IEEE variable port declaration.
    text = (root / "sys/hq2x.sv").read_text()
    assert text.count("output [23:0] Result") == 1
    hq = path / "hq2x.sv"
    hq.write_text(text.replace("output [23:0] Result", "output reg [23:0] Result"))
    subprocess.run([os.getenv("VERILATOR", "verilator"), "--binary", "--timing", "-Wno-fatal",
                    "-DMISTER_COMPONENT_LUT", "--top-module", "md_video_tb", "--Mdir", path / "obj",
                    "tests/md_video_tb.sv", "rtl/video_cond.sv", "rtl/cofi.sv", "sys/video_cleaner.sv",
                    "sys/video_mixer.sv", "sys/video_freezer.sv", "sys/gamma_corr.sv", hq,
                    "sys/scandoubler.v"], cwd=root, check=True)
    subprocess.run([path / "obj/Vmd_video_tb"], check=True)
