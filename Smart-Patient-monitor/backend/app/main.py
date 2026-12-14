<<<<<<< HEAD
"""
=====================================================================================
 PROJECT: Smart Patient Monitor - Secure FastAPI Backend
 FEATURE: Encrypted Telemetry Receiver with Constant-Time API Key Authentication
=====================================================================================

 👋 HELLO TEAM / COLLABORATOR!
 This is the central backend server that receives live patient vital signs from our
 ESP32 hardware (or simulator).

 Here is a quick guide to how security and data processing work in this file:

 1. AUTHENTICATION (X-API-Key Header):
    - Every incoming request to '/api/v1/measurements' MUST include an 'X-API-Key'
      header containing our shared secret password.
    - If the header is missing or incorrect, FastAPI immediately returns:
        HTTP 401 Unauthorized
    - We use 'secrets.compare_digest' instead of '==' to compare the key. This prevents
      hackers from guessing our password by measuring CPU execution time (Timing Attack).

 2. CONFIGURATION VIA .env FILE:
    - You can set 'ESP32_API_KEY' in the 'backend/.env' file.
    - If no .env file exists, it defaults to: 'bme_secret_esp32_key_2026'

 3. RUNNING WITH HTTPS:
    - To run securely with SSL encryption, generate local certs with:
        python generate_cert.py
    - Then launch the server with:
        uvicorn app.main:app --host 0.0.0.0 --port 8000 --ssl-keyfile key.pem --ssl-certfile cert.pem
=====================================================================================
"""

import logging
import os
import secrets
from datetime import datetime, timezone
from pathlib import Path
from fastapi import FastAPI, Depends, HTTPException, Security, Request, status
from fastapi.security import APIKeyHeader
from pydantic import BaseModel, Field

# -----------------------------------------------------------------------------------
# In-memory storage for the latest measurement
# -----------------------------------------------------------------------------------
latest_measurement: dict | None = None
=======
import logging
import math
from typing import Annotated

from fastapi import Depends, FastAPI, HTTPException, Query
from pydantic import BaseModel, ConfigDict, Field, field_validator
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from .database import Base, engine, get_db
from .models import Measurement, VitalReading
>>>>>>> f9e7bd5 (Update Smart Patient Monitor backend and ESP32 integration)

# -----------------------------------------------------------------------------------
# 1. Logging Setup (Formats logs with timestamps and severity levels)
# -----------------------------------------------------------------------------------
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s"
)
logger = logging.getLogger("SmartPatientMonitor.Security")

<<<<<<< HEAD
# -----------------------------------------------------------------------------------
# 2. Environment Variables (.env) Loading
# -----------------------------------------------------------------------------------
# Attempts to load the secret API key from the local '.env' file if present
try:
    from dotenv import load_dotenv
    env_path = Path(__file__).resolve().parent.parent / ".env"
    if env_path.exists():
        load_dotenv(dotenv_path=env_path)
        logger.info(f"[CONFIG] Loaded secret configuration from: {env_path}")
    else:
        logger.info("[CONFIG] No .env file found. Using default development secret key.")
except ImportError:
    logger.info("[CONFIG] 'python-dotenv' not installed. Using default environment configuration.")

# Read the required API key (must match ESP32_API_KEY in ESP32 firmware)
EXPECTED_API_KEY = os.getenv("ESP32_API_KEY", "bme_secret_esp32_key_2026")

# -----------------------------------------------------------------------------------
# 3. FastAPI Application Initialization
# -----------------------------------------------------------------------------------
app = FastAPI(
    title="Smart Patient Monitor API (Secure)",
    version="0.2.0",
    description="Secure Biomedical Telemetry API for ESP32 with HTTPS and API Key Authentication."
=======
logger = logging.getLogger("smart_patient_monitor")

# Creates missing tables without deleting or replacing existing SQLite tables.
# For future changes to existing table structures, use Alembic migrations.
Base.metadata.create_all(bind=engine)

app = FastAPI(
    title="Smart Patient Monitor API",
    version="1.0.0",
    description=(
        "Receives ESP32/MAX30102 vital packets and stores them in SQLite. "
        "The /api/vitals route matches the supplied ESP32 firmware payload."
    ),
>>>>>>> f9e7bd5 (Update Smart Patient Monitor backend and ESP32 integration)
)

# Define the security scheme: expects a header named 'X-API-Key'
api_key_header = APIKeyHeader(name="X-API-Key", auto_error=False)


# -----------------------------------------------------------------------------------
# 4. Security Dependency: API Key Verification Function
# -----------------------------------------------------------------------------------
def verify_api_key(request: Request, api_key: str = Security(api_key_header)) -> str:
    """
    FastAPI Dependency that checks every incoming request for a valid 'X-API-Key'.
    
    Why use secrets.compare_digest()?
    Standard string comparison ('key1 == key2') stops checking at the first mismatched
    character, creating tiny variations in response time. Hackers can exploit this 
    (Timing Attacks) to guess keys character-by-character. 
    'compare_digest' always takes the exact same time regardless of matches!
    """
    client_ip = request.client.host if request.client else "unknown"

    # Case 1: Header was completely missing
    if not api_key:
        logger.warning(
            f"[SECURITY AUDIT] Unauthorized attempt: Missing 'X-API-Key' header from IP: {client_ip} "
            f"on path: {request.url.path}"
        )
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing 'X-API-Key' authentication header."
        )

    # Case 2: Header was provided, but does not match our secret key
    if not secrets.compare_digest(api_key, EXPECTED_API_KEY):
        masked_key = api_key[:3] + "..." if len(api_key) > 3 else "***"
        logger.warning(
            f"[SECURITY AUDIT] Unauthorized attempt: Invalid API key ('{masked_key}') "
            f"from IP: {client_ip} on path: {request.url.path}"
        )
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid 'X-API-Key' authentication credential."
        )

    # Success: Key is verified
    return api_key


# -----------------------------------------------------------------------------------
# 5. Data Validation Schema (Pydantic Model)
# -----------------------------------------------------------------------------------
class MeasurementInput(BaseModel):
<<<<<<< HEAD
    """
    Validates incoming JSON telemetry sent from the ESP32.
    If the ESP32 sends invalid data (e.g. heart rate > 300), FastAPI rejects it automatically.
    """
    device_id: str = Field(default="esp32-01", min_length=1, max_length=64)
    heart_rate_bpm: int = Field(ge=0, le=300)
    spo2_percent: float | None = Field(default=None, ge=0, le=100)
    ir: int = Field(default=0, ge=0)
    red: int = Field(default=0, ge=0)
    ecg: list[int] = Field(default_factory=list)
=======
    """Legacy schema retained for the original /api/v1/measurements endpoint."""
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    device_id: str = Field(min_length=1, max_length=64)
    heart_rate_bpm: int = Field(ge=0, le=300)
    spo2_percent: float = Field(ge=0, le=100, allow_inf_nan=False)


class VitalPacketInput(BaseModel):
    """Payload sent by the ESP32 sketch supplied in this conversation.

    device_id is optional for compatibility with the original sketch, which
    sends bpm/spo2/ir/red/ecg but does not include a device_id field.
    """
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    device_id: str = Field(default="esp32-001", min_length=1, max_length=64)
    bpm: int = Field(gt=0, le=300)
    spo2: int | None = Field(default=None, ge=0, le=100)
    ir: int = Field(ge=0, le=4_294_967_295)
    red: int = Field(ge=0, le=4_294_967_295)
    ecg: list[float] = Field(default_factory=list, max_length=5000)

    @field_validator("ecg")
    @classmethod
    def ecg_values_must_be_finite(cls, values: list[float]) -> list[float]:
        if any(not math.isfinite(value) for value in values):
            raise ValueError("ECG samples must be finite numbers")
        return values
>>>>>>> f9e7bd5 (Update Smart Patient Monitor backend and ESP32 integration)


# -----------------------------------------------------------------------------------
# 6. API Endpoints
# -----------------------------------------------------------------------------------

@app.get("/")
def home():
    """Public welcome route showing API security status."""
    return {
<<<<<<< HEAD
        "message": "Smart Patient Monitor Backend is running securely",
        "https_enabled": True,
        "auth_required": "X-API-Key header required on /api/v1/measurements"
=======
        "message": "Smart Patient Monitor Backend is running",
        "docs": "/docs",
        "esp32_endpoint": "POST /api/vitals",
>>>>>>> f9e7bd5 (Update Smart Patient Monitor backend and ESP32 integration)
    }


@app.get("/health")
<<<<<<< HEAD
def health_check():
    """Public health-check route (used by monitoring tools to check if backend is alive)."""
=======
def health_check(db: Session = Depends(get_db)):
    """Check both the API process and its database connection."""
    try:
        db.execute(text("SELECT 1"))
    except SQLAlchemyError as exc:
        logger.exception("Database health check failed")
        raise HTTPException(
            status_code=503,
            detail="Database is not available",
        ) from exc
    return {"status": "ok", "database": "ok"}


# ---------------------------------------------------------------------
# ESP32 endpoint: this is the endpoint the supplied firmware must call.
# Example: POST http://LAPTOP_IP:8000/api/vitals
# ---------------------------------------------------------------------
@app.post("/api/vitals", status_code=201)
def receive_vitals(
    packet: VitalPacketInput,
    db: Session = Depends(get_db),
):
    reading = VitalReading(
        device_id=packet.device_id,
        bpm=packet.bpm,
        spo2=packet.spo2,
        ir=packet.ir,
        red=packet.red,
        ecg_samples=packet.ecg,
    )

    try:
        db.add(reading)
        db.commit()
        db.refresh(reading)
    except SQLAlchemyError as exc:
        db.rollback()
        logger.exception("Failed to save ESP32 vital packet")
        raise HTTPException(
            status_code=503,
            detail="The reading could not be saved to the database",
        ) from exc

>>>>>>> f9e7bd5 (Update Smart Patient Monitor backend and ESP32 integration)
    return {
        "status": "received",
        "message": "Vital reading saved successfully",
        "data": {
            "id": reading.id,
            "device_id": reading.device_id,
            "bpm": reading.bpm,
            "spo2": reading.spo2,
            "ir": reading.ir,
            "red": reading.red,
            "ecg": reading.ecg_samples,
            "created_at": reading.created_at,
        },
    }


<<<<<<< HEAD
@app.post("/api/v1/measurements", dependencies=[Depends(verify_api_key)])
def receive_measurement(measurement: MeasurementInput, request: Request):
    """
    PROTECTED ENDPOINT: Receives authenticated vital signs from the ESP32.
    Only runs if 'verify_api_key' passes.
    """
    global latest_measurement
    client_ip = request.client.host if request.client else "unknown"

    # Check for sleep/shutdown notification sent by the ESP32
    if measurement.heart_rate_bpm == 0 and (measurement.spo2_percent == 0.0 or measurement.spo2_percent is None):
        logger.info(
            f"[PATIENT MONITOR] Device '{measurement.device_id}' (IP: {client_ip}) "
            f"entered DEEP SLEEP (Sensors detached / idle)."
        )
    else:
        logger.info(
            f"[TELEMETRY] Verified data from device '{measurement.device_id}' "
            f"(IP: {client_ip}) -> Heart Rate: {measurement.heart_rate_bpm} BPM | SpO2: {measurement.spo2_percent}%"
        )

    # Save measurement with server UTC timestamp
    measurement_dict = measurement.model_dump()
    latest_measurement = {
        **measurement_dict,
        "server_timestamp": datetime.now(timezone.utc).isoformat(),
=======
@app.get("/api/vitals")
def list_vitals(
    device_id: Annotated[str | None, Query(min_length=1, max_length=64)] = None,
    limit: int = Query(default=100, ge=1, le=500),
    db: Session = Depends(get_db),
):
    query = db.query(VitalReading)

    if device_id is not None:
        query = query.filter(VitalReading.device_id == device_id)

    records = (
        query.order_by(VitalReading.id.desc())
        .limit(limit)
        .all()
    )

    return {
        "count": len(records),
        "data": [
            {
                "id": record.id,
                "device_id": record.device_id,
                "bpm": record.bpm,
                "spo2": record.spo2,
                "ir": record.ir,
                "red": record.red,
                "ecg": record.ecg_samples,
                "created_at": record.created_at,
            }
            for record in records
        ],
    }


# ---------------------------------------------------------------------
# Original API kept so the existing Website/tests do not break.
# ---------------------------------------------------------------------
@app.post("/api/v1/measurements")
def receive_measurement(
    measurement: MeasurementInput,
    db: Session = Depends(get_db),
):
    record = Measurement(**measurement.model_dump())
    try:
        db.add(record)
        db.commit()
        db.refresh(record)
    except SQLAlchemyError as exc:
        db.rollback()
        logger.exception("Failed to save legacy measurement")
        raise HTTPException(
            status_code=503,
            detail="The measurement could not be saved to the database",
        ) from exc

    return {
        "status": "received",
        "message": "Measurement saved successfully",
        "data": {
            "id": record.id,
            "device_id": record.device_id,
            "heart_rate_bpm": record.heart_rate_bpm,
            "spo2_percent": record.spo2_percent,
            "created_at": record.created_at,
        },
    }


@app.get("/api/v1/measurements")
def list_measurements(
    device_id: Annotated[str | None, Query(min_length=1, max_length=64)] = None,
    limit: int = Query(default=100, ge=1, le=500),
    db: Session = Depends(get_db),
):
    query = db.query(Measurement)
    if device_id is not None:
        query = query.filter(Measurement.device_id == device_id)

    records = (
        query.order_by(Measurement.id.desc())
        .limit(limit)
        .all()
    )

    return {
        "count": len(records),
        "data": [
            {
                "id": record.id,
                "device_id": record.device_id,
                "heart_rate_bpm": record.heart_rate_bpm,
                "spo2_percent": record.spo2_percent,
                "created_at": record.created_at,
            }
            for record in records
        ],
>>>>>>> f9e7bd5 (Update Smart Patient Monitor backend and ESP32 integration)
    }

    # Return confirmation back to the ESP32
    return {
        "status": "received",
        "message": "Measurement received and authenticated successfully",
        "data": measurement_dict,
    }


@app.get("/api/v1/measurements/latest", dependencies=[Depends(verify_api_key)])
def get_latest_measurement():
    """
    PROTECTED ENDPOINT: Returns the latest recorded vital signs or no_data status.
    """
    if latest_measurement is None:
        return {"status": "no_data"}
    return latest_measurement
