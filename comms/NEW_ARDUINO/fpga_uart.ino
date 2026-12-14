/* UART link between an Arduino Mega and the FPGA (Cmod A7-35T)

You type RPM in the Serial Monitor. The Arduino converts it to the electrical frequency of the
sine wave (f = RPM * POLE_PAIRS / 60) and sends it to the FPGA in units of 0.1 Hz.
The FPGA reports its current frequency back, and the Arduino converts it to RPM for the console.

Arduino -> FPGA (5 bytes):  0xA5, CMD, DATA_H, DATA_L, CHECKSUM
FPGA -> Arduino (5 bytes):  0x5A, ID,  DATA_H, DATA_L, CHECKSUM
CHECKSUM = XOR of the first four bytes
CMD / ID: 0x01 = frequency (signed, 0.1 Hz units), 0x02 = Kp (unsigned), 0x03 = Ki (unsigned)
The FPGA sends frequency, Kp and Ki by itself about every 50 ms.

Wiring: Arduino TX1 (pin 18) -> level shifter -> FPGA RX, FPGA TX -> Arduino RX1 (pin 19), GND to GND.
*/

#define CMD_REF 0x01
#define CMD_KP  0x02
#define CMD_KI  0x03

const uint8_t HDR_CMD = 0xA5;    // Arduino -> FPGA
const uint8_t HDR_RPL = 0x5A;    // FPGA -> Arduino

// ---- motor settings: PLACEHOLDERS, set these to your motor --------------------------
const long POLE_PAIRS = 7;       // electrical periods per mechanical revolution (your motor: 6)
const long MAX_RPM    = 20000;   // safe maximum speed
// must equal MAX_FREQ in rpm_link.vhd (20000 for 20000 RPM and 6 pole pairs); has to stay below 32768
const long MAX_FREQ   = (MAX_RPM * POLE_PAIRS) / 6;
// --------------------------------------------------------------------------------------

int16_t  refRpm = 0, refFreq = 0;       // what you typed (RPM) and what is sent (0.1 Hz)
int16_t  measFreq = 0;                  // what the FPGA reports (0.1 Hz)
uint16_t kpSet = 150, kiSet = 20;
uint16_t kpFpga = 0, kiFpga = 0;

String line;
uint8_t rxBuf[5];
uint8_t rxIdx = 0;
unsigned long lastRxUs = 0;
unsigned long lastRef = 0, lastCfg = 0, lastPrint = 0;

// RPM -> electrical frequency in 0.1 Hz units: RPM * pole_pairs / 60 * 10 = RPM * pole_pairs / 6 (rounded)
int16_t rpmToFreq(long rpm) {
  long n = rpm * POLE_PAIRS;
  return (int16_t)((n >= 0 ? n + 3 : n - 3) / 6);
}

// electrical frequency in 0.1 Hz units -> RPM (rounded)
long freqToRpm(long f) {
  long n = f * 6;
  return (n >= 0 ? n + POLE_PAIRS / 2 : n - POLE_PAIRS / 2) / POLE_PAIRS;
}

void sendPacket(uint8_t cmd, uint16_t value) {
  uint8_t hi = value >> 8;
  uint8_t lo = value & 0xFF;
  Serial1.write(HDR_CMD);
  Serial1.write(cmd);
  Serial1.write(hi);
  Serial1.write(lo);
  Serial1.write((uint8_t)(HDR_CMD ^ cmd ^ hi ^ lo));
}

// accepts only an optional sign followed by 1-6 digits; anything else is rejected
bool parseNumber(const String &s, long &out) {
  if (s.length() == 0 || s.length() > 6) return false;
  unsigned i = (s[0] == '-' || s[0] == '+') ? 1 : 0;
  if (i >= s.length()) return false;
  for (; i < s.length(); i++) {
    if (!isDigit(s[i])) return false;
  }
  out = s.toInt();
  return true;
}

void handleLine() {
  line.trim();
  long v;
  if (line.startsWith("ref ") && parseNumber(line.substring(4), v)) {
    refRpm  = constrain(v, -MAX_RPM, MAX_RPM);
    refFreq = rpmToFreq(refRpm);
    sendPacket(CMD_REF, (uint16_t)refFreq);
    Serial.print("Reference set to ");
    Serial.print(refRpm);
    Serial.print(" RPM = ");
    Serial.print(refFreq / 10.0, 1);
    Serial.println(" Hz");
  } else if (line.startsWith("kp ") && parseNumber(line.substring(3), v) && v >= 0 && v <= 65535) {
    kpSet = v;
    sendPacket(CMD_KP, kpSet);
    Serial.print("Kp set to ");
    Serial.println(kpSet);
  } else if (line.startsWith("ki ") && parseNumber(line.substring(3), v) && v >= 0 && v <= 65535) {
    kiSet = v;
    sendPacket(CMD_KI, kiSet);
    Serial.print("Ki set to ");
    Serial.println(kiSet);
  } else {
    Serial.println("Invalid input. Commands:");
    Serial.println("  ref <rpm>   (-MAX_RPM to MAX_RPM)");
    Serial.println("  kp <value>  (0 to 65535)");
    Serial.println("  ki <value>  (0 to 65535)");
  }
}

void console() {
  while (Serial.available()) {
    char c = Serial.read();
    if (c == '\n' || c == '\r') {
      if (line.length() > 0) handleLine();
      line = "";
    } else if (line.length() < 12) {
      line += c;
    }
  }
}

void fpga() {
  if (rxIdx > 0 && micros() - lastRxUs > 5000) rxIdx = 0;   // frame stalled: start over
  while (Serial1.available()) {
    uint8_t b = Serial1.read();
    lastRxUs = micros();
    if (rxIdx == 0 && b != HDR_RPL) continue;               // wait for header
    rxBuf[rxIdx++] = b;
    if (rxIdx == 5) {
      rxIdx = 0;
      if ((uint8_t)(rxBuf[0] ^ rxBuf[1] ^ rxBuf[2] ^ rxBuf[3]) == rxBuf[4]) {
        uint16_t v = ((uint16_t)rxBuf[2] << 8) | rxBuf[3];
        switch (rxBuf[1]) {
          case CMD_REF: measFreq = (int16_t)v; break;
          case CMD_KP:  kpFpga = v; break;
          case CMD_KI:  kiFpga = v; break;
        }
      }
    }
  }
}

void setup() {
  Serial.begin(115200);
  Serial1.begin(115200);
  delay(100);
  Serial.println("Enter: ref <rpm>, kp <value>, ki <value>");
}

void loop() {
  console();
  fpga();

  // heartbeat: keeps the FPGA watchdog fed (it zeroes the reference after 200 ms of silence)
  if (millis() - lastRef >= 50) {
    lastRef = millis();
    sendPacket(CMD_REF, (uint16_t)refFreq);
  }

  // if the FPGA reports different gains (e.g. it was reprogrammed), send ours again
  if (millis() - lastCfg >= 500) {
    lastCfg = millis();
    if (kpFpga != kpSet) sendPacket(CMD_KP, kpSet);
    if (kiFpga != kiSet) sendPacket(CMD_KI, kiSet);
  }

  if (millis() - lastPrint >= 500) {
    lastPrint = millis();
    Serial.print("ref=");   Serial.print(refRpm);
    Serial.print(" RPM  meas="); Serial.print(freqToRpm(measFreq));
    Serial.print(" RPM (");      Serial.print(measFreq / 10.0, 1);
    Serial.print(" Hz) | Kp set="); Serial.print(kpSet);
    Serial.print(" FPGA=");         Serial.print(kpFpga);
    Serial.print(" | Ki set=");     Serial.print(kiSet);
    Serial.print(" FPGA=");         Serial.println(kiFpga);
  }
}
