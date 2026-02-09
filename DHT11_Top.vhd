library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;
use IEEE.NUMERIC_STD.ALL;

entity DHT11_Top is
    generic (
        c_clkfreq : integer := 50_000_000;
        WAIT_TIME : integer := 2000000
    );
    Port (
        clk       : in  std_logic;
        dht_pin   : inout std_logic;

        HEX0, HEX1, HEX2, HEX3 : out std_logic_vector(6 downto 0);
        HEX4, HEX5, HEX6, HEX7 : out std_logic_vector(6 downto 0);

        leds     : out std_logic_vector(4 downto 0);
        tx_o     : out std_logic; -- Saída UART para o Arduino
        rx_i     : in  std_logic; -- UART RX vindo do Arduino

        LCD_DATA : out std_logic_vector(7 downto 0);
        LCD_RW   : out std_logic;
        LCD_EN   : out std_logic;
        LCD_RS   : out std_logic;
        LCD_ON   : out std_logic
    );
end DHT11_Top;

architecture Behavioral of DHT11_Top is

    --------------------------------------------------------------------
    -- COMPONENTES
    --------------------------------------------------------------------
    component DHT11_Reader is
        generic (
            c_clkfreq : integer := 50_000_000;
            WAIT_TIME : integer := 2000000
        );
        Port (
            clk         : in  std_logic;
            dht_pin     : inout std_logic;
            data_buffer : out std_logic_vector(39 downto 0);
            data_ready  : out std_logic
        );
    end component;

    component Seven_Segment_Display is
        Port (
            temperature : in  std_logic_vector(7 downto 0);
            humidity    : in  std_logic_vector(7 downto 0);
            HEX0        : out std_logic_vector(6 downto 0);
            HEX1        : out std_logic_vector(6 downto 0);
            HEX2        : out std_logic_vector(6 downto 0);
            HEX3        : out std_logic_vector(6 downto 0)
        );
    end component;

    component UART_TX is
        generic (
            c_clkfreq  : integer := 50_000_000;
            c_baudrate : integer := 115200;
            c_stopbit  : integer := 2
        );
        Port (
            clk          : in  std_logic;
            tx_start     : in  std_logic;
            data_to_send : in  std_logic_vector(39 downto 0);
            tx_o         : out std_logic;
            tx_done      : out std_logic
        );
    end component;

    component UART_RX is
        generic (
            c_clkfreq  : integer := 50_000_000;
            c_baudrate : integer := 115200
        );
        Port (
            clk           : in  std_logic;
            rx_i          : in  std_logic;
            data_received : out std_logic_vector(39 downto 0); -- 5 bytes
            rx_done       : out std_logic
        );
    end component;

    component LCD_Control is
        Port (
            Clk50Mhz      : in  std_logic;
            message_select: in  std_logic_vector(1 downto 0);
            LCD_DATA      : out std_logic_vector(7 downto 0);
            LCD_RW        : out std_logic;
            LCD_EN        : out std_logic;
            LCD_RS        : out std_logic;
            LCD_ON        : out std_logic
        );
    end component;

    --------------------------------------------------------------------
    -- SINAIS INTERNOS
    --------------------------------------------------------------------
    signal data_buffer_internal : std_logic_vector(39 downto 0);
    signal data_ready_internal  : std_logic;
    signal tx_start             : std_logic := '0';
    signal tx_done              : std_logic;
    signal data_buffer_rx_reg   : std_logic_vector(39 downto 0) := (others => '0');
    signal data_ready_reg       : std_logic := '0';

    -- Alias locais
    alias hum_int  : std_logic_vector(7 downto 0) is data_buffer_internal(39 downto 32);
    alias temp_int : std_logic_vector(7 downto 0) is data_buffer_internal(23 downto 16);

    signal data_buffer_rx       : std_logic_vector(39 downto 0);
    signal rx_done_sig          : std_logic;

    -- Alias Arduino
    alias hum_int_arduino  : std_logic_vector(7 downto 0) is data_buffer_rx_reg(39 downto 32);
    alias temp_int_arduino : std_logic_vector(7 downto 0) is data_buffer_rx_reg(23 downto 16);

    -- Controle do LCD
    signal message_select_sig   : std_logic_vector(1 downto 0) := "00";
    signal arduino_received_flag: std_logic := '0';

begin

    --------------------------------------------------------------------
    -- Instâncias
    --------------------------------------------------------------------
    -- DHT11 Reader
    DHT11_reader_inst : DHT11_Reader
        port map (
            clk         => clk,
            dht_pin     => dht_pin,
            data_buffer => data_buffer_internal,
            data_ready  => data_ready_internal
        );

    -- Displays locais (FPGA)
    Seven_Segment_Display_fpga : Seven_Segment_Display
        port map (
            temperature => temp_int,
            humidity    => hum_int,
            HEX0        => HEX0,
            HEX1        => HEX1,
            HEX2        => HEX2,
            HEX3        => HEX3
        );

    -- Displays recebidos (Arduino)
    Seven_Segment_Display_arduino : Seven_Segment_Display
        port map (
            temperature => temp_int_arduino,
            humidity    => hum_int_arduino,
            HEX0        => HEX4,
            HEX1        => HEX5,
            HEX2        => HEX6,
            HEX3        => HEX7
        );

    -- UART TX
    UART_TX_inst : UART_TX
        port map (
            clk          => clk,
            tx_start     => tx_start,
            data_to_send => data_buffer_internal,
            tx_o         => tx_o,
            tx_done      => tx_done
        );

    -- UART RX
    UART_RX_inst : UART_RX
        port map (
            clk           => clk,
            rx_i          => rx_i,
            data_received => data_buffer_rx,
            rx_done       => rx_done_sig
        );

    -- LCD
    LCD_inst : LCD_Control
        port map (
            Clk50Mhz      => clk,
            message_select=> message_select_sig,
            LCD_DATA      => LCD_DATA,
            LCD_RW        => LCD_RW,
            LCD_EN        => LCD_EN,
            LCD_RS        => LCD_RS,
            LCD_ON        => LCD_ON
        );

    --------------------------------------------------------------------
    -- Processos
    --------------------------------------------------------------------
    -- Pulso para iniciar transmissão UART
    process(clk)
    begin
        if rising_edge(clk) then
            data_ready_reg <= data_ready_internal;

            if (data_ready_internal = '1' and data_ready_reg = '0') then
                tx_start <= '1';
            elsif (tx_start = '1') then
                tx_start <= '0';
            end if;
        end if;
    end process;

    -- Latch dos dados recebidos do Arduino
    process(clk)
    begin
        if rising_edge(clk) then
            if rx_done_sig = '1' then
                data_buffer_rx_reg   <= data_buffer_rx;
                arduino_received_flag <= '1'; -- Marca que já recebeu ao menos uma vez
            end if;
        end if;
    end process;

    -- Seleção de mensagem no LCD
    process(clk)
    begin
        if rising_edge(clk) then
            if arduino_received_flag = '0' then
                message_select_sig <= "00"; -- Apenas local (nunca recebeu nada)
            else
				
                if (abs(signed(hum_int) - signed(hum_int_arduino)) <= 5 and 
						 abs(signed(temp_int) - signed(temp_int_arduino)) <= 2) then
                    message_select_sig <= "10"; -- Dados validados (diferença dentro da margem erro do sensor verificar manual fabricante)
                else
                    message_select_sig <= "01"; -- Dados diferentes
                end if;
            end if;
        end if;
    end process;

    -- LEDs debug (bits mais altos da umidade local)
    leds <= data_buffer_internal(39 downto 35);

end Behavioral;
