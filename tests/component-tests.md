# Independent validation

Run from the MegaDrive_MiSTer feature checkout. Set MAIN to the component-enabled Main_MiSTer checkout, CONVERTER to the pinned ICC converter, STOCK to a clean Mega Drive baseline & PROFILE to the additional MCL fixture. Use absolute paths. Put Icarus, vvp, Verilator, Yosys, ABC, GHDL, SymbiYosys & a C++ compiler on PATH. Python dependencies include the converter's numerical dependencies, cocotb & pyslang.

```sh
mkdir -p /tmp/md-validation
OUT=/tmp/md-validation
python3 tests/stock_equivalence.py
python3 tests/stock_waveforms.py "$STOCK"
python3 tests/compare_elaboration.py "$STOCK" "$OUT/slang"
python3 tests/run_component.py "$CONVERTER" "$MAIN" --profile "$PROFILE"
PYTHONPATH="$PWD/tests" python3 tests/run_banks.py
python3 tests/run_md_video.py
PYTHONPATH="$CONVERTER" python3 "$CONVERTER/tests/component_exhaustive.py" "$PROFILE"

iverilog -g2012 -s component_startup_tb -o "$OUT/startup" sys/component_{video,lut}.sv sys/vga_out.sv tests/component_startup_tb.sv
vvp "$OUT/startup"
python3 -c 'import struct,sys; print("\n".join(f"{x:04x}" for x, in struct.iter_unpack("<H",open(sys.argv[1],"rb").read()[16:])))' "$PROFILE" >"$OUT/profile.hex"
iverilog -g2012 -s mdplus_tb -o "$OUT/mdplus" hps_ext.sv tests/mdplus_tb.sv
vvp "$OUT/mdplus" "+image=$OUT/profile.hex"
sby -f -d "$OUT/decoder-proof" tests/mdplus.sby
sby -f -d "$OUT/upload-proof" tests/upload.sby

verilator --cc --exe --build -Wno-fatal --top-module component_lut --Mdir "$OUT/lut" sys/component_lut.sv "$PWD/tests/exhaustive_lut.cpp"
"$OUT/lut/Vcomponent_lut" "$PROFILE"
"$OUT/lut/Vcomponent_lut" "$CONVERTER/docs/component17/monitor3.mcl"
yosys -s tests/resource.ys -b json -o "$OUT/primitive.json"
yosys -p "read_verilog -sv sys/component_lut.sv; hierarchy -top component_lut; proc; opt; memory_dff; memory_collect; write_json $OUT/inferred.json"
python3 tests/verify_resource.py "$OUT/primitive.json" "$OUT/inferred.json"
ghdl -a --std=08 --workdir="$OUT" rtl/CEGen.vhd tests/audio_ce_tb.vhd
ghdl -r --std=08 --workdir="$OUT" audio_ce_tb
```

The raster test accepts a VERILATOR executable override. Version 5.054 parses the upstream unpacked-array initializers. The verification copy changes the variable declaration of `Blend.Result` in the stock HQ2x source so Verilator accepts its procedural assignment. Each core test with `-i` supplies actual affected modules and external signals for unspecified hardware. The shell test drives tagged console, PLL-clock, scaler, HDMI & YC inputs. It runs the real uploader, parity RAM model, scanlines, OSD, interpolator, encoder, DAC & SDIO mux. The separate raster test runs the real video conditioner, cleaner, blender, mixer, gamma, HQ2x & scan doubler with synthetic VDP timing. The audio test uses the actual MD+ sample player with a synthetic DDR responder. GHDL covers the VHDL clock-enable generator used by the audio filter.

The full-source slang comparison checks whether the port adds diagnostics. All three configurations inherit procedural-net diagnostics, among others. Mixed-language console execution, FPGA placement/routing, analog voltages & CRT observations require their separate validation stages.
