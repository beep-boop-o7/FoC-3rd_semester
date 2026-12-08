    ----------------------------------------------------------------------------------
    -- Design Name: FPGA-based FOC Controller
    -- Module Name: MAIN_TOP
    --
    -- Description:
    -- Main integration top for the FPGA-based FOC feedback system.
    --
    -- Connects:
    --   1. ADC_Feedback_Top
    --   2. HFI_Top
    --   3. Top_system_for_feedback_system (Adaptive STA-SMO)
    --   4. Hybrid_Observer
    --
    -- The FOC controller and existing PDM are not instantiated yet.
    --
    ----------------------------------------------------------------------------------
    
    library IEEE;
    use IEEE.STD_LOGIC_1164.ALL;
    use IEEE.NUMERIC_STD.ALL;
    
    entity MAIN_TOP is
        port (
            clk : in std_logic;
            reset : in std_logic;
    
            -- ADC interface pins
            xa_p : in std_logic_vector(0 downto 0);
            xa_n : in std_logic_vector(0 downto 0);
    
            mux_sel : out std_logic_vector(1 downto 0);
            
            --comms
            
            uart_rx_pin : in std_logic;
            uart_tx_pin : out std_logic;
            
            -- PDM
            pdm_a : out std_logic;
            pdm_b : out std_logic;
            pdm_c : out std_logic
            
            
        );
    end MAIN_TOP;
    
    
    architecture Structural of MAIN_TOP is
    
    
        -- RESET
    
        signal reset_pipe : std_logic_vector(1 downto 0) := "11";
        signal internal_reset : std_logic;
    
     
        -- ADC FEEDBACK
    
        signal current_valid : std_logic;
    
        -- FEEDABCK TOP
        
        signal feedbackTop_to_mainTop_a : signed(15 downto 0);
        signal feedbackTop_to_mainTop_b : signed(15 downto 0);
        
        -- HFI
      
    
        signal vd_ref_hfi : signed(15 downto 0);
    
        signal theta_hfi : unsigned(7 downto 0);
        signal omega_hfi : signed(31 downto 0);
    
        signal hfi_valid : std_logic;
    
    
        -- ADAPTIVE STA-SMO
     
    
        signal theta_smo : unsigned(7 downto 0);
        signal omega_smo : signed(31 downto 0);
    
        signal smo_valid : std_logic;
    
        signal id_feedback : signed(15 downto 0);
        signal iq_feedback : signed(15 downto 0);
    
        signal alpha_error : std_logic_vector(15 downto 0);
        signal beta_error  : std_logic_vector(15 downto 0);
    
        signal error_valid : std_logic;
    
      
        -- HYBRID OBSERVER
    
    
        signal theta_hybrid : unsigned(7 downto 0);
        signal omega_hybrid : signed(31 downto 0);
    
        signal hybrid_valid : std_logic;
    
    
        -- REST OF FOC (TOP.VHD)
    
        signal ea : signed(11 downto 0);
        signal eb : signed(11 downto 0);
        signal ec : signed(11 downto 0);
        
        signal ea_16 : signed(15 downto 0);
        signal eb_16 : signed(15 downto 0);
        signal ec_16 : signed(15 downto 0);
        
        signal va : std_logic_vector(11 downto 0);
        signal vb : std_logic_vector(11 downto 0);
        signal vc : std_logic_vector(11 downto 0);
        signal theta_foc_in : std_logic_vector(15 downto 0);
        
        
    
    
        -- INTERNAL INTERFACE
    
    
        -- Placeholder until the complete FOC controller is connected.
        signal vd_ref_placeholder : signed(15 downto 0) := (others => '0');
        
        signal theta_hybrid_temp : unsigned(15 downto 0);
        signal theta_smo_temp : unsigned (15 downto 0);
        signal omega_hybrid_temp : signed (15 downto 0);
        
        --brigde
        signal ialpha : signed(15 downto 0);
        signal ibeta  : signed(15 downto 0);
        signal ialpha_bridge : signed(19 downto 0);
        signal ibeta_bridge  : signed(19 downto 0);
        signal valpha_bridge : signed(15 downto 0);
        signal vbeta_bridge  : signed(15 downto 0);
        
        --comms
        signal speed_ref : signed(15 downto 0);
        signal Kp : signed(15 downto 0);
        signal Ki : signed(15 downto 0);
        signal dummy_1 : std_logic;
        signal dummy_2 : std_logic;
        signal dummy_3 : std_logic;
        
        --
        -- Angle and speed selected by Hybrid Observer
           signal theta_selected : unsigned(15 downto 0);
           signal omega_selected : signed(31 downto 16);
    
           signal observer_valid : std_logic;
    
            -- Debug outputs
           signal theta_hfi_debug : unsigned(15 downto 8);
           signal theta_smo_debug : unsigned(15 downto 8);  
    
          signal  hfi_valid_debug : std_logic;
           signal smo_valid_debug : std_logic;
                      signal pot_ref : std_logic;
                      
                      signal sample_enable_smo : std_logic := '0';
signal div4_counter      : unsigned(1 downto 0) := (others => '0');
        
    signal angle_valid_dummy : std_logic;
    
    begin
    
         -- RESET SYNCHRONIZER
    
    
        process(clk)
        begin
            if rising_edge(clk) then
                reset_pipe <= reset_pipe(0) & reset;
                
                sample_enable_smo <= '0';

        if div4_counter = 3 then
            div4_counter <= (others => '0');
            sample_enable_smo <= '1';
        else
            div4_counter <= div4_counter + 1;
        end if;
                
            end if;
        end process;
    
        internal_reset <= reset_pipe(1);
    
    ea_16 <= shift_left(resize(ea, 16),8);
    eb_16 <= shift_left(resize(eb, 16),8);
    ec_16 <= shift_left(resize(ec, 16),8);
    
        -- ADC FEEDBACK TOP
    
    
        U_ADC_FEEDBACK : entity work.ADC_Feedback_Top
    
            port map (
                sysclk        => clk,
                btn0          => internal_reset,
    
                xa_p          => xa_p,
                xa_n          => xa_n,
    
                mux_sel       => mux_sel,
                pot_ref       => pot_ref,
    
                ia            => ea,
                ib            => eb,
                ic            => ec,
    
                current_valid => current_valid
            );
    
    
        U_REST_OF_FOC : entity work.top
        
            port map(
            
            clk => clk,
    
            Ialpha_out_topCore => ialpha,  
            Ibeta_out_topCore  => ibeta,
            Valpha_out_topCore => valpha_bridge,
            Vbeta_out_topCore  => vbeta_bridge,
    
            ia => std_logic_vector(ea),
            ib => std_logic_vector(eb),
            ic => std_logic_vector(ec),
       
            va => va,
            vb => vb,
            vc => vc,      
            
            theta => std_logic_vector(theta_hybrid_temp), 
            
            speed_meas => omega_hybrid_temp, 
            speed_ref => speed_ref,
            
            Kp => Kp,
            Ki => Ki
            
            );
            
            --PDM
        PDM_GEN_A : entity work.U_PDM_Top
            port map (
            
            increment_in => va,
            clk          => clk,
            output       => pdm_a
            );
    
        PDM_GEN_B : entity work.U_PDM_Top
        
            port map (
            increment_in => vb,
            clk          => clk,
            output       => pdm_b
            );
    
        PDM_GEN_C : entity work.U_PDM_Top
        
            port map (
            increment_in => vc,
            clk          => clk,
            output       => pdm_c
            );
    
        -- MAIN OUTPUTS
    
    
        observer_valid <= hybrid_valid;
    
        theta_hfi_debug <= theta_hfi;
        theta_smo_debug <= theta_smo;
    
        hfi_valid_debug <= hfi_valid;
        smo_valid_debug <= smo_valid;
        
        
        --Comms
        comms : entity work.rpm_link
        
            port map (
            clk     =>   clk,
            rst     =>      reset,                    -- synchronous, active high
            uart_rx_pin   => uart_rx_pin,            -- from Arduino TX1 (through level shifter)
            uart_tx_pin  =>    uart_tx_pin,         -- to Arduino RX1
            meas_freq  => omega_hybrid_temp,        -- measured electrical frequency from the FOC logic (0.1 Hz)
            ref_freq    =>  speed_ref,     -- reference electrical frequency to the sine generator (0.1 Hz)
            kp_val     => Kp,    -- Kp to the FOC logic
            ki_val     => Ki,       -- Ki to the FOC logic
            ref_valid   => dummy_1,                   -- 1-clock pulse for every accepted reference packet
            link_ok     => dummy_2,                  -- '1' while the watchdog has not expired
            bad_packet  => dummy_3
            );
            
            
            ialpha_bridge<=shift_left(resize(ialpha,20),4);
            ibeta_bridge<=shift_left(resize(ibeta,20),4);
            -- SMO ANGLE ESTIMATOR
omega_hybrid_temp<=omega_hybrid(31 downto 16);
        
        U_SMO_ANGLE_ESTIMATOR : entity work.SMO_Angle_Estimator
        
            generic map (
                MIN_EMF_COMPONENT => 8
            )
        
            port map (
                clk           => clk,
                reset         => internal_reset,
        
                sample_enable => sample_enable_smo,
        
                ealpha_est    => ialpha_bridge,
                ebeta_est     => ibeta_bridge,
        
                theta_est     => theta_hybrid_temp,
                omega_est     => omega_hybrid,
        
                angle_valid   => angle_valid_dummy
                
                );

        
    
    end Structural;
