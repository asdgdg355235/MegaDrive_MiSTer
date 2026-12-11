`timescale 1ns/1ps
// Exercise the native clock domain from the held VDP sample to the mixer outputs.
module md_video_tb;
    reg clk=0, hclk=0, hs=1, vs=1, hde=0, vde=0, field_bit=0;
    reg pal=0, h40=0, doubled=0, hq=0, interlaced=0, gun=0;
    reg [23:0] sample=0;
    wire [23:0] conditioned, mixed, raw;
    wire ce, field_out, ilace, hsync, vsync, hblank, vblank, native, display;
    wire [21:0] gamma_bus;
    assign gamma_bus[20:0]={clk,20'd0};
    video_cond conditioner(.clk(clk),.vdp_hclk1(hclk),.vdp_de_h(hde),.vdp_de_v(vde),
        .vdp_intfield(field_bit),.vdp_m2(1'b1),.vdp_m5(1'b1),.vdp_rs1(h40),
        .r_in(sample[23:16]),.g_in(sample[15:8]),.b_in(sample[7:0]),.hs_in(hs),.vs_in(vs),
        .pal(pal),.border_en(pal),.h40corr(h40),.blender(h40),.arx(),.ary(),.ce_pix(ce),
        .interlace(ilace),.f1(field_out),.r_out(conditioned[23:16]),.g_out(conditioned[15:8]),
        .b_out(conditioned[7:0]),.hs_out(hsync),.vs_out(vsync),.hbl_out(hblank),.vbl_out(vblank));
    wire [23:0] overlay = gun ? 24'hff00ff : conditioned;
    video_mixer #(.LINE_LENGTH(400),.GAMMA(1)) mixer(.CLK_VIDEO(clk),.CE_PIXEL(),.ce_pix(ce),
        .scandoubler(!ilace && doubled),.hq2x(hq),.gamma_bus(gamma_bus),
        .R(overlay[23:16]),.G(overlay[15:8]),.B(overlay[7:0]),.HSync(hsync),.VSync(vsync),
        .HBlank(hblank),.VBlank(vblank),.HDMI_FREEZE(1'b0),.freeze_sync(),
        .VGA_R(mixed[23:16]),.VGA_G(mixed[15:8]),.VGA_B(mixed[7:0]),.VGA_HS(),.VGA_VS(),
        .VGA_DE(display),.COMPONENT_RGB(raw),.COMPONENT_NATIVE(native));
    integer mode, fieldnum, line, x, period, lines, active, alternate, target, seen_native;
    initial begin
        for(mode=0;mode<8;mode=mode+1) begin
            pal=mode[0];h40=mode[1];interlaced=mode[2];
            lines=pal ? 313 : 262;
            period=h40 ? 8 : 10;
            active=0;alternate=0;target=0;seen_native=0;
            for(fieldnum=0;fieldnum<3;fieldnum=fieldnum+1) begin
                field_bit=interlaced && fieldnum[0];
                for(line=0;line<lines;line=line+1) begin
                    doubled=(line>=100 && line<112); hq=(line>=106 && line<112);
                    for(x=0;x<3420;x=x+1) begin
                        hclk=(x%period)<period/2;
                        hs=x>=252;
                        vs=(line>=3);
                        if(field_bit && line==2) vs=(x>=1710);
                        vde=(line>=20 && line<260);
                        hde=vde && x>=600 && x<3160;
                        gun=(line==80 && x>1200 && x<1400);
                        sample={8'(line),8'(x/period),8'(line+x/period)};
                        #1;clk=1;#1;clk=0;
                        if(fieldnum==2 && x>600 && x<3150 && line>60 && line<200) begin
                            if(display) active=active+1;
                            if(native && display && raw!==mixed) $fatal(1,"raw gamma bypass alignment");
                            if(line==80 && raw==24'hff00ff) target=target+1;
                            if(line==103 && !native) alternate=alternate+1;
                            if(line==103 && native) seen_native=seen_native+1;
                        end
                    end
                end
            end
            if(active==0 || target==0 || (interlaced ? seen_native==0 || alternate!=0 : alternate==0 || seen_native!=0))
                $fatal(1,"mode %d active %d overlay %d doubled %d native %d",mode,active,target,alternate,seen_native);
            $display("PASS PAL=%0d H40=%0d interlace=%0d active=%0d overlay=%0d",pal,h40,interlaced,active,target);
        end
        $finish;
    end
endmodule
