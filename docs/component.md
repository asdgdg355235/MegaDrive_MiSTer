# Mega Drive native component correction

The core indexes an MCL3 v1 table with conditioned RGB888. The 107.386350 MHz VDP handoff, H32/H40 timing, border, blend, shadow/highlight & light-gun processing precede the correction. In `MegaDrive.sv`, `video_cond` feeds the existing light-gun RGB selection at `video_mixer`. The native lane taps that pixel at the gamma output register before the curve, then follows the same pixel enables, crop DE, scanline settings & shared OSD bitmap as the ordinary lane. The legacy lane still feeds HDMI, direct video, scaled output & YC.

At native YPbPr output, 17 nodes per axis form eight 36-bit parity banks. All 4,913 words store 12 bits each for Y, Pb & Pr. The corrected NES `component_lut.sv` retains its signed tetrahedral products, last-cell fraction, tie order, rounding, saturation & explicit bank address width. Two clocks serve each bank. The system port writes, the video port reads. Banks 0 through 7 have depths of 729, 648, 648, 576, 648, 576, 576 & 512. Their address widths are 10 bits except for the final bank's 9 bits.

The native encoder has seven registered stages from its input, four more than stock. The shared scanline & OSD paths add three & four registers respectively to both lanes. The 50 MHz PLL reference, fractional multiplier & output divider give a nominal 53.693175 MHz NTSC video clock & 53.203424 MHz PAL clock. The four extra periods correspond to 74.50 ns & 75.18 ns. These are configured frequencies. Physical clock measurements require a board.

## Output and reset

On the A/V Pro DAC, R carries Pr, G carries Y & B carries Pb. Each channel's upper six bits use its VGA pins. SDIO_CLK, SDIO_CMD, SDIO_DAT[3:2] & SDIO_DAT[1:0] supply Y[1], Y[0], Pr[1:0] & Pb[1:0]. The stock SDIO mux retains storage ownership when both MCP presence & card-detect video selection are low. Analog disable releases the pins. VGA_DISABLE blanks the native DAC. The feature introduces no PWM, line buffer or frame buffer.

A valid upload becomes visible on the eligible native route at a field boundary. Two-register synchronizers carry request, acknowledgement & mode feedback across domains. Reset assertion clears the selection while the video clock is stopped. The system waits for the prior selection to drain before granting writes to the single table. Eligible interlaced video stays native because the console inhibits scan doubling during interlace. RGB, HDMI, scaled or framebuffer output, active scan doubling/HQ2x & YC use their legacy routes.

The inherited wrapper emitted unknown DAC bytes before its legacy pipeline filled. It also retained the previous encoding in its four-word delay when switching between RGB & YPbPr. The port tracks first valid display data & timing separately and tags the delayed encoding. The DAC holds neutral component black (Pr/Y/Pb 128/0/128) or RGB black until it has valid data in the current encoding. Valid sync pulses during the first blank traverse the normal delay. A CRT observation is required to identify the cause of a particular visible flash.

## Subsequent Quartus builds

The stock comparison starts at `1b3f21f4dc958a3e133c40e1828ba531b87a56f9`. Prepare three clean worktrees before starting any build. Set FEATURE to the exact feature revision under review.

```sh
git worktree add --detach ../md-stock-build 1b3f21f4dc958a3e133c40e1828ba531b87a56f9
git worktree add --detach ../md-off-build "$FEATURE"
git worktree add --detach ../md-on-build "$FEATURE"
sed -i '/^set_global_assignment -name VERILOG_MACRO "MISTER_COMPONENT_LUT=1"/d' ../md-off-build/MegaDrive.qsf
git -C ../md-off-build diff -- MegaDrive.qsf
```

Use the same Quartus 17.0 series build, processor setting, device 5CSEBA6U23I7, fitter seed 1, constraints & stock HDMI settings. The stock QSF requests aggressive performance, RBF generation & `output_files`. `sys/sys.qip` includes the LUT modules & the Q17 PLL QIP. `files.qip` registers hps_ext & MegaDrive.sdc. The feature-disabled preprocessor removes the correction instances. The decoder repair applies in both configurations. The delivered source leaves all SDC files unchanged.

For the separately authorized compilation, complete stock, off & on sequentially. Run the following in each tree. Preserve every attempt's output before the next one. The checked-in TimeQuest reporter selects each available operating condition explicitly, including when the project's default timing summary uses fewer corners.

```sh
set -o pipefail
quartus_sh --flow compile MegaDrive 2>&1 | tee compile.log
quartus_sta -t ../md-on-build/tests/local_reports.tcl 2>&1 | tee report-collection.log
python3 ../md-on-build/tests/archive_reports.py . "../$(basename "$PWD")-reports.tar.gz"
```

Freeze all project assignments before the build. Record child-process exit, measured setup/hold, TNS, unconstrained paths, CDC, bank address pins & physical memory modes. Review the six extra SDIO DAC signals independently of existing VGA pin constraints. Fit, timing closure, actual area & RBF generation are **PENDING QUARTUS VALIDATION**.

## Installation and physical checks

After a validated feature-on RBF is available, place it under `/media/fat/_Console/MegaDrive-component-on.rbf`. Keep `/media/fat/MiSTer` & `/media/fat/MiSTer_groovy`. Install the alternate ARM file as `/media/fat/MiSTer_component`. Copy the calibrated IO8 profile to `/media/fat/gamma/Toshiba36A42-IO8.mcl` and select it under Video Processing. The default per-core settings file is `/media/fat/config/MegaDrive_component.cfg`. A name override changes the prefix. The six-bit monitor3 fixture exercises the protocol and arithmetic. Select the profile fitted for the attached eight-bit DAC & display for calibration.

```ini
[MegaDrive]
main=MiSTer_component
vga_mode=ypbpr
vga_scaler=0
forced_scandoubler=0
```

1. Use native output with Scandoubler Fx at None. Verify lower DAC bits with single-code steps on all three channels, neutral chroma & black blanking. Compare LUT on/off & file changes on a stable pattern.
2. Cold boot, reset, switch cores & repeat RGB/YPbPr mode changes. Observe the CRT & capture the first active lines, sync widths & blanking on a scope.
3. Exercise H32/H40 borders, blend, shadow/highlight, light-gun target, NTSC/PAL & interlaced fields. Check cadence & sync-on-green on the actual connection.
4. Switch to HDMI, direct HDMI, scaled analog, RGB, composite, S-video & scan doubling/HQ2x. Check the saved gamma curve & hardware status on each eligible or bypassed path. Check SD-card operation in storage mode.
5. Play a Mega CD title & an MD+ track. Exercise play, stop, fade, resume, pause & volume while changing LUT files. Switch between Mega Drive & component-enabled NES, reload each core & check its selected filename and state.
6. Restore the stock RBF & remove the per-core `main=` override to return to the stock executable.

## Reference basis for another core

Use NES_MiSTer `b26df205486c9762df489f6af1be499276447179` for `component_lut`, `component_upload`, the raw gamma lane & the shared OSD. Template_MiSTer `9cb892cbfb3567abb060f105cc8849d0a593d1e4` documents the native status bits. The numerical reference & monitor3 fixture come from Misterfpga-ICC-profile-converter `da95c45992dc3e0f54cd56b89460b368515d5146`.

For another console, trace its final conditioned pixel, gamma, CE, blanking, overlays & output mux. Audit all extension decoders for the complete 98-word DATA transaction. Connect the unchanged LUT at the native analog fork, preserve other routes, then rerun numeric, framing, CDC, physical-pin & feature-off regressions. The reusable Main loader needs no console-specific interpolation.
