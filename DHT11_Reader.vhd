library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;

entity DHT11_Reader is
    generic (
        c_clkfreq : integer := 50_000_000;
        WAIT_TIME : integer := 2000000 -- 2s
    );
    Port (
        clk : in std_logic;
        dht_pin : inout std_logic;
        data_buffer : out std_logic_vector(39 downto 0);
        data_ready : out std_logic
    );
end DHT11_Reader;

architecture Behavioral of DHT11_Reader is
    type state_type_dht is (START, LEAVE_HIGH, DATA, LOW_DELAY, WAIT_BEFORE_RESTART);
    signal state_dht : state_type_dht := START;
    constant clk_divider : integer := 50;
    signal counter : integer := 0;
    signal clk_div : integer := 0;
    signal dht_data : std_logic := '1';
    signal buffer_index : integer := 0;
    signal last_state : std_logic := '0';
    signal bit_counter : integer range 0 to 79 := 0;
    signal bit_counter_high : integer range 0 to 39 := 0;
    signal bit_counter_low : integer range 0 to 39 := 0;
    signal j : integer range 0 to 39 := 0;
    signal high_time_r : UNSIGNED(7 DOWNTO 0) := (OTHERS => '0');
    signal low_time_r : UNSIGNED(7 DOWNTO 0) := (OTHERS => '0');
    TYPE std_logic_vector_array IS ARRAY (0 TO 39) OF std_logic_vector(7 DOWNTO 0);
    alias hum_int : std_logic_vector(7 downto 0) is data_buffer(39 downto 32);
    alias hum_dec : std_logic_vector(7 downto 0) is data_buffer(31 downto 24);
    alias temp_int : std_logic_vector(7 downto 0) is data_buffer(23 downto 16);
    alias temp_dec : std_logic_vector(7 downto 0) is data_buffer(15 downto 8);
    alias checksum : std_logic_vector(7 downto 0) is data_buffer(7 downto 0);
    SIGNAL buffer_internal_high : std_logic_vector_array; -- 20 20 70 72 22
    SIGNAL buffer_internal_low : std_logic_vector_array; -- 50 51 52 50
    signal data_ready_internal : std_logic := '0';
begin
    dht_pin <= '0' when dht_data = '0' else 'Z';
    data_ready <= data_ready_internal;
  process(clk)
begin
    if rising_edge(clk) then
        -- Divisor de clock
        if clk_div < clk_divider then
            clk_div <= clk_div + 1;
        else
            clk_div <= 0;
            case state_dht is
                when START =>
                    dht_data <= '0';
                    if counter < 18_000 then -- 18 ms (com clk 50 MHz e clk_divider=50)
                        counter <= counter + 1;
                    else
                        counter <= 0;
                        dht_data <= '1';
                        state_dht <= LEAVE_HIGH;
                    end if;
                when LEAVE_HIGH =>
                    if dht_pin = '0' then
                        counter <= counter + 1;
                    elsif counter > 80 then
                        counter <= 0;
                        state_dht <= LOW_DELAY;
                    end if;
                when LOW_DELAY =>
                    if dht_pin = '1' then
                        counter <= counter + 1;
                    elsif counter > 80 then
                        counter <= 0;
                        bit_counter <= 0;
                        j <= 0;
                        state_dht <= DATA;
                    end if;
                when DATA =>
                    if j < 40 then
                        if dht_pin = '1' then
                            high_time_r <= high_time_r + 1;
                        elsif last_state = '1' and dht_pin = '0' then
                            -- Transição HIGH -> LOW
                            if high_time_r > 50 then
                                data_buffer(39 - j) <= '1';
                            else
                                data_buffer(39 - j) <= '0';
                            end if;
                            high_time_r <= (others => '0');
                            j <= j + 1;
                        end if;
                        last_state <= dht_pin;
                    else
                        data_ready_internal <= '1';
                        state_dht <= WAIT_BEFORE_RESTART;
                    end if;
                when WAIT_BEFORE_RESTART =>
                    if counter < WAIT_TIME then
                        counter <= counter + 1;
                    else
                        counter <= 0;
                        data_ready_internal <= '0';
                        state_dht <= START;
                    end if;
            end case;
        end if;
    end if;
end process;
end Behavioral;