#include <Arduino.h>

namespace {

constexpr uint32_t BRIDGE_BAUD = 115200;

void relay(Stream &source, Stream &destination) {
  while (source.available() > 0) {
    const int value = source.read();
    if (value < 0) {
      return;
    }

    destination.write(static_cast<uint8_t>(value));
  }
}

}  // namespace

void setup() {
  Serial.begin(BRIDGE_BAUD);
  Serial1.begin(BRIDGE_BAUD);
}

void loop() {
  relay(Serial, Serial1);
  relay(Serial1, Serial);
}
