`timescale 1ns/1ps
// Emit a deterministic transcript from the untouched analog mux and MD+ sample player.
module stock_paths_tb;
    reg clk=0, reset=1, pause=0;
    reg [23:0] rgb=0;
    reg [3:0] mode=0;
    wire ypbpr=mode[0], scaler=mode[1], yc=mode[2], direct=mode[3];
    reg [15:0] wrptr=16'd16;
    wire req;
    reg ready=0;
    wire [15:0] left, right, rdptr;
    wire [17:0] upper;
    wire [5:0] lower;
    wire [28:0] addr;
    sys_top shell(.VGA_R(upper[17:12]),.VGA_G(upper[11:6]),.VGA_B(upper[5:0]),
        .SDIO_CLK(lower[5]),.SDIO_CMD(lower[4]),.SDIO_DAT(lower[3:0]),.VGA_EN(1'b0));
    mdp_audio audio(.clk(clk),.reset(reset),.DDRAM_CLK(),.DDRAM_BUSY(1'b0),.DDRAM_BURSTCNT(),
        .DDRAM_ADDR(addr),.DDRAM_DOUT(64'h2000100020001000),.DDRAM_DOUT_READY(ready),
        .DDRAM_RD(req),.DDRAM_DIN(),.DDRAM_BE(),.DDRAM_WE(),.active(1'b1),
        .buf_wr_ptr(wrptr),.buf_rd_ptr(rdptr),.track_start(1'b0),.stop_request(1'b0),
        .fade_sectors(8'd0),.volume(8'hff),.resume_request(1'b0),.osd_pause(pause),
        .audio_l(left),.audio_r(right));
    always #5 clk=~clk;
    always @(posedge clk) ready<=req;
    integer i, voiced=0;
    initial begin
        force shell.clk_vid=clk; force shell.clk_sys=clk; force shell.clk_hdmi=clk;
        force shell.hdmi_tx_clk=clk; force shell.mcp_en=1; force shell.av_dis=0;
        force shell.VGA_DISABLE=0;force shell.vga_fb=0;
        force shell.vga_scaler=scaler;force shell.yc_en=yc;force shell.ypbpr_en=ypbpr;
        force shell.vga_data_osd=rgb; force shell.hdmi_data_osd=rgb; force shell.hdmi_de_osd=1;
        force shell.yc_o=24'h123456;force shell.direct_video=direct;
        force shell.vga_hs_osd=0;force shell.vga_vs_osd=0;force shell.vga_de_osd=1;
        repeat(4) @(negedge clk);reset=0;
        for(i=0;i<6000;i=i+1) begin
            @(negedge clk);
            rgb={8'(i),8'(i*3),8'(i*7)};mode=i/53;
            pause=i>1800 && i<3200; #1;
            if(i>16) begin
                if({shell.direct_video,shell.yc_en,shell.vga_scaler,shell.ypbpr_en}!==mode) $fatal(1,"stimulus");
                if(^{upper,lower,shell.HDMI_TX_D}===1'bx) $fatal(1,"unknown video pins");
                if(left!=0 || right!=0) begin
                    if(left!=16'd4064 || right!=16'd8128) $fatal(1,"audio sample %h %h",left,right);
                    voiced=voiced+1;
                end
                $display("%04d %h %h %h %h %h %h",i,upper,lower,shell.HDMI_TX_D,left,right,rdptr);
            end
        end
        if(voiced==0 || rdptr!=16) $fatal(1,"MD+ playback");
        $finish;
    end
endmodule
