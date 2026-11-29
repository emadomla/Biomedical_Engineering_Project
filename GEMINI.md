# Smart Patient Monitor — Project Rules

## Repository Structure
- `firmware/esp32_test_sender/esp32_test_sender.ino` — Teammate's ESP32 firmware (AD8232 ECG + MAX30102 + Deep Sleep).
- `Smart-Patient-monitor/backend/` — Secure Python FastAPI server (HTTPS + `X-API-Key` auth).
- `Smart-Patient-monitor/mobile/` — Flutter mobile application (to be built).

## Strict Guardrails
1. **Security Preservation:** Never remove or weaken `X-API-Key` authentication (`secrets.compare_digest`), HTTPS/SSL configuration (`cert.pem`/`key.pem`), or `.env` loading in `Smart-Patient-monitor/backend/app/main.py`.
2. **Firmware Rebuild:** `firmware/esp32_test_sender/esp32_test_sender.ino` may be rebuilt cleanly from scratch using the exact hardware pins (`ECG_PIN=34`, `LO_PLUS=32`, `LO_MINUS=33`, `SDA=21`, `SCL=22`, `WAKE_PIN=27`) and matching `MeasurementInput` in `main.py`.
3. **Separation of Concerns (Flutter):** Keep networking/polling/state in `Smart-Patient-monitor/mobile/lib/services/` and UI widgets in `Smart-Patient-monitor/mobile/lib/screens/`. Never mix HTTP calls inside UI widget files.
4. **Telemetry Edge Cases:**
   - An ECG sample of `-1` means electrode lead-off (`LO+` or `LO-` triggered) — display a clear warning and do not plot `-1` as a normal voltage spike.
   - `heart_rate_bpm == 0` or `spo2_percent == null`/`0` means finger removed or device in deep sleep — display `--` and show a Standby/Deep Sleep status badge.
5. **Quota & Scope Discipline:** Modify only the exact files named in the prompt. Do not refactor unrelated files or run infinite retry loops.
