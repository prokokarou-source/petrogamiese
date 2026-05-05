library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity DATAPATH_MC is
    Port (
        PC_sel        : in  STD_LOGIC;
        Reset         : in  STD_LOGIC;
        PC_Ld_En      : in  STD_LOGIC;
        Clk           : in  STD_LOGIC;

        RF_B_sel      : in  STD_LOGIC;
        RF_WrData_sel : in  STD_LOGIC;
        CloudControl  : in  STD_LOGIC_VECTOR (1 downto 0);
        RF_Wr_En      : in  STD_LOGIC;

        ALU_Bin_sel   : in  STD_LOGIC;
        ALU_Func      : in  STD_LOGIC_VECTOR(3 downto 0);

        MEM_WrEn      : in  STD_LOGIC;
        ByteOp        : in  STD_LOGIC;

        -- Write enables για τους ενδιάμεσους registers
        Instr_Reg_WE  : in  STD_LOGIC;
        RF_A_Reg_WE   : in  STD_LOGIC;
        RF_B_Reg_WE   : in  STD_LOGIC;
        Immed_Reg_WE  : in  STD_LOGIC;
        ALU_Reg_WE    : in  STD_LOGIC;
        Zero_Reg_WE   : in  STD_LOGIC;
        MEM_Reg_WE    : in  STD_LOGIC;

        ALU_zero      : out STD_LOGIC;
        Instr         : out STD_LOGIC_VECTOR(31 downto 0)
    );
end DATAPATH_MC;

architecture Structural of DATAPATH_MC is

    component IF_Stage
        Port (
            PC_Immed : in  STD_LOGIC_VECTOR (31 downto 0);
            PC_sel   : in  STD_LOGIC;
            PC_LdEn  : in  STD_LOGIC;
            Reset    : in  STD_LOGIC;
            clk      : in  STD_LOGIC;
            Instr    : out STD_LOGIC_VECTOR (31 downto 0)
        );
    end component;

    component DECSTAGE
        Port (
            Instr          : in  STD_LOGIC_VECTOR (31 downto 0);
            RF_WrEn        : in  STD_LOGIC;
            ALU_out        : in  STD_LOGIC_VECTOR (31 downto 0);
            MEM_out        : in  STD_LOGIC_VECTOR (31 downto 0);
            RF_WrData_sel  : in  STD_LOGIC;
            Rf_B_sel       : in  STD_LOGIC;
            CloudControl   : in  STD_LOGIC_VECTOR(1 downto 0);
            Clk            : in  STD_LOGIC;
            Rst            : in  STD_LOGIC;
            Immed          : out STD_LOGIC_VECTOR (31 downto 0);
            RF_A           : out STD_LOGIC_VECTOR (31 downto 0);
            RF_B           : out STD_LOGIC_VECTOR (31 downto 0)
        );
    end component;

    component EXEC_Stage
        Port (
            RF_A        : in  STD_LOGIC_VECTOR (31 downto 0);
            RF_B        : in  STD_LOGIC_VECTOR (31 downto 0);
            Immed       : in  STD_LOGIC_VECTOR (31 downto 0);
            ALU_Bin_sel : in  STD_LOGIC;
            ALU_func    : in  STD_LOGIC_VECTOR (3 downto 0);
            ALU_zero    : out STD_LOGIC;
            ALU_out     : out STD_LOGIC_VECTOR (31 downto 0)
        );
    end component;

    component MEM_STAGE
        Port (
            a   : in  STD_LOGIC_VECTOR (9 downto 0);
            d   : in  STD_LOGIC_VECTOR (31 downto 0);
            we  : in  STD_LOGIC;
            clk : in  STD_LOGIC;
            spo : out STD_LOGIC_VECTOR (31 downto 0)
        );
    end component;

    component LS_Stage
        Port (
            input   : in  STD_LOGIC_VECTOR (31 downto 0);
            output  : out STD_LOGIC_VECTOR (31 downto 0);
            control : in  STD_LOGIC
        );
    end component;

    component RegisterMod
        Port (
            Data : in  STD_LOGIC_VECTOR (31 downto 0);
            Dout : out STD_LOGIC_VECTOR (31 downto 0);
            WE   : in  STD_LOGIC;
            CLK  : in  STD_LOGIC;
            RST  : in  STD_LOGIC
        );
    end component;

    component RegisterBit
        Port (
            Data : in  STD_LOGIC;
            Dout : out STD_LOGIC;
            WE   : in  STD_LOGIC;
            CLK  : in  STD_LOGIC;
            RST  : in  STD_LOGIC
        );
    end component;

    -- Outputs από stages πριν μπουν στους registers
    signal instr_signal       : STD_LOGIC_VECTOR (31 downto 0);
    signal immed_signal       : STD_LOGIC_VECTOR (31 downto 0);
    signal rf_a_signal        : STD_LOGIC_VECTOR (31 downto 0);
    signal rf_b_signal        : STD_LOGIC_VECTOR (31 downto 0);
    signal alu_out_signal     : STD_LOGIC_VECTOR (31 downto 0);
    signal alu_zero_signal    : STD_LOGIC;
    signal mem_out_signal     : STD_LOGIC_VECTOR (31 downto 0);
    signal ls_stage_out       : STD_LOGIC_VECTOR (31 downto 0);

    -- Outputs από τους multi-cycle registers
    signal instr_reg          : STD_LOGIC_VECTOR (31 downto 0);
    signal immed_reg          : STD_LOGIC_VECTOR (31 downto 0);
    signal rf_a_reg           : STD_LOGIC_VECTOR (31 downto 0);
    signal rf_b_reg           : STD_LOGIC_VECTOR (31 downto 0);
    signal alu_out_reg        : STD_LOGIC_VECTOR (31 downto 0);
    signal alu_zero_reg       : STD_LOGIC;
    signal mem_out_reg        : STD_LOGIC_VECTOR (31 downto 0);

begin

    -- ======================================================
    -- IF STAGE
    -- ======================================================

    ifstage: IF_Stage port map(
        PC_Immed => immed_reg,
        PC_sel   => PC_sel,
        PC_LdEn  => PC_Ld_En,
        Reset    => Reset,
        clk      => Clk,
        Instr    => instr_signal
    );

    -- Instruction Register
    instr_register: RegisterMod port map(
        Data => instr_signal,
        Dout => instr_reg,
        WE   => Instr_Reg_WE,
        CLK  => Clk,
        RST  => Reset
    );

    -- ======================================================
    -- DEC STAGE
    -- ======================================================

    dec: DECSTAGE port map(
        Instr         => instr_reg,
        RF_WrEn       => RF_Wr_En,
        ALU_out       => alu_out_reg,
        MEM_out       => mem_out_reg,
        RF_WrData_sel => RF_WrData_sel,
        Rf_B_sel      => RF_B_sel,
        CloudControl  => CloudControl,
        Clk           => Clk,
        Rst           => Reset,
        Immed         => immed_signal,
        RF_A          => rf_a_signal,
        RF_B          => rf_b_signal
    );

    -- RF_A Register
    rf_a_register: RegisterMod port map(
        Data => rf_a_signal,
        Dout => rf_a_reg,
        WE   => RF_A_Reg_WE,
        CLK  => Clk,
        RST  => Reset
    );

    -- RF_B Register
    rf_b_register: RegisterMod port map(
        Data => rf_b_signal,
        Dout => rf_b_reg,
        WE   => RF_B_Reg_WE,
        CLK  => Clk,
        RST  => Reset
    );

    -- Immediate Register
    immed_register: RegisterMod port map(
        Data => immed_signal,
        Dout => immed_reg,
        WE   => Immed_Reg_WE,
        CLK  => Clk,
        RST  => Reset
    );

    -- ======================================================
    -- EXEC STAGE
    -- ======================================================

    exec: EXEC_Stage port map(
        RF_A        => rf_a_reg,
        RF_B        => rf_b_reg,
        Immed       => immed_reg,
        ALU_Bin_sel => ALU_Bin_sel,
        ALU_func    => ALU_Func,
        ALU_zero    => alu_zero_signal,
        ALU_out     => alu_out_signal
    );

    -- ALU Output Register
    alu_out_register: RegisterMod port map(
        Data => alu_out_signal,
        Dout => alu_out_reg,
        WE   => ALU_Reg_WE,
        CLK  => Clk,
        RST  => Reset
    );

    -- ALU Zero Register
    zero_register: RegisterBit port map(
        Data => alu_zero_signal,
        Dout => alu_zero_reg,
        WE   => Zero_Reg_WE,
        CLK  => Clk,
        RST  => Reset
    );

    -- ======================================================
    -- MEM STAGE
    -- ======================================================

    mem: MEM_STAGE port map(
        a   => alu_out_reg(11 downto 2),
        d   => rf_b_reg,
        we  => MEM_WrEn,
        clk => Clk,
        spo => mem_out_signal
    );

    lsstage: LS_Stage port map(
        input   => mem_out_signal,
        output  => ls_stage_out,
        control => ByteOp
    );

    -- Memory Output Register
    mem_out_register: RegisterMod port map(
        Data => ls_stage_out,
        Dout => mem_out_reg,
        WE   => MEM_Reg_WE,
        CLK  => Clk,
        RST  => Reset
    );

    -- ======================================================
    -- OUTPUTS ΠΡΟΣ CONTROL
    -- ======================================================

    Instr    <= instr_reg;
    ALU_zero <= alu_zero_reg;

end Structural;