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

## 🚀 Setup & Running Instructions

Make sure your **PC**, **ESP32**, and **Android phone** are all connected to the **same Wi-Fi network**.

### Step 1: Clone the Repository
```powershell
git clone https://github.com/emadomla/Biomedical_Engineering_Project.git
cd Biomedical_Engineering_Project
```

### Step 2: Start the FastAPI HTTPS Backend

#### One-Click Launcher (Windows — Recommended)
Double-click **`start_backend.bat`** (or run `.\start_backend.ps1` in PowerShell) from the repository root. It automatically:
- Creates the Python virtual environment and installs dependencies if missing
- Creates `backend\.env` and generates `cert.pem` / `key.pem` if missing
- Prints your PC's local IPv4 address(es) and default `X-API-Key`
- Starts the HTTPS FastAPI server on port `8000`

> **Firewall tip:** If your phone or ESP32 cannot reach port `8000`, allow Python / TCP port `8000` through Windows Defender Firewall on Private networks.

<details>
<summary>Manual Setup Steps (if you prefer running commands yourself)</summary>

1. **Create & activate a Python virtual environment** (skip if `.venv` already exists):
   ```powershell
   cd Smart-Patient-monitor
   python -m venv .venv
   .\.venv\Scripts\Activate.ps1
   pip install -r requiremens.txt
   ```
2. **Configure environment variables** (optional — defaults to `bme_secret_esp32_key_2026`):
   ```powershell
   cd backend
   copy .env.example .env
   ```
3. **Generate self-signed SSL certificates** (creates `cert.pem` and `key.pem`):
   ```powershell
   ..\.venv\Scripts\python.exe generate_cert.py
   ```
4. **Launch the HTTPS server on port `8000`:**
   ```powershell
   ..\.venv\Scripts\uvicorn.exe app.main:app --host 0.0.0.0 --port 8000 --ssl-keyfile key.pem --ssl-certfile cert.pem
   ```
5. **Find your PC's local IP address** (needed for the ESP32 and mobile app):
   ```powershell
   ipconfig
   ```
   Look for the **IPv4 Address** under your active Wi-Fi adapter (e.g., `192.168.1.50`).

</details>

---

### Step 3: Flash the ESP32 Firmware

1. Open `firmware/esp32_test_sender/esp32_test_sender.ino` in **Arduino IDE**.
2. Install the **SparkFun MAX3010x Pulse and Proximity Sensor Library** via Library Manager (provides `MAX30105.h` and `heartRate.h`).
3. Update lines 55–57 with your Wi-Fi credentials and PC's IPv4 address:
   ```cpp
   const char* WIFI_SSID  = "YOUR_WIFI_NAME";
   const char* WIFI_PASS  = "YOUR_WIFI_PASSWORD";
   const char* SERVER_URL = "https://YOUR_SERVER_IP:8000/api/v1/measurements";
   ```
4. Select your ESP32 board and COM port, click **Upload**, and open Serial Monitor at **`115200` baud** to verify Wi-Fi connection and HTTPS `POST 200` logs.

---

### Step 4: Install & Run the Android Mobile App

#### Option A — Install Pre-built APK (Fastest)
1. Go to the [**Releases**](https://github.com/emadomla/Biomedical_Engineering_Project/releases) page on GitHub and download `app-release.apk`.
2. Transfer it to your Android phone and install it (allow *Install unknown apps* if prompted).

#### Option B — Build & Run from Source (Flutter)
```powershell
cd Smart-Patient-monitor\mobile
flutter pub get
flutter run --release          # Or: flutter build apk --release
```

#### Configure the App on Your Phone
1. Open **Smart Patient Monitor** on your Android device.
2. Tap the **Settings (⚙️)** icon in the top-right header.
3. Enter your PC's **Server IP** (e.g., `192.168.1.50`) and **X-API-Key** (`bme_secret_esp32_key_2026`), then tap **Save**.
4. The app polls the backend every **300 ms** and renders the live ECG waveform, Heart Rate, and SpO₂.

---

### Step 5: Quick Test Without ESP32 Hardware (Optional)

You can simulate an incoming ESP32 packet from PowerShell while the backend is running to watch the mobile dashboard update immediately:

```powershell
curl.exe -k -X POST "https://127.0.0.1:8000/api/v1/measurements" `
  -H "X-API-Key: bme_secret_esp32_key_2026" `
  -H "Content-Type: application/json" `
  -d '{\"device_id\":\"esp32-01\",\"heart_rate_bpm\":76,\"spo2_percent\":98.0,\"ir\":51000,\"red\":47000,\"ecg\":[1800,1830,2350,1580,1810,1820,1840,2420,1540,1815]}'
```

---

## 🩺 Dashboard Status Indicators

| Indicator | Meaning |
| :--- | :--- |
| **Online** (Green) | Actively receiving fresh telemetry packets with valid heart rate |
| **Deep Sleep / Standby** (Amber) | `heart_rate_bpm == 0`, no data yet, or no fresh packet for >4 seconds |
| **Disconnected** (Red) | Cannot reach backend server or `X-API-Key` rejected (`401`) |
| **Electrodes Disconnected (Lead-Off)** | Incoming ECG batch contains `-1` (`LO+` or `LO-` triggered) |

---

## 📡 API Endpoints

| Method | Endpoint | Auth | Description |
| :--- | :--- | :--- | :--- |
| `GET` | `/health` | Public | Server health check |
| `POST` | `/api/v1/measurements` | `X-API-Key` | Receive ESP32 telemetry batch |
| `GET` | `/api/v1/measurements/latest` | `X-API-Key` | Fetch latest telemetry + UTC timestamp |
