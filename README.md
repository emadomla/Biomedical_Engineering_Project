# 🏥 Smart Patient Monitor

A real-time biomedical telemetry system built with **ESP32**, **FastAPI (HTTPS + API Key Auth)**, and a **Flutter Android Mobile Dashboard** for continuous monitoring of **ECG**, **Heart Rate (BPM)**, and **SpO₂ (%)**.

---

## ✨ Key Features

- **Real-Time ECG & Vitals:** 100 Hz ECG sampling (batched every 250 ms) with electrode lead-off detection (`-1` flag) and MAX30102 pulse oximetry.
- **Power-Aware ESP32 Firmware:** Dynamic Wi-Fi power management (5 s idle timeout) and `ext0` Deep Sleep after 2 minutes of inactivity, waking automatically on `GPIO 27` (`LOW`).
- **Secure FastAPI Backend:** TLS/HTTPS encryption (`cert.pem` / `key.pem`) with constant-time `X-API-Key` authentication (`secrets.compare_digest`).
- **Medical Dark-Mode Mobile App:** Live scrolling `fl_chart` ECG waveform, lead-off warning banner, heart rate & SpO₂ cards, and in-app server IP / API key configuration.

---

## 🏗️ Repository Structure

```text
├── firmware/
│   └── esp32_test_sender/
│       └── esp32_test_sender.ino      # ESP32 firmware (AD8232 + MAX30102 + Deep Sleep)
├── Smart-Patient-monitor/
│   ├── backend/
│   │   ├── app/main.py                # Secure FastAPI server (HTTPS + X-API-Key)
│   │   └── generate_cert.py           # Self-signed SSL certificate generator
│   └── mobile/
│       ├── lib/services/vitals_service.dart   # Polling & state management
│       ├── lib/screens/dashboard_screen.dart  # Medical dark-mode UI
│       └── build/app/outputs/flutter-apk/app-release.apk
└── README.md
```

---

## 🔌 Hardware Pinout (ESP32)

| Sensor | Signal | ESP32 GPIO | Notes |
| :--- | :--- | :--- | :--- |
| **AD8232 ECG** | `OUTPUT` | `GPIO 34` | 12-bit ADC (`ADC_11db`) |
| **AD8232 ECG** | `LO+` | `GPIO 32` | Lead-off detect (+) |
| **AD8232 ECG** | `LO-` | `GPIO 33` | Lead-off detect (-) |
| **MAX30102** | `SDA` | `GPIO 21` | I2C Data |
| **MAX30102** | `SCL` | `GPIO 22` | I2C Clock |
| **MAX30102** | `INT` | `GPIO 27` | `ext0` Deep Sleep Wake (`LOW`) |

---

## 🚀 Quick Start

### 1. Backend (FastAPI + HTTPS)
```powershell
cd Smart-Patient-monitor\backend
..\.venv\Scripts\python.exe generate_cert.py
..\.venv\Scripts\uvicorn.exe app.main:app --host 0.0.0.0 --port 8000 --ssl-keyfile key.pem --ssl-certfile cert.pem
```

### 2. ESP32 Firmware
1. Open `firmware/esp32_test_sender/esp32_test_sender.ino` in Arduino IDE.
2. Set `WIFI_SSID`, `WIFI_PASS`, and `SERVER_URL` (`https://<YOUR_PC_IP>:8000/api/v1/measurements`).
3. Flash to your ESP32.

### 3. Android Mobile App
- Download `app-release.apk` from the **Releases** section on the right, install it on Android, and tap the **Settings** icon to enter your PC's local IP and `X-API-Key`.
- Or build from source:
  ```powershell
  cd Smart-Patient-monitor\mobile
  flutter pub get
  flutter build apk --release
  ```

---

## 📡 API Endpoints

| Method | Endpoint | Auth | Description |
| :--- | :--- | :--- | :--- |
| `GET` | `/health` | Public | Server health check |
| `POST` | `/api/v1/measurements` | `X-API-Key` | Receive ESP32 telemetry batch |
| `GET` | `/api/v1/measurements/latest` | `X-API-Key` | Fetch latest telemetry + UTC timestamp |
