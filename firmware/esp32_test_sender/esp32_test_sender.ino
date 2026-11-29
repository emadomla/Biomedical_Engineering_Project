/*
 * =====================================================================================
 *  PROJECT: Smart Patient Monitor - ESP32 Firmware
 *  HARDWARE: AD8232 ECG + MAX30102 Pulse Oximeter + Deep Sleep Power Management
 * =====================================================================================
 *
 *  Hardware Pinout:
 *  - AD8232 ECG:
 *      OUTPUT   = GPIO 34 (ADC1_CH6, 12-bit, ADC_11db attenuation)
 *      LO+      = GPIO 32 (Lead-off detect +)
 *      LO-      = GPIO 33 (Lead-off detect -)
 *  - MAX30102 Pulse Oximeter:
 *      SDA      = GPIO 21
 *      SCL      = GPIO 22
 *      INT/WAKE = GPIO 27 (RTC GPIO 17, ext0 wake-up source on LOW)
 *
 *  Core Logic:
 *  1. ECG sampled at 100 Hz (every 10 ms) into 25-sample batches (250 ms total batch).
 *     - If LO+ or LO- is HIGH, samples are recorded as -1.
 *  2. MAX30102 polled for IR and Red FIFO samples.
 *     - Finger detection threshold: IR > 25000.
 *     - Real-time beat detection and rolling average BPM via SparkFun heartRate algorithm.
 *  3. Dynamic Power & Sleep Management:
 *     - Wi-Fi powers ON only when finger is detected or ECG leads are connected.
 *     - Wi-Fi shuts OFF after 5 seconds of continuous inactivity (no finger and leads off).
 *     - ESP32 enters deep sleep (ext0 on GPIO 27 LOW) after 2 minutes of inactivity.
 *     - A graceful telemetry packet (BPM=0, SpO2=0.0) is transmitted before deep sleep.
 *  4. Telemetry transmitted over HTTPS using WiFiClientSecure with client.setInsecure()
 *     and constant-time matching header "X-API-Key: bme_secret_esp32_key_2026".
 * =====================================================================================
 */

#include <Wire.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <esp_sleep.h>
#include "MAX30105.h"
#include "heartRate.h"

// ==============================================================================
// 1. PIN DEFINITIONS & CONSTANTS
// ==============================================================================
// AD8232 ECG Pins
#define PIN_ECG_OUT             34
#define PIN_LO_PLUS             32
#define PIN_LO_MINUS            33

// MAX30102 I2C & Wakeup Pins
#define PIN_I2C_SDA             21
#define PIN_I2C_SCL             22
#define PIN_WAKE                27  // RTC GPIO 17 on ESP32

// Network & Backend Configuration
const char* WIFI_SSID         = "YOUR_WIFI_NAME";
const char* WIFI_PASS         = "YOUR_WIFI_PASSWORD";
const char* SERVER_URL        = "https://YOUR_SERVER_IP:8000/api/v1/measurements";
const char* API_KEY           = "bme_secret_esp32_key_2026";
const char* DEVICE_ID         = "esp32-01";

// Timing & Threshold Constants
#define ECG_SAMPLE_INTERVAL_MS  10UL       // 100 Hz ECG sampling (10 ms)
#define ECG_BATCH_SIZE          25         // 25 samples = 250 ms batch window
#define IR_FINGER_THRESHOLD     25000L     // Minimum IR value for finger presence
#define WIFI_IDLE_TIMEOUT_MS    5000UL     // 5 seconds of idle before Wi-Fi turns off
#define DEEP_SLEEP_TIMEOUT_MS   120000UL   // 2 minutes (120 seconds) before deep sleep

// ==============================================================================
// 2. HARDWARE INSTANCES & STATE VARIABLES
// ==============================================================================
MAX30105 particleSensor;

// ECG buffer and indexing
int ecgBatch[ECG_BATCH_SIZE];
uint8_t ecgSampleIndex = 0;
unsigned long lastEcgSampleTime = 0;

// Optical sensor readings
uint32_t latestIrValue = 0;
uint32_t latestRedValue = 0;
bool fingerDetected = false;
bool leadsConnected = false;

// Heart rate calculation (rolling average)
const byte RATE_SIZE = 4;
byte rates[RATE_SIZE];
byte rateSpot = 0;
long lastBeatTime = 0;
int currentBpm = 0;

// Power state tracking
bool isWifiConnected = false;
unsigned long lastActiveTime = 0;
unsigned long lastBatchSendTime = 0;

// ==============================================================================
// 3. WI-FI & POWER MANAGEMENT HELPERS
// ==============================================================================

/**
 * Turns on the Wi-Fi subsystem and connects to the specified AP.
 */
void enableWiFi() {
  if (isWifiConnected && WiFi.status() == WL_CONNECTED) {
    return;
  }

  Serial.println("[WIFI] Activating Wi-Fi module...");
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASS);

  unsigned long startAttempt = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - startAttempt < 8000) {
    delay(200);
    Serial.print(".");
  }

  if (WiFi.status() == WL_CONNECTED) {
    isWifiConnected = true;
    Serial.println("\n[WIFI] Connected. IP: " + WiFi.localIP().toString());
  } else {
    Serial.println("\n[WIFI] Connection failed or AP not reachable.");
    isWifiConnected = false;
  }
}

/**
 * Gracefully disconnects and powers down the Wi-Fi radio to conserve battery.
 */
void disableWiFi() {
  if (!isWifiConnected && WiFi.status() != WL_CONNECTED) {
    return;
  }

  Serial.println("[WIFI] Inactivity detected. Powering down Wi-Fi modem...");
  WiFi.disconnect(true);
  WiFi.mode(WIFI_OFF);
  isWifiConnected = false;
}

// ==============================================================================
// 4. SECURE HTTPS TELEMETRY SENDER
// ==============================================================================

/**
 * Transmits telemetry payload matching the FastAPI MeasurementInput schema.
 */
bool sendTelemetryPayload(int bpm, bool isGracefulSleep, uint32_t irVal, uint32_t redVal, const int* ecgData, size_t ecgLen) {
  if (WiFi.status() != WL_CONNECTED) {
    enableWiFi();
    if (WiFi.status() != WL_CONNECTED) {
      Serial.println("[HTTPS] Cannot transmit: Wi-Fi offline.");
      return false;
    }
  }

  WiFiClientSecure client;
  client.setInsecure(); // Permits self-signed certificates without CA root chain

  HTTPClient http;
  if (!http.begin(client, SERVER_URL)) {
    Serial.println("[HTTPS] Failed to initialize connection to server.");
    return false;
  }

  http.addHeader("Content-Type", "application/json");
  http.addHeader("X-API-Key", API_KEY);

  // Construct JSON payload
  // MeasurementInput:
  // device_id: str, heart_rate_bpm: int, spo2_percent: float | None, ir: int, red: int, ecg: list[int]
  String payload = "{";
  payload += "\"device_id\":\"" + String(DEVICE_ID) + "\",";
  payload += "\"heart_rate_bpm\":" + String(bpm) + ",";
  if (isGracefulSleep) {
    payload += "\"spo2_percent\":0.0,";
  } else {
    payload += "\"spo2_percent\":null,";
  }
  payload += "\"ir\":" + String(irVal) + ",";
  payload += "\"red\":" + String(redVal) + ",";
  payload += "\"ecg\":[";
  for (size_t i = 0; i < ecgLen; i++) {
    payload += String(ecgData[i]);
    if (i < ecgLen - 1) {
      payload += ",";
    }
  }
  payload += "]}";

  int httpCode = http.POST(payload);
  bool success = (httpCode == 200);

  if (success) {
    Serial.printf("[HTTPS] POST %d | BPM: %d | IR: %u | ECG samples: %d\n", httpCode, bpm, irVal, ecgLen);
  } else {
    Serial.printf("[HTTPS] POST Failed (%d): %s\n", httpCode, httpCode > 0 ? http.getString().c_str() : "Connection timeout");
  }

  http.end();
  return success;
}

/**
 * Prepares and enters ESP32 ext0 deep sleep.
 */
void enterDeepSleepSequence() {
  Serial.println("\n[SLEEP] 2 minutes of continuous inactivity reached.");
  Serial.println("[SLEEP] Transmitting graceful disconnect packet (BPM=0, SpO2=0.0)...");

  // Transmit graceful sleep state packet
  int emptyEcg[ECG_BATCH_SIZE] = {0};
  enableWiFi();
  sendTelemetryPayload(0, true, 0, 0, emptyEcg, ECG_BATCH_SIZE);

  // Power down Wi-Fi completely
  disableWiFi();

  // Arm ext0 RTC wake-up on MAX30102 INT line (GPIO 27) pulling LOW
  Serial.printf("[SLEEP] Arming ext0 wake-up on GPIO %d (LOW level)...\n", PIN_WAKE);
  esp_sleep_enable_ext0_wakeup((gpio_num_t)PIN_WAKE, 0);

  Serial.println("[SLEEP] Entering Deep Sleep. Goodnight!");
  Serial.flush();
  esp_deep_sleep_start();
}

// ==============================================================================
// 5. SETUP & SENSOR INITIALIZATION
// ==============================================================================
void setup() {
  Serial.begin(115200);
  delay(1000);

  Serial.println("\n=======================================================");
  Serial.println("  Smart Patient Monitor - ESP32 Telemetry Firmware     ");
  Serial.println("=======================================================");

  // Diagnose wake-up reason
  esp_sleep_wakeup_cause_t wakeupReason = esp_sleep_get_wakeup_cause();
  if (wakeupReason == ESP_SLEEP_WAKEUP_EXT0) {
    Serial.println("[WAKE] Woken up from Deep Sleep by MAX30102 INT (GPIO 27)!");
  } else {
    Serial.printf("[BOOT] Initial startup / power cycle (Cause: %d)\n", wakeupReason);
  }

  // Configure AD8232 ECG pins
  pinMode(PIN_LO_PLUS, INPUT);
  pinMode(PIN_LO_MINUS, INPUT);
  analogReadResolution(12);
  analogSetPinAttenuation(PIN_ECG_OUT, ADC_11db);

  // Configure MAX30102 Wake/INT pin with internal pull-up
  pinMode(PIN_WAKE, INPUT_PULLUP);

  // Initialize I2C communication
  Wire.begin(PIN_I2C_SDA, PIN_I2C_SCL);

  // Initialize MAX30102 sensor
  if (!particleSensor.begin(Wire, I2C_SPEED_FAST)) {
    Serial.println("[ERROR] MAX30102 was not detected. Check I2C wiring (SDA=21, SCL=22).");
  } else {
    Serial.println("[MAX30102] Sensor initialized successfully.");
    // Configure default sample settings: red/IR LEDs, 400Hz sample rate, 411us pulse width
    particleSensor.setup();
    particleSensor.setPulseAmplitudeRed(0x1F); // Low-to-medium power for red LED
    particleSensor.setPulseAmplitudeIR(0x1F);  // Low-to-medium power for IR LED
    particleSensor.setPulseAmplitudeGreen(0);  // Disable green LED
  }

  // Pre-fill ECG batch buffer
  for (int i = 0; i < ECG_BATCH_SIZE; i++) {
    ecgBatch[i] = -1;
  }

  lastActiveTime = millis();
}

// ==============================================================================
// 6. MAIN EXECUTION LOOP
// ==============================================================================
void loop() {
  unsigned long currentMillis = millis();

  // ----------------------------------------------------------------------------
  // A. MAX30102 Sampling & Beat Detection
  // ----------------------------------------------------------------------------
  latestIrValue = particleSensor.getIR();
  latestRedValue = particleSensor.getRed();

  if (latestIrValue > IR_FINGER_THRESHOLD) {
    fingerDetected = true;
    lastActiveTime = currentMillis;

    // Check for heart beat
    if (checkForBeat(latestIrValue)) {
      long delta = currentMillis - lastBeatTime;
      lastBeatTime = currentMillis;

      if (delta > 0) {
        float beatsPerMinute = 60000.0f / (float)delta;
        if (beatsPerMinute >= 20.0f && beatsPerMinute <= 255.0f) {
          rates[rateSpot++] = (byte)beatsPerMinute;
          rateSpot %= RATE_SIZE;

          int beatSum = 0;
          for (byte b = 0; b < RATE_SIZE; b++) {
            beatSum += rates[b];
          }
          currentBpm = beatSum / RATE_SIZE;
        }
      }
    }
  } else {
    fingerDetected = false;
    currentBpm = 0;
  }

  // ----------------------------------------------------------------------------
  // B. AD8232 ECG 100 Hz Sampling (every 10 ms)
  // ----------------------------------------------------------------------------
  if (currentMillis - lastEcgSampleTime >= ECG_SAMPLE_INTERVAL_MS) {
    lastEcgSampleTime = currentMillis;

    bool loPlus = (digitalRead(PIN_LO_PLUS) == HIGH);
    bool loMinus = (digitalRead(PIN_LO_MINUS) == HIGH);

    if (loPlus || loMinus) {
      // Lead off condition detected
      ecgBatch[ecgSampleIndex] = -1;
      leadsConnected = false;
    } else {
      // Leads connected, capture 12-bit ADC voltage sample
      ecgBatch[ecgSampleIndex] = analogRead(PIN_ECG_OUT);
      leadsConnected = true;
      lastActiveTime = currentMillis;
    }

    ecgSampleIndex++;

    // When 25 samples are collected (250 ms period)
    if (ecgSampleIndex >= ECG_BATCH_SIZE) {
      ecgSampleIndex = 0;

      // Check if patient is actively connected (either finger present or ECG leads on)
      if (fingerDetected || leadsConnected) {
        enableWiFi();
        sendTelemetryPayload(currentBpm, false, latestIrValue, latestRedValue, ecgBatch, ECG_BATCH_SIZE);
      }
    }
  }

  // ----------------------------------------------------------------------------
  // C. Inactivity and Sleep Timing Logic
  // ----------------------------------------------------------------------------
  unsigned long idleDuration = currentMillis - lastActiveTime;

  // 1. Idle Wi-Fi shutdown: turn OFF radio after 5 seconds without sensor contact
  if (!fingerDetected && !leadsConnected) {
    if (idleDuration >= WIFI_IDLE_TIMEOUT_MS && isWifiConnected) {
      disableWiFi();
    }

    // 2. Deep Sleep trigger: after 2 minutes of continuous inactivity
    if (idleDuration >= DEEP_SLEEP_TIMEOUT_MS) {
      enterDeepSleepSequence();
    }
  }

  delay(2); // Small yield to prevent FreeRTOS watchdog starvation
}
