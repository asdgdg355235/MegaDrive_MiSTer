library ieee;
use ieee.std_logic_1164.all;
use std.env.all;
entity audio_ce_tb is end;
architecture test of audio_ce_tb is
    signal clk : std_logic := '0';
    signal rst : std_logic := '0';
    signal ce : std_logic;
begin
    clk <= not clk after 5 ns;
    gen : entity work.CEGen port map(clk,rst,53693175,7056000,ce);
    process
        variable pulses : integer := 0;
    begin
        wait for 12 ns;
        assert ce='0' severity failure;
        rst <= '1';
        for i in 1 to 10000 loop
            wait until falling_edge(clk);
            wait for 1 ns;
            if ce='1' then pulses := pulses+1; end if;
        end loop;
        assert pulses=1314 severity failure;
        report "PASS 1314 audio filter enables in 10000 cycles";
        stop;
        wait;
    end process;
end;
