#include <WiFi.h>
#include <WiFiUdp.h>

const char* WIFI_NAME = "BLITZ29";
const int PORT = 4210;
const IPAddress BROADCAST(192, 168, 4, 255);

const int BUTTON_PIN = 0;
const int LED_PIN = 2;
const int FLEX_PIN = 34;

const unsigned long SEND_EVERY_MS = 20;

WiFiUDP udp;
unsigned long lastSend = 0;
int messageCount = 0;

int readFlex() {
  long total = 0;
  for (int i = 0; i < 8; i++) {
    total += analogRead(FLEX_PIN);
  }
  return total / 8;
}

void setup() {
  Serial.begin(115200);
  pinMode(BUTTON_PIN, INPUT_PULLUP);
  pinMode(LED_PIN, OUTPUT);

  WiFi.mode(WIFI_AP);
  bool ok = WiFi.softAP(WIFI_NAME);
  Serial.println(ok ? "Wi-Fi BLITZ29 is ready" : "Wi-Fi failed to start");

  udp.begin(PORT);
}

void loop() {
  if (millis() - lastSend < SEND_EVERY_MS) {
    return;
  }
  lastSend = millis();

  int flex = readFlex();
  int button = (digitalRead(BUTTON_PIN) == LOW) ? 1 : 0;
  float yaw = 0.0, pitch = 0.0, roll = 0.0;

  char message[64];
  snprintf(message, sizeof(message), "%d,%d,%.1f,%.1f,%.1f",
           flex, button, yaw, pitch, roll);

  udp.beginPacket(BROADCAST, PORT);
  udp.print(message);
  udp.endPacket();

  digitalWrite(LED_PIN, WiFi.softAPgetStationNum() > 0 ? HIGH : LOW);

  messageCount++;
  if (messageCount % 50 == 0) {
    Serial.println(message);
  }
}