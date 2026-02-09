library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity UART_RX is
    generic (
        c_clkfreq : integer := 50_000_000; -- Clock do sistema
        c_baudrate : integer := 115200 -- Baud rate
    );
    Port (
        clk : in std_logic; -- Clock do sistema
        rx_i : in std_logic; -- Entrada serial UART
        data_received : out std_logic_vector(39 downto 0); -- 5 bytes = 40 bits
        rx_done : out std_logic -- Indica que a recepção terminou
    );
end UART_RX;

architecture Behavioral of UART_RX is
    constant c_bittimerlim : integer := c_clkfreq / c_baudrate;
    constant c_halfbittimerlim : integer := c_bittimerlim / 2; -- Para amostragem no meio do bit
    signal bittimer : integer range 0 to c_bittimerlim := 0;
    signal bitcntr : integer range 0 to 7 := 0;
    signal shreg : std_logic_vector(7 downto 0) := (others => '0');
    type state_type_uart is (S_IDLE, S_START, S_DATA, S_STOP, S_WAIT_NEXT);
    signal state_uart : state_type_uart := S_IDLE;
    signal byte_sel : integer range 0 to 4 := 0; -- 5 bytes: 0 a 4
    signal rx_done_internal : std_logic := '0';
    signal data_buffer : std_logic_vector(39 downto 0) := (others => '0');
	
begin
    rx_done <= rx_done_internal;
    data_received <= data_buffer;

    process(clk)
    begin
        if rising_edge(clk) then
            case state_uart is
                when S_IDLE =>
                    rx_done_internal <= '0';
                    bitcntr <= 0;
                    byte_sel <= 0;
                    bittimer <= 0;
                    if rx_i = '0' then -- Detecta bit de start
                        state_uart <= S_START;
                    end if;
                when S_START =>
                    if bittimer = c_halfbittimerlim - 1 then -- Amostra no meio do bit de start
                        if rx_i = '0' then -- Confirma bit de start
                            bittimer <= 0;
                            state_uart <= S_DATA;
                        else
                            state_uart <= S_IDLE; -- Falso start, volta
                        end if;
                    else
                        bittimer <= bittimer + 1;
                    end if;
                when S_DATA =>
                    if bittimer = c_bittimerlim - 1 then
                        bittimer <= 0;
                        shreg <= rx_i & shreg(7 downto 1); -- Desloca entrada para shreg
								--shreg <= shreg(6 downto 0) & rx_i;
                        if bitcntr = 7 then
                            bitcntr <= 0;
                            state_uart <= S_STOP;
                        else
                            bitcntr <= bitcntr + 1;
                        end if;
                    else
                        bittimer <= bittimer + 1;
                    end if;
                when S_STOP =>
                    if bittimer = c_bittimerlim - 1 then
                        bittimer <= 0;
                        if rx_i = '1' then -- Verifica bit de stop
                            case byte_sel is
                                when 0 =>
                                    data_buffer(39 downto 32) <= shreg; -- hum_int
                                when 1 =>
                                    data_buffer(31 downto 24) <= shreg; -- hum_dec
                                when 2 =>
                                    data_buffer(23 downto 16) <= shreg; -- temp_int
                                when 3 =>
                                    data_buffer(15 downto 8) <= shreg; -- temp_dec
                                when 4 =>
                                    data_buffer(7 downto 0) <= shreg; -- checksum
                                when others =>
                                    null;
                            end case;
                            if byte_sel < 4 then
                                byte_sel <= byte_sel + 1;
                                state_uart <= S_WAIT_NEXT;
                            else
                                rx_done_internal <= '1';
                                state_uart <= S_IDLE;
                            end if;
                        else
                            state_uart <= S_IDLE; -- Erro no bit de stop
                        end if;
                    else
                        bittimer <= bittimer + 1;
                    end if;
                when S_WAIT_NEXT =>
                    if rx_i = '0' then -- Espera próximo bit de start
                        state_uart <= S_START;
                    end if;
            end case;
        end if;
    end process;
end Behavioral;