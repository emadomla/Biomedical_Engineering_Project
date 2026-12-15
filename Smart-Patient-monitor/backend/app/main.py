"""
=====================================================================================
 PROJECT: Smart Patient Monitor - Secure FastAPI Backend
 FEATURE: Encrypted Telemetry Receiver with Constant-Time API Key Authentication
=====================================================================================

 1. AUTHENTICATION (X-API-Key Header):
    - Protected routes require an 'X-API-Key' header containing our shared secret.
    - Missing or incorrect headers immediately return HTTP 401 Unauthorized.
    - 'secrets.compare_digest' prevents timing attacks.

 2. CONFIGURATION VIA .env FILE:
    - Set 'ESP32_API_KEY' in 'backend/.env' (defaults to 'bme_secret_esp32_key_2026').

 3. RUNNING WITH HTTPS:
    - Generate local certs: python generate_cert.py
    - Launch: uvicorn app.main:app --host 0.0.0.0 --port 8000 --ssl-keyfile key.pem --ssl-certfile cert.pem
=====================================================================================
"""

import logging
import math
import os
import secrets
from datetime import datetime, timezone
from pathlib import Path
from typing import Annotated

from fastapi import Depends, FastAPI, HTTPException, Query, Request, Security, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import APIKeyHeader
from pydantic import BaseModel, ConfigDict, Field, field_validator
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from .database import Base, engine, get_db
from .models import Measurement, VitalReading

# -----------------------------------------------------------------------------------
# In-memory storage for the latest measurement
# -----------------------------------------------------------------------------------
latest_measurement: dict | None = None

# -----------------------------------------------------------------------------------
# 1. Logging Setup (Formats logs with timestamps and severity levels)
# -----------------------------------------------------------------------------------
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger("SmartPatientMonitor.Security")

# -----------------------------------------------------------------------------------
# 2. Environment Variables (.env) Loading
# -----------------------------------------------------------------------------------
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
# 3. Database & FastAPI Application Initialization
# -----------------------------------------------------------------------------------
# Creates missing tables without deleting or replacing existing SQLite tables.
Base.metadata.create_all(bind=engine)

app = FastAPI(
    title="Smart Patient Monitor API (Secure)",
    version="1.0.0",
    description=(
        "Secure Biomedical Telemetry API for ESP32 with HTTPS, API Key Authentication, "
        "and SQLite persistence."
    ),
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Define the security scheme: expects a header named 'X-API-Key'
api_key_header = APIKeyHeader(name="X-API-Key", auto_error=False)


# -----------------------------------------------------------------------------------
# 4. Security Dependency: API Key Verification Function
# -----------------------------------------------------------------------------------
def verify_api_key(request: Request, api_key: str = Security(api_key_header)) -> str:
    """
    FastAPI Dependency that checks every incoming request for a valid 'X-API-Key'.
    Uses secrets.compare_digest() for constant-time comparison to prevent timing attacks.
    """
    client_ip = request.client.host if request.client else "unknown"

    if not api_key:
        logger.warning(
            f"[SECURITY AUDIT] Unauthorized attempt: Missing 'X-API-Key' header from IP: {client_ip} "
            f"on path: {request.url.path}"
        )
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing 'X-API-Key' authentication header.",
        )

    if not secrets.compare_digest(api_key, EXPECTED_API_KEY):
        masked_key = api_key[:3] + "..." if len(api_key) > 3 else "***"
        logger.warning(
            f"[SECURITY AUDIT] Unauthorized attempt: Invalid API key ('{masked_key}') "
            f"from IP: {client_ip} on path: {request.url.path}"
        )
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid 'X-API-Key' authentication credential.",
        )

    return api_key


# -----------------------------------------------------------------------------------
# 5. Data Validation Schemas (Pydantic Models)
# -----------------------------------------------------------------------------------
class MeasurementInput(BaseModel):
    """
    Validates incoming JSON telemetry sent from the ESP32 or simulator on /api/v1/measurements.
    """

    model_config = ConfigDict(str_strip_whitespace=True)

    device_id: str = Field(default="esp32-01", min_length=1, max_length=64)
    heart_rate_bpm: int = Field(ge=0, le=300)
    spo2_percent: float | None = Field(default=None, ge=0, le=100, allow_inf_nan=False)
    ir: int = Field(default=0, ge=0, le=4_294_967_295)
    red: int = Field(default=0, ge=0, le=4_294_967_295)
    ecg: list[int] = Field(default_factory=list, max_length=5000)


class VitalPacketInput(BaseModel):
    """
    Payload sent by the ESP32/MAX30102 sketch on /api/vitals.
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


# -----------------------------------------------------------------------------------
# 6. API Endpoints
# -----------------------------------------------------------------------------------
@app.get("/")
def home():
    """Public welcome route showing API security status and docs."""
    return {
        "message": "Smart Patient Monitor Backend is running securely",
        "https_enabled": True,
        "auth_required": "X-API-Key header required on protected /api/* routes",
        "docs": "/docs",
        "esp32_endpoint": "POST /api/vitals",
    }


@app.get("/health")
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


@app.post("/api/vitals", status_code=201, dependencies=[Depends(verify_api_key)])
def receive_vitals(
    packet: VitalPacketInput,
    db: Session = Depends(get_db),
):
    """PROTECTED ENDPOINT: Saves ESP32/MAX30102 vital packets to SQLite and updates latest telemetry."""
    global latest_measurement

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

    latest_measurement = {
        "device_id": reading.device_id,
        "heart_rate_bpm": reading.bpm,
        "spo2_percent": float(reading.spo2) if reading.spo2 is not None else None,
        "ir": reading.ir,
        "red": reading.red,
        "ecg": reading.ecg_samples,
        "server_timestamp": datetime.now(timezone.utc).isoformat(),
    }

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


@app.get("/api/vitals", dependencies=[Depends(verify_api_key)])
def list_vitals(
    device_id: Annotated[str | None, Query(min_length=1, max_length=64)] = None,
    limit: int = Query(default=100, ge=1, le=500),
    db: Session = Depends(get_db),
):
    """PROTECTED ENDPOINT: Lists stored vital readings from SQLite."""
    query = db.query(VitalReading)

    if device_id is not None:
        query = query.filter(VitalReading.device_id == device_id)

    records = query.order_by(VitalReading.id.desc()).limit(limit).all()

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


@app.post("/api/v1/measurements", dependencies=[Depends(verify_api_key)])
def receive_measurement(
    measurement: MeasurementInput,
    request: Request,
    db: Session = Depends(get_db),
):
    """
    PROTECTED ENDPOINT: Receives authenticated vital signs from the ESP32,
    logs sleep/telemetry state, stores in SQLite, and updates latest_measurement.
    """
    global latest_measurement
    client_ip = request.client.host if request.client else "unknown"

    if measurement.heart_rate_bpm == 0 and (
        measurement.spo2_percent == 0.0 or measurement.spo2_percent is None
    ):
        logger.info(
            f"[PATIENT MONITOR] Device '{measurement.device_id}' (IP: {client_ip}) "
            f"entered DEEP SLEEP (Sensors detached / idle)."
        )
    else:
        logger.info(
            f"[TELEMETRY] Verified data from device '{measurement.device_id}' "
            f"(IP: {client_ip}) -> Heart Rate: {measurement.heart_rate_bpm} BPM | "
            f"SpO2: {measurement.spo2_percent}%"
        )

    record = Measurement(
        device_id=measurement.device_id,
        heart_rate_bpm=measurement.heart_rate_bpm,
        spo2_percent=(
            measurement.spo2_percent if measurement.spo2_percent is not None else 0.0
        ),
    )

    try:
        db.add(record)
        db.commit()
        db.refresh(record)
    except SQLAlchemyError as exc:
        db.rollback()
        logger.exception("Failed to save measurement")
        raise HTTPException(
            status_code=503,
            detail="The measurement could not be saved to the database",
        ) from exc

    measurement_dict = measurement.model_dump()
    latest_measurement = {
        **measurement_dict,
        "server_timestamp": datetime.now(timezone.utc).isoformat(),
    }

    return {
        "status": "received",
        "message": "Measurement received and authenticated successfully",
        "data": {
            **measurement_dict,
            "id": record.id,
            "created_at": record.created_at,
        },
    }


@app.get("/api/v1/measurements", dependencies=[Depends(verify_api_key)])
def list_measurements(
    device_id: Annotated[str | None, Query(min_length=1, max_length=64)] = None,
    limit: int = Query(default=100, ge=1, le=500),
    db: Session = Depends(get_db),
):
    """PROTECTED ENDPOINT: Lists stored measurements from SQLite."""
    query = db.query(Measurement)
    if device_id is not None:
        query = query.filter(Measurement.device_id == device_id)

    records = query.order_by(Measurement.id.desc()).limit(limit).all()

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
    }


@app.get("/api/v1/measurements/latest", dependencies=[Depends(verify_api_key)])
def get_latest_measurement():
    """
    PROTECTED ENDPOINT: Returns the latest recorded vital signs or no_data status.
    """
    if latest_measurement is None:
        return {"status": "no_data"}
    return latest_measurement
