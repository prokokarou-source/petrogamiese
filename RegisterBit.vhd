library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity RegisterBit is
    Port (
        Data : in  STD_LOGIC;
        Dout : out STD_LOGIC;
        WE   : in  STD_LOGIC;
        CLK  : in  STD_LOGIC;
        RST  : in  STD_LOGIC
    );
end RegisterBit;

architecture Behavioral of RegisterBit is
signal dataout : STD_LOGIC;
begin

    process(CLK, RST)
    begin
        if rising_edge(CLK) then
            if RST = '1' then
                dataout <= '0';
            else
                if WE = '1' then
                    dataout <= Data;
                else
                    dataout <= dataout;
                end if;
            end if;
        end if;
    end process;

    Dout <= dataout;

end Behavioral;