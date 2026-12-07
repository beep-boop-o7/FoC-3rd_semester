library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_top is
end tb_top;

architecture sim of tb_top is

    signal clk : std_logic := '0';

 

begin

    DUT : entity work.top
    port map(
        clk         => clk
    );

    ----------------------------------------------------------------
    -- 100 MHz clock
    ----------------------------------------------------------------
    clk_process : process
    begin
        while true loop
            clk <= '0';
            wait for 5 ns;

            clk <= '1';
            wait for 5 ns;
        end loop;
    end process;

end sim;