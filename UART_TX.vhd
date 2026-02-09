library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity UART_TX is
    generic (
        c_clkfreq : integer := 50_000_000; -- Clock do sistema
        c_baudrate : integer := 115200; -- Baud rate
        c_stopbit : integer := 1 -- Número de bits de parada (1 para padrão 8N1)
    );
    Port (
        clk : in std_logic; -- Clock do sistema
        tx_start : in std_logic; -- Sinal para iniciar a transmissão
        data_to_send : in std_logic_vector(39 downto 0); -- 5 bytes = 40 bits
        tx_o : out std_logic; -- Saída serial UART
        tx_done : out std_logic -- Indica que a transmissão terminou
    );
end UART_TX;

architecture Behavioral of UART_TX is
    constant c_bittimerlim : integer := c_clkfreq / c_baudrate;
    constant c_stopbitlim : integer := c_bittimerlim * c_stopbit;
    signal bittimer : integer range 0 to c_stopbitlim := 0;
    signal bitcntr : integer range 0 to 7 := 0;
    signal shreg : std_logic_vector(7 downto 0) := (others => '0');
    type state_type_uart is (S_IDLE, S_START, S_DATA, S_WAIT_NEXT, S_STOP);
    signal state_uart : state_type_uart := S_IDLE;
    signal byte_sel : integer range 0 to 4 := 0; -- 5 bytes: 0 a 4
    signal tx_done_internal : std_logic := '0';
begin
    tx_done <= tx_done_internal;
    process(clk)
    begin
        if rising_edge(clk) then
            case state_uart is
                when S_IDLE =>
                    tx_o <= '1'; -- linha idle
                    tx_done_internal <= '0';
                    bitcntr <= 0;
                    byte_sel <= 0;
                    if tx_start = '1' then
                        state_uart <= S_START;
                        tx_o <= '0'; -- start bit
                        shreg <= data_to_send(39 downto 32); -- hum_int primeiro
                    end if;
                when S_START =>
                    if bittimer = c_bittimerlim - 1 then
                        state_uart <= S_DATA;
                        bittimer <= 0;
                        tx_o <= shreg(0);
                    else
                        bittimer <= bittimer + 1;
                    end if;
                when S_DATA =>
                    if bittimer = c_bittimerlim - 1 then
                        bittimer <= 0;
                        if bitcntr = 7 then
                            bitcntr <= 0;
                            state_uart <= S_STOP;
                            tx_o <= '1'; -- stop bit
                        else
                            shreg <= '0' & shreg(7 downto 1);
                            tx_o <= shreg(1);
                            bitcntr <= bitcntr + 1;
                        end if;
                    else
                        bittimer <= bittimer + 1;
                    end if;
                when S_STOP =>
                    if bittimer = c_stopbitlim - 1 then
                        bittimer <= 0;
                        if byte_sel < 4 then
                            byte_sel <= byte_sel + 1;
                            state_uart <= S_WAIT_NEXT;
                        else
                            state_uart <= S_IDLE;
                            tx_done_internal <= '1';
                        end if;
                    else
                        bittimer <= bittimer + 1;
                    end if;
                when S_WAIT_NEXT =>
                    state_uart <= S_START;
                    tx_o <= '0'; -- start bit
                    case byte_sel is
                        when 1 =>
                            shreg <= data_to_send(31 downto 24); -- hum_dec
                        when 2 =>
                            shreg <= data_to_send(23 downto 16); -- temp_int
                        when 3 =>
                            shreg <= data_to_send(15 downto 8); -- temp_dec
                        when 4 =>
                            shreg <= data_to_send(7 downto 0); -- checksum
                        when others =>
                            shreg <= (others => '0'); -- segurança
                    end case;
            end case;
        end if;
    end process;
end Behavioral;