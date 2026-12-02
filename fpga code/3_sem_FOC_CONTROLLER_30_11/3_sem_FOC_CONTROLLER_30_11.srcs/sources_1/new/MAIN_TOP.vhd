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
            pot_ref : out std_logic;
    
            -- Motor voltage information
            duty_a : in signed(15 downto 0);
            duty_b : in signed(15 downto 0);
            duty_c : in signed(15 downto 0);
            vdc    : in signed(15 downto 0);
    
            -- Angle and speed selected by Hybrid Observer
            theta_selected : out unsigned(15 downto 0);
            omega_selected : out signed(31 downto 16);
    
            observer_valid : out std_logic;
    
            -- Debug outputs
            theta_hfi_debug : out unsigned(15 downto 8);
            theta_smo_debug : out unsigned(15 downto 8);  
    
            hfi_valid_debug : out std_logic;
            smo_valid_debug : out std_logic
           
            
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
        
        -- PDM
        signal pdm_a : std_logic;
        signal pdm_b : std_logic;
        signal pdm_c : std_logic;
    
    
        -- INTERNAL INTERFACE
    
    
        -- Placeholder until the complete FOC controller is connected.
        signal vd_ref_placeholder : signed(15 downto 0) := (others => '0');
        
        signal theta_hybrid_temp : unsigned(15 downto 0);
        signal theta_smo_temp : unsigned (15 downto 0);
        signal omega_hybrid_temp : signed (15 downto 0);
        
        --brigde
        signal ialpha_bridge : signed(15 downto 0);
        signal ibeta_bridge  : signed(15 downto 0);
        signal valpha_bridge : signed(15 downto 0);
        signal vbeta_bridge  : signed(15 downto 0);
    
    begin
    
         -- RESET SYNCHRONIZER
    
    
        process(clk)
        begin
            if rising_edge(clk) then
                reset_pipe <= reset_pipe(0) & reset;
            end if;
        end process;
    
        internal_reset <= reset_pipe(1);
    
    ea_16 <= resize(ea, 16);
    eb_16 <= resize(eb, 16);
    ec_16 <= resize(ec, 16);
    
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
    
    
        -- HFI TOP
    
    
        U_HFI_TOP : entity work.HFI_Top
    
            port map (
                clk       => clk,
                reset     => internal_reset,
    
                vd_ref_in  => vd_ref_placeholder,
                vd_ref_out => vd_ref_hfi,
    
                ia => ea_16,
                ib => eb_16,
                ic => ec_16,
    
                theta_est => theta_hfi,
                omega_est => omega_hfi,
    
                pll_valid => hfi_valid
            );
    
    
    
        -- ADAPTIVE STA-SMO FEEDBACK SYSTEM
    
    
        U_SMO_TOP : entity work.Top_system_for_feedback_system
    
            port map (
                clk   => clk,
                reset => internal_reset,
    
                ialpha_in => ialpha_bridge,
                ibeta_in  => ibeta_bridge,
                valpha_in => valpha_bridge,
                vbeta_in  => vbeta_bridge,
                
    
                -- The selected hybrid angle will eventually feed this port.
                theta_est => theta_hybrid,
                    
                a_system_error => alpha_error,
                b_system_error => beta_error,
    
                error_valid => error_valid,
    
                theta_smo => theta_smo,
                omega_smo => omega_smo,
                smo_valid => smo_valid
            );
    
        -- HYBRID OBSERVER
    
    theta_smo_temp <= resize(theta_smo,16);
    
        U_HYBRID_OBSERVER : entity work.Hybrid_Observer
    
            port map (
                clk   => clk,
                reset => internal_reset,
    
                theta_hfi => theta_hfi,
                omega_hfi => omega_hfi,
                hfi_valid => hfi_valid,
    
                theta_smo => theta_smo_temp,
                omega_smo => omega_smo,
                smo_valid => smo_valid,
    
                theta_est_hy => theta_hybrid,
                omega_est => omega_hybrid,
    
                observer_valid => hybrid_valid
            );
    
    theta_hybrid_temp <= resize(theta_hybrid,16);
    
    omega_hybrid_temp <= omega_hybrid(31 downto 16);
    
        U_REST_OF_FOC : entity work.top
        
            port map(
            
            clk => clk,
    
            Ialpha_out_topCore => ialpha_bridge,  
            Ibeta_out_topCore  => ibeta_bridge,
            Valpha_out_topCore => valpha_bridge,
            Vbeta_out_topCore  => vbeta_bridge,
    
            ia => std_logic_vector(ea),
            ib => std_logic_vector(eb),
            ic => std_logic_vector(ec),
       
            va => va,
            vb => vb,
            vc => vc,      
            
            theta => std_logic_vector(theta_hybrid_temp), 
            
            speed_meas => omega_hybrid_temp 
            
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
    
    
        theta_selected <= resize(theta_hybrid,16);
        omega_selected <= omega_hybrid(31 downto 16);
    
        observer_valid <= hybrid_valid;
    
        theta_hfi_debug <= theta_hfi;
        theta_smo_debug <= theta_smo;
    
        hfi_valid_debug <= hfi_valid;
        smo_valid_debug <= smo_valid;
    
    end Structural;
