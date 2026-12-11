`timescale 1ns/1ps
module mdplus_tb;
    reg clk=0, reset=1, enable=0, strobe=0, play=0;
    reg [15:0] din=0;
    wire [35:0] bus;
    assign bus[35:33]={1'b0, enable, strobe};
    assign bus[31:16]=din;
    wire playing, active;
    wire [7:0] track;
    wire [15:0] ptr;
    hps_ext dut(clk,reset,bus,play,8'h42,1'b1,1'b0,8'd0,1'b0,8'h55,1'b0,
                playing,track,16'hbabe,ptr,active);
    always #5 clk=~clk;
    task word(input [15:0] value);
        begin @(negedge clk); enable=1; din=value; strobe=1;
              @(negedge clk); strobe=0; repeat(2) @(negedge clk); end
    endtask
    task finish_tx;
        begin enable=0; @(negedge clk); end
    endtask
    integer i, j, length, overrides=0, preserved=0;
    reg [15:0] marker [0:3];
    reg [15:0] words [0:14738];
    integer start_node [0:3];
    reg [2047:0] image;
    task check_idle;
        if (bus[32] !== 0 || {playing,active,track,ptr} !== {2'b11,8'h25,16'habcd}
            || dut.pending_play !== 1) overrides=overrides+1;
    endtask
    initial begin
        marker[0]='h0661;marker[1]='h0762;marker[2]='h0560;marker[3]='h0760;
        start_node[0]=192;start_node[1]=1376;start_node[2]=1568;start_node[3]=2080;
        repeat(3) @(negedge clk); reset=0; @(negedge clk);
        word('h61);word('h2501);finish_tx();
        word('h62); if(bus[15:0]!==16'hbabe) $fatal;word('habcd);finish_tx();
        play=1; @(negedge clk);play=0;
        for(j=0;j<4;j=j+1) begin
            word('h70);word(start_node[j]);
            for(i=2;i<98;i=i+1) begin
                word(i==(j==1 ? 32 : j==3 ? 96 : 80) ? marker[j] : 16'h0801);
                check_idle();
            end
            $display("chunk %0d marker %h errors so far %0d ptr=%h track=%h pending=%b",start_node[j],marker[j],overrides,ptr,track,dut.pending_play);
            finish_tx();
        end
        if ($value$plusargs("image=%s",image)) begin
            $readmemh(image, words);
            for(j=0;j<4913;j=j+32) begin
                word('h70);word(j);
                for(i=0;i<96 && 3*j+i<14739;i=i+1) begin word(words[3*j+i]);check_idle(); end
                finish_tx();
                word('h60); if(bus[15:0]!==16'h4211) overrides=overrides+1;
                word(0); if(bus[15:0]!==16'h00ff) overrides=overrides+1; finish_tx();
            end
        end
        for(length=14;length<=34;length=length+1) begin
            word('h70); for(i=1;i<length;i=i+1) begin word('h62);check_idle();end finish_tx();
        end
        word('h0762);check_idle();word(0);check_idle();finish_tx();
        word('h60); if(bus[32]!==1 || bus[15:0]!==16'h4211) overrides=overrides+1; finish_tx();
        word('h70);reset=1;@(negedge clk); reset=0;
        word('h62);word('hbeef); if(ptr!==0 || bus[32]!==0) overrides=overrides+1; finish_tx();
        word('h61);word('h4601);finish_tx();
        if(!playing || !active || track!==8'h46) $fatal;
        if(overrides) $fatal(1,"%0d invalid claims or MD+ state changes",overrides);
        $display("PASS MD+ transaction isolation and valid STATUS/ACK/AUDIO");$finish;
    end
endmodule
