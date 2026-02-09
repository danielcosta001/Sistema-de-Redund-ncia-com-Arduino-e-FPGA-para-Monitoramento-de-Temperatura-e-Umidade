library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity Seven_Segment_Display is
    Port (
        temperature : in std_logic_vector(7 downto 0); -- T_integral
        humidity    : in std_logic_vector(7 downto 0); -- RH_integral
        HEX0        : out std_logic_vector(6 downto 0); -- Temperatura - unidades
        HEX1        : out std_logic_vector(6 downto 0); -- Temperatura - dezenas
        HEX2        : out std_logic_vector(6 downto 0); -- Umidade - dezenas
        HEX3        : out std_logic_vector(6 downto 0)  -- Umidade - unidades
    );
end Seven_Segment_Display;

architecture Behavioral of Seven_Segment_Display is

    function decode_digit(digit : std_logic_vector(3 downto 0)) return std_logic_vector is
    begin
        case digit is
            when "0000" => return "1000000"; -- 0
            when "0001" => return "1111001"; -- 1
            when "0010" => return "0100100"; -- 2
            when "0011" => return "0110000"; -- 3
            when "0100" => return "0011001"; -- 4
            when "0101" => return "0010010"; -- 5
            when "0110" => return "0000010"; -- 6
            when "0111" => return "1111000"; -- 7
            when "1000" => return "0000000"; -- 8
            when "1001" => return "0010000"; -- 9
            when others => return "1111111"; -- apagado
        end case;
    end function;

    signal temp_int  : integer;
    signal hum_int   : integer;

begin

    -- Conversão dos vetores para inteiros
    temp_int <= to_integer(unsigned(temperature));
    hum_int  <= to_integer(unsigned(humidity));

    -- Temperatura: unidades (HEX0), dezenas (HEX1)
    HEX0 <= decode_digit(std_logic_vector(to_unsigned(temp_int mod 10, 4)));
    HEX1 <= decode_digit(std_logic_vector(to_unsigned((temp_int / 10) mod 10, 4)));

    -- Umidade: unidades (HEX3), dezenas (HEX2)
    HEX2 <= decode_digit(std_logic_vector(to_unsigned(hum_int mod 10, 4)));
    HEX3 <= decode_digit(std_logic_vector(to_unsigned((hum_int / 10) mod 10, 4)));

end Behavioral;
