#include <DHT.h>

// --- Configuração do DHT11 ---
#define DHTPIN 2
#define DHTTYPE DHT11
DHT dht(DHTPIN, DHTTYPE);

// --- UART do FPGA (Serial1 no Mega) ---
#define UART_BAUD 115200
#define TIMEOUT_FPGA 1000  // tempo máximo de espera (ms)

void setup() {
  Serial.begin(115200);    // Debug no PC
  Serial1.begin(UART_BAUD); // Comunicação com FPGA
  dht.begin();

  Serial.println("Sistema iniciado! Esperando dados do FPGA e lendo sensor local...");
}

void enviarDadosArduino(float umid, float temp) {
  byte hum_int  = (byte)umid;
  byte hum_dec  = (byte)((umid - hum_int) * 10);   // 1 casa decimal
  byte temp_int = (byte)temp;
  byte temp_dec = (byte)((temp - temp_int) * 10);
  byte checksum = hum_int + hum_dec + temp_int + temp_dec;

  // --- Envia pacote de 5 bytes para o FPGA ---
  Serial1.write(hum_int);
  Serial1.write(hum_dec);
  Serial1.write(temp_int);
  Serial1.write(temp_dec);
  Serial1.write(checksum);
}

void loop() {
  unsigned long inicio = millis();

  // --- 1. Espera dados do FPGA com timeout ---
  while (Serial1.available() < 5 && millis() - inicio < TIMEOUT_FPGA) {
    // aguarda dados ou até o timeout
  }

  if (Serial1.available() >= 5) {
    // --- Dados recebidos do FPGA ---
    byte hum_fpga_int  = Serial1.read();
    byte hum_fpga_dec  = Serial1.read();
    byte temp_fpga_int = Serial1.read();
    byte temp_fpga_dec = Serial1.read();
    byte checksum      = Serial1.read();

    // Verificação de checksum
    byte soma = hum_fpga_int + hum_fpga_dec + temp_fpga_int + temp_fpga_dec;
    bool valido = (soma == checksum);

    // Leitura local
    float hum_local  = dht.readHumidity();
    float temp_local = dht.readTemperature();

    if (isnan(hum_local) || isnan(temp_local)) {
      Serial.println("Erro ao ler o sensor local!");
      return;
    }

    float hum_fpga  = hum_fpga_int + (hum_fpga_dec / 10.0);
    float temp_fpga = temp_fpga_int + (temp_fpga_dec / 10.0);

    Serial.println("==== COMPARAÇÃO ====");
    Serial.print("FPGA - Umidade: ");
    Serial.print(hum_fpga);
    Serial.print(" % | Temperatura: ");
    Serial.print(temp_fpga);
    Serial.print(" °C ");
    Serial.println(valido ? "[OK]" : "[ERRO CHECKSUM]");

    Serial.print("ARDUINO - Umidade: ");
    Serial.print(hum_local);
    Serial.print(" % | Temperatura: ");
    Serial.print(temp_local);
    Serial.println(" °C");

    bool umidade_match = abs(hum_fpga - hum_local) <= 5.0;
    bool temp_match    = abs(temp_fpga - temp_local) <= 2.0;

    if (umidade_match && temp_match) {
      Serial.println("Leituras COINCIDENTES [✓]");
    } else {
      Serial.println("Leituras DIFERENTES [X]");
    }
    Serial.println();

    // --- Envia dados do Arduino para o FPGA ---
    enviarDadosArduino(hum_local, temp_local);

  } else {
    // --- FPGA não respondeu no tempo ---
    float hum_local  = dht.readHumidity();
    float temp_local = dht.readTemperature();

    if (isnan(hum_local) || isnan(temp_local)) {
      Serial.println("Erro ao ler o sensor local!");
      return;
    }

    Serial.println("==== SOMENTE LEITURA LOCAL ====");
    Serial.print("Umidade: ");
    Serial.print(hum_local);
    Serial.print(" % | Temperatura: ");
    Serial.print(temp_local);
    Serial.println(" °C");
    Serial.println();

    // --- Mesmo sem resposta do FPGA, envia dados locais ---
    enviarDadosArduino(hum_local, temp_local);
    //enviarDadosArduino(50, 20);
  }

  delay(2000); // DHT11 precisa de ~2s entre leituras
}
