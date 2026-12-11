module mdplus_formal(input clk, input reset, input enable, input strobe, input [15:0] data);
    wire [35:0] bus;
    assign bus[35:33]={1'b0,enable,strobe};
    assign bus[31:16]=data;
    wire playing, active;
    wire [7:0] track;
    wire [15:0] ptr;
    hps_ext decoder(clk,reset,bus,1'b0,8'd0,1'b0,1'b0,8'd0,1'b0,8'd0,1'b0,
                    playing,track,16'd0,ptr,active);
    reg past_valid=0, header=0, rejected=0, last_strobe=0;
    always @(posedge clk) begin
        if (!past_valid) assume(reset);
        past_valid <= 1;
        last_strobe <= strobe;
        if (reset || !enable) begin
            header <= !enable;
            rejected <= reset && enable;
        end else if (header && strobe && !last_strobe) begin
            header <= 0;
            rejected <= data<16'h0060 || data>16'h0062;
        end
        if(past_valid && rejected) assert(!bus[32]);
        if(past_valid && $past(rejected && !reset))
            assert($stable({ptr,track,playing,active}));
    end
endmodule
