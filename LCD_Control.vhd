LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.STD_LOGIC_UNSIGNED.ALL;
ENTITY LCD_Control IS
    PORT (
        Clk50Mhz : IN STD_LOGIC;
        message_select : IN STD_LOGIC_VECTOR(1 DOWNTO 0);
        LCD_DATA : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
        LCD_RW,
        LCD_EN,
        LCD_RS : OUT STD_LOGIC;
        LCD_ON : OUT STD_LOGIC
    );
END LCD_Control;
ARCHITECTURE FSMD OF LCD_Control IS
    TYPE state_type IS (s1, s2, s3, s4, s10, s11, s12, s13, s20, s21, s22, s23, s24);
    SIGNAL state : state_type;
    CONSTANT max : INTEGER := 50000;
    CONSTANT half : INTEGER := max/2;
    SIGNAL clockticks : INTEGER RANGE 0 TO max;
    SIGNAL clock : STD_LOGIC;
    SUBTYPE ascii IS STD_LOGIC_VECTOR(7 DOWNTO 0);
    TYPE charArray IS ARRAY (1 TO 16) OF ascii;
    TYPE initArray IS ARRAY (1 TO 7) OF ascii;
    -- Sequência de inicialização do LCD
    CONSTANT initcode : initArray := (
        x"38", x"0C", x"06", x"01", x"02", x"80", x"BF"
    );
    -- Mensagem 0, Linha 1: "apenas "
    CONSTANT msg0_line1 : charArray := (
        x"61", x"70", x"65", x"6E", x"61", x"73", x"20", x"20",
        x"20", x"20", x"20", x"20", x"20", x"20", x"20", x"20"
    );
    -- Mensagem 0, Linha 2: "local "
    CONSTANT msg0_line2 : charArray := (
         x"6C", x"6F", x"63", x"61", x"6C", x"20", x"20", x"20",
        x"20", x"20", x"20", x"20", x"20", x"20", x"20", x"20"
    );
    -- Mensagem 1, Linha 1: "dados "
    CONSTANT msg1_line1 : charArray := (
        x"64", x"61", x"64", x"6F", x"73", x"20", x"20", x"20",
        x"20", x"20", x"20", x"20", x"20", x"20", x"20", x"20"
    );
    -- Mensagem 1, Linha 2: "diferentes "
    CONSTANT msg1_line2 : charArray := (
        x"64", x"69", x"66", x"65", x"72", x"65", x"6E", x"74",
        x"65", x"73", x"20", x"20", x"20", x"20", x"20", x"20"
    );
    -- Mensagem 2, Linha 1: "dados "
    CONSTANT msg2_line1 : charArray := (
        x"64", x"61", x"64", x"6F", x"73", x"20", x"20", x"20",
        x"20", x"20", x"20", x"20", x"20", x"20", x"20", x"20"
    );
    -- Mensagem 2, Linha 2: "validados "
    CONSTANT msg2_line2 : charArray := (
        x"76", x"61", x"6C", x"69", x"64", x"61", x"64", x"6F",
        x"73", x"20", x"20", x"20", x"20", x"20", x"20", x"20"
    );
 
    SIGNAL current_line1 : charArray;
    SIGNAL current_line2 : charArray;
    SIGNAL count : INTEGER;
    SIGNAL internal_reset : STD_LOGIC;
    CONSTANT PERIOD_CYCLES : INTEGER := 250_000_000; -- 5 segundos * 50 MHz
    CONSTANT PULSE_CYCLES : INTEGER := 1024;
    SIGNAL timer : INTEGER RANGE 0 TO PERIOD_CYCLES + PULSE_CYCLES - 1;
    SIGNAL message_id : INTEGER RANGE 0 TO 2;
 
BEGIN
    LCD_ON <= '1';
    -- Gerador de reset periódico com pulso inicial
    por: PROCESS (Clk50Mhz)
    BEGIN
        IF rising_edge(Clk50Mhz) THEN
            IF timer < PULSE_CYCLES - 1 THEN
                internal_reset <= '1';
                timer <= timer + 1;
            ELSIF timer < PERIOD_CYCLES + PULSE_CYCLES - 1 THEN
                internal_reset <= '0';
                timer <= timer + 1;
            ELSE
                timer <= 0;
                internal_reset <= '1';
            END IF;
        END IF;
    END PROCESS;
    -- FSM principal
    lcd_control: PROCESS(clock, internal_reset)
    BEGIN
        IF internal_reset = '1' THEN
            count <= 1;
            state <= s1;
            message_id <= CONV_INTEGER(message_select);
            CASE message_id IS
                WHEN 0 =>
                    current_line1 <= msg0_line1;
                    current_line2 <= msg0_line2;
                WHEN 1 =>
                    current_line1 <= msg1_line1;
                    current_line2 <= msg1_line2;
                WHEN 2 =>
                    current_line1 <= msg2_line1;
                    current_line2 <= msg2_line2;
                WHEN OTHERS =>
                    current_line1 <= msg0_line1;
                    current_line2 <= msg0_line2;
            END CASE;
        ELSIF rising_edge(clock) THEN
            CASE state IS
                -- Inicialização do LCD
                WHEN s1 =>
                    LCD_DATA <= initcode(count);
                    LCD_EN <= '1';
                    LCD_RS <= '0';
                    LCD_RW <= '0';
                    state <= s2;
                WHEN s2 =>
                    LCD_EN <= '0';
                    count <= count + 1;
                    IF count + 1 <= 7 THEN
                        state <= s1;
                    ELSE
                        state <= s10;
                    END IF;
                -- Move cursor para linha 1
                WHEN s10 =>
                    LCD_DATA <= x"80"; -- Início da linha 1
                    LCD_EN <= '1';
                    LCD_RS <= '0';
                    LCD_RW <= '0';
                    state <= s11;
                WHEN s11 =>
                    LCD_EN <= '0';
                    count <= 1;
                    state <= s12;
                -- Escreve linha 1
                WHEN s12 =>
                    LCD_DATA <= current_line1(count);
                    LCD_EN <= '1';
                    LCD_RS <= '1';
                    LCD_RW <= '0';
                    state <= s13;
                WHEN s13 =>
                    LCD_EN <= '0';
                    count <= count + 1;
                    IF count + 1 <= 16 THEN
                        state <= s12;
                    ELSE
                        state <= s20;
                    END IF;
                -- Move cursor para linha 2
                WHEN s20 =>
                    LCD_DATA <= x"C0"; -- Início da linha 2
                    LCD_EN <= '1';
                    LCD_RS <= '0';
                    LCD_RW <= '0';
                    state <= s21;
                WHEN s21 =>
                    LCD_EN <= '0';
                    count <= 1;
                    state <= s22;
                -- Escreve linha 2
                WHEN s22 =>
                    LCD_DATA <= current_line2(count);
                    LCD_EN <= '1';
                    LCD_RS <= '1';
                    LCD_RW <= '0';
                    state <= s23;
                WHEN s23 =>
                    LCD_EN <= '0';
                    count <= count + 1;
                    IF count + 1 <= 16 THEN
                        state <= s22;
                    ELSE
                        state <= s24;
                    END IF;
                -- Fim
                WHEN s24 =>
                    state <= s24;
                WHEN OTHERS =>
                    state <= s24;
            END CASE;
        END IF;
    END PROCESS;
 
 
    -- Divisor de clock
    ClockDivide: PROCESS (Clk50Mhz, internal_reset)
    BEGIN
        IF internal_reset = '1' THEN
            clockticks <= 0;
            clock <= '0';
        ELSIF rising_edge(Clk50Mhz) THEN
            IF clockticks < max THEN
                clockticks <= clockticks + 1;
            ELSE
                clockticks <= 0;
            END IF;
            IF clockticks < half THEN
                clock <= '0';
            ELSE
                clock <= '1';
            END IF;
        END IF;
    END PROCESS;
END FSMD;