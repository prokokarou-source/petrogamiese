library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity CONTROL_MC is
    Port (
        -- Instruction input
        Instr : in  STD_LOGIC_VECTOR (31 downto 0);

        Clk   : in  STD_LOGIC;
        Reset : in  STD_LOGIC;

        -- IF Stage
        PC_sel   : out STD_LOGIC;
        PC_Ld_En : out STD_LOGIC;

        -- DEC Stage
        RF_WrData_sel : out STD_LOGIC;
        RF_Wr_En      : out STD_LOGIC;
        RF_B_sel      : out STD_LOGIC;
        CloudControl  : out STD_LOGIC_VECTOR (1 downto 0);

        -- EXEC Stage
        ALU_zero    : in  STD_LOGIC;
        ALU_Bin_sel : out STD_LOGIC;
        ALU_Func    : out STD_LOGIC_VECTOR (3 downto 0);

        -- MEM Stage
        ByteOp   : out STD_LOGIC;
        MEM_WrEn : out STD_LOGIC;

        -- Multi-cycle register write enables
        Instr_Reg_WE : out STD_LOGIC;
        RF_A_Reg_WE  : out STD_LOGIC;
        RF_B_Reg_WE  : out STD_LOGIC;
        Immed_Reg_WE : out STD_LOGIC;
        ALU_Reg_WE   : out STD_LOGIC;
        Zero_Reg_WE  : out STD_LOGIC;
        MEM_Reg_WE   : out STD_LOGIC
    );
end CONTROL_MC;

architecture Behavioral of CONTROL_MC is

    type state_type is (
        Sif,
        Sdec,
        Srtype_exec,
        Simmed_exec,
        Sbranch_exec,
        Sload_store_exec,
        Sstore_meme,
        Swb,
        Sload_meme
    );

    signal current_state, next_state : state_type;

    signal OpCode : STD_LOGIC_VECTOR(5 downto 0);
    signal func   : STD_LOGIC_VECTOR(5 downto 0);

begin

    OpCode <= Instr(31 downto 26);
    func   <= Instr(5 downto 0);

    -- ======================================================
    -- STATE REGISTER
    -- ======================================================
    process(Clk, Reset)
    begin
        if Reset = '1' then
            current_state <= Sif;
        elsif rising_edge(Clk) then
            current_state <= next_state;
        end if;
    end process;

    -- ======================================================
    -- NEXT STATE LOGIC + OUTPUT LOGIC
    -- ======================================================
    process(current_state, OpCode, func, ALU_zero)
    begin

        -- Default values
        PC_sel        <= '0';
        PC_Ld_En      <= '0';

        RF_WrData_sel <= '0';
        RF_Wr_En      <= '0';
        RF_B_sel      <= '0';
        CloudControl  <= "00";

        ALU_Bin_sel   <= '0';
        ALU_Func      <= "0000";

        ByteOp        <= '0';
        MEM_WrEn      <= '0';

        Instr_Reg_WE  <= '0';
        RF_A_Reg_WE   <= '0';
        RF_B_Reg_WE   <= '0';
        Immed_Reg_WE  <= '0';
        ALU_Reg_WE    <= '0';
        Zero_Reg_WE   <= '0';
        MEM_Reg_WE    <= '0';

        next_state    <= Sif;

        case current_state is

            -- ======================================================
            -- Sif: Instruction Fetch
            -- ======================================================
            when Sif =>

                -- PC = PC + 4
                PC_sel       <= '0';
                PC_Ld_En     <= '1';

                -- Save instruction to instruction register
                Instr_Reg_WE <= '1';

                next_state   <= Sdec;

            -- ======================================================
            -- Sdec: Decode / Register Read / Immediate creation
            -- ======================================================
            when Sdec =>

                -- Save decoded values
                RF_A_Reg_WE  <= '1';
                RF_B_Reg_WE  <= '1';
                Immed_Reg_WE <= '1';

                case OpCode is

                    -- R-type
                    when "100000" =>
                        RF_B_sel     <= '0';
                        CloudControl <= "00";
                        next_state   <= Srtype_exec;

                    -- LI
                    when "111000" =>
                        RF_B_sel     <= '1';
                        CloudControl <= "01";
                        next_state   <= Simmed_exec;

                    -- LUI
                    when "111001" =>
                        RF_B_sel     <= '1';
                        CloudControl <= "10";
                        next_state   <= Simmed_exec;

                    -- ADDI
                    when "110000" =>
                        RF_B_sel     <= '1';
                        CloudControl <= "01";
                        next_state   <= Simmed_exec;

                    -- ANDI
                    when "110010" =>
                        RF_B_sel     <= '1';
                        CloudControl <= "01";
                        next_state   <= Simmed_exec;

                    -- ORI
                    when "110011" =>
                        RF_B_sel     <= '1';
                        CloudControl <= "01";
                        next_state   <= Simmed_exec;

                    -- Branch
                    when "111111" =>
                        RF_B_sel     <= '1';
                        CloudControl <= "11";
                        next_state   <= Sbranch_exec;

                    -- BEQ
                    when "010000" =>
                        RF_B_sel     <= '1';
                        CloudControl <= "11";
                        next_state   <= Sbranch_exec;

                    -- BNE
                    when "010001" =>
                        RF_B_sel     <= '1';
                        CloudControl <= "11";
                        next_state   <= Sbranch_exec;

                    -- LB
                    when "000011" =>
                        RF_B_sel     <= '1';
                        CloudControl <= "01";
                        next_state   <= Sload_store_exec;

                    -- LW
                    when "001111" =>
                        RF_B_sel     <= '1';
                        CloudControl <= "01";
                        next_state   <= Sload_store_exec;

                    -- SW
                    when "011111" =>
                        RF_B_sel     <= '1';
                        CloudControl <= "01";
                        next_state   <= Sload_store_exec;

                    when others =>
                        next_state <= Sif;

                end case;

            -- ======================================================
            -- Srtype_exec: R-type execution
            -- ALU_out = RF_A op RF_B
            -- ======================================================
            when Srtype_exec =>

                RF_B_sel    <= '0';
                ALU_Bin_sel <= '0';

                ALU_Reg_WE  <= '1';
                Zero_Reg_WE <= '1';

                case func is

                    -- ADD
                    when "110000" =>
                        ALU_Func <= "0000";

                    -- SUB
                    when "110001" =>
                        ALU_Func <= "0001";

                    -- AND
                    when "110010" =>
                        ALU_Func <= "0010";

                    -- OR
                    when "110011" =>
                        ALU_Func <= "0011";

                    -- NOT
                    when "110100" =>
                        ALU_Func <= "0100";

                    -- Arithmetic shift right by 1
                    when "111000" =>
                        ALU_Func <= "1000";

                    -- Logical shift right by 1
                    when "111001" =>
                        ALU_Func <= "1001";

                    -- Logical shift left by 1
                    when "111010" =>
                        ALU_Func <= "1010";

                    -- ROL
                    when "111100" =>
                        ALU_Func <= "1100";

                    -- ROR
                    when "111101" =>
                        ALU_Func <= "1101";

                    when others =>
                        ALU_Func <= "0000";

                end case;

                next_state <= Swb;

            -- ======================================================
            -- Simmed_exec: Immediate execution
            -- ALU_out = RF_A op Immed
            -- ======================================================
            when Simmed_exec =>

                RF_B_sel    <= '1';
                ALU_Bin_sel <= '1';

                ALU_Reg_WE  <= '1';
                Zero_Reg_WE <= '1';

                case OpCode is

                    -- LI
                    when "111000" =>
                        ALU_Func <= "0000";

                    -- LUI
                    when "111001" =>
                        ALU_Func <= "0000";

                    -- ADDI
                    when "110000" =>
                        ALU_Func <= "0000";

                    -- ANDI
                    when "110010" =>
                        ALU_Func <= "0010";

                    -- ORI
                    when "110011" =>
                        ALU_Func <= "0011";

                    when others =>
                        ALU_Func <= "0000";

                end case;

                next_state <= Swb;

            -- ======================================================
            -- Sbranch_exec: Branch / BEQ / BNE
            -- ======================================================
            when Sbranch_exec =>

                RF_B_sel    <= '1';
                ALU_Bin_sel <= '0';

                -- For BEQ/BNE: RF_A - RF_B
                ALU_Func    <= "0001";

                ALU_Reg_WE  <= '1';
                Zero_Reg_WE <= '1';

                case OpCode is

                    -- Unconditional branch
                    when "111111" =>
                        PC_sel   <= '1';
                        PC_Ld_En <= '1';

                    -- BEQ
                    when "010000" =>
                        if ALU_zero = '1' then
                            PC_sel   <= '1';
                            PC_Ld_En <= '1';
                        else
                            PC_sel   <= '0';
                            PC_Ld_En <= '0';
                        end if;

                    -- BNE
                    when "010001" =>
                        if ALU_zero = '0' then
                            PC_sel   <= '1';
                            PC_Ld_En <= '1';
                        else
                            PC_sel   <= '0';
                            PC_Ld_En <= '0';
                        end if;

                    when others =>
                        PC_sel   <= '0';
                        PC_Ld_En <= '0';

                end case;

                next_state <= Sif;

            -- ======================================================
            -- Sload_store_exec: Address calculation
            -- ALU_out = RF_A + Immed
            -- ======================================================
            when Sload_store_exec =>

                RF_B_sel    <= '1';
                ALU_Bin_sel <= '1';

                -- ADD for address calculation
                ALU_Func    <= "0000";

                ALU_Reg_WE  <= '1';
                Zero_Reg_WE <= '1';

                case OpCode is

                    -- LB
                    when "000011" =>
                        next_state <= Sload_meme;

                    -- LW
                    when "001111" =>
                        next_state <= Sload_meme;

                    -- SW
                    when "011111" =>
                        next_state <= Sstore_meme;

                    when others =>
                        next_state <= Sif;

                end case;

            -- ======================================================
            -- Sload_meme: Memory read
            -- MEM_out_reg = Memory[ALU_out]
            -- ======================================================
            when Sload_meme =>

                MEM_WrEn   <= '0';
                MEM_Reg_WE <= '1';

                case OpCode is

                    -- LB
                    when "000011" =>
                        ByteOp <= '1';

                    -- LW
                    when "001111" =>
                        ByteOp <= '0';

                    when others =>
                        ByteOp <= '0';

                end case;

                next_state <= Swb;

            -- ======================================================
            -- Sstore_meme: Store word
            -- Memory[ALU_out] = RF_B
            -- ======================================================
            when Sstore_meme =>

                MEM_WrEn <= '1';
                ByteOp   <= '0';

                next_state <= Sif;

            -- ======================================================
            -- Swb: Write Back
            -- Used by R-type, Immediate, Load
            -- ======================================================
            when Swb =>

                case OpCode is

                    -- R-type: write ALU_out
                    when "100000" =>
                        RF_B_sel      <= '0';
                        RF_WrData_sel <= '0';
                        RF_Wr_En      <= '1';

                    -- Immediate: write ALU_out
                    when "111000" | "111001" | "110000" | "110010" | "110011" =>
                        RF_B_sel      <= '1';
                        RF_WrData_sel <= '0';
                        RF_Wr_En      <= '1';

                    -- Load: write MEM_out
                    when "000011" | "001111" =>
                        RF_B_sel      <= '1';
                        RF_WrData_sel <= '1';
                        RF_Wr_En      <= '1';

                    when others =>
                        RF_Wr_En <= '0';

                end case;

                next_state <= Sif;

            when others =>

                next_state <= Sif;

        end case;

    end process;

end Behavioral;