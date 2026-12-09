
----------------------------------------------------------------------------------
-- Design Name: ADC_Mux_Controller
-- Module Name: ADC_Mux_Controller
--
-- Description:
-- Controls an external analog multiplexer connected to XADC VAUX4.
-- Sequentially samples three phase-current signals.
--
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_BIT.ALL;

entity ADC_Mux_Controller is

    generic (

        -- Number of FPGA clock cycles to wait after changing mux channel.
        SETTLE_CYCLES : positive := 13; -- 12mHz / 13 = ~923kHz

        -- ADC zero-current offset.
        -- 2048 assumes a 12-bit ADC with a midpoint-biased sensor.
        ADC_ZERO_CODE : integer := 2048;

        --For our mux smd 
        
        MUX_SEL_WIDTH : positive := 2;

        -- Multiplexer selection codes.
        MUX_A_SEL : bit_vector(1 downto 0) := "00";
        MUX_B_SEL : bit_vector(1 downto 0) := "01";
        MUX_C_SEL : bit_vector(1 downto 0) := "10"
    );

    port (
        clk   : in std_ulogic;
        reset : in bit;

        -- ADC input
        adc_data  : in bit_vector(11 downto 0);
        adc_valid : in bit;

        -- External multiplexer selection
        mux_sel : out bit_vector(1 downto 0);
        mux_en_n : out bit;
        
        -- Measured phase currents
        ia_mux : out signed(11 downto 0);
        ib_mux : out signed(11 downto 0);
        ic_mux : out signed(11 downto 0);

        -- Pulses after all three currents have been collected
        current_valid : out bit
    );

end entity;


architecture rtl of ADC_Mux_Controller is

    type state_type is (
        SELECT_A,
        WAIT_A,
        SELECT_B,
        WAIT_B,
        SELECT_C,
        WAIT_C
    );

    signal state : state_type := SELECT_A;

    signal settle_counter : integer range 0 to SETTLE_CYCLES - 1 := 0;

    signal mux_sel_reg : bit_vector(1 downto 0) := MUX_A_SEL;
    signal mux_en_n_reg : bit := '1'; -- Keep mux disabled during reset

    signal ia_reg : signed(11 downto 0) := (others => '0');
    signal ib_reg : signed(11 downto 0) := (others => '0');
    signal ic_reg : signed(11 downto 0) := (others => '0');

    signal current_valid_reg : bit := '0';

    --------------------------------------------------------------------------
    -- Convert 12-bit unsigned ADC result into signed current representation.
    --
    -- Assumes zero current corresponds to ADC_ZERO_CODE.
    --------------------------------------------------------------------------

    function adc_to_signed (
        value : bit_vector(11 downto 0)
    ) return signed is

        variable converted : integer;

    begin

        converted := to_integer(unsigned(value)) - ADC_ZERO_CODE;

        return to_signed(converted, 12);

    end function;

begin

    process(clk)
    begin

        if rising_edge(clk) then

            current_valid_reg <= '0';

            if reset = '1' then

                state <= SELECT_A;
                settle_counter <= 0;
                mux_en_n_reg <= '1';

                mux_sel_reg <= MUX_A_SEL;

                ia_reg <= (others => '0');
                ib_reg <= (others => '0');
                ic_reg <= (others => '0');

            else
                mux_en_n_reg <= '0';
                
                case state is

                    ----------------------------------------------------------
                    -- PHASE A
                    ----------------------------------------------------------

                    when SELECT_A =>

                        mux_sel_reg <= MUX_A_SEL;
                        settle_counter <= 0;

                        state <= WAIT_A;


                    when WAIT_A =>

                        if settle_counter < SETTLE_CYCLES - 1 then

                            settle_counter <= settle_counter + 1;

                        else

                            if adc_valid = '1' then

                                ia_reg <= adc_to_signed(adc_data);

                                settle_counter <= 0;
                                state <= SELECT_B;

                            end if;

                        end if;


                    ----------------------------------------------------------
                    -- PHASE B
                    ----------------------------------------------------------

                    when SELECT_B =>

                        mux_sel_reg <= MUX_B_SEL;
                        settle_counter <= 0;

                        state <= WAIT_B;


                    when WAIT_B =>

                        if settle_counter < SETTLE_CYCLES - 1 then

                            settle_counter <= settle_counter + 1;

                        else

                            if adc_valid = '1' then

                                ib_reg <= adc_to_signed(adc_data);

                                settle_counter <= 0;
                                state <= SELECT_C;

                            end if;

                        end if;


                    ----------------------------------------------------------
                    -- PHASE C
                    ----------------------------------------------------------

                    when SELECT_C =>

                        mux_sel_reg <= MUX_C_SEL;
                        settle_counter <= 0;

                        state <= WAIT_C;


                    when WAIT_C =>

                        if settle_counter < SETTLE_CYCLES - 1 then

                            settle_counter <= settle_counter + 1;

                        else

                            if adc_valid = '1' then

                                ic_reg <= adc_to_signed(adc_data);

                                current_valid_reg <= '1';

                                settle_counter <= 0;
                                state <= SELECT_A;

                            end if;

                        end if;

                end case;

            end if;

        end if;

    end process;

    mux_sel <= mux_sel_reg;

    ia_mux <= ia_reg;
    ib_mux <= ib_reg;
    ic_mux <= ic_reg;

    current_valid <= current_valid_reg;
    
    mux_en_n <= mux_en_n_reg;

end architecture;
