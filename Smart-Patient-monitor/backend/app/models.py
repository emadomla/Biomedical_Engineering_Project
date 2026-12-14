from sqlalchemy import BigInteger, Column, DateTime, Float, Integer, JSON, String, func

from .database import Base


class Measurement(Base):
    """Original measurement table retained for compatibility with the old API."""
    __tablename__ = "measurements"

    id = Column(Integer, primary_key=True, index=True)
    device_id = Column(String(64), nullable=False, index=True)
    heart_rate_bpm = Column(Integer, nullable=False)
    spo2_percent = Column(Float, nullable=False)
    created_at = Column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.current_timestamp(),
    )


class VitalReading(Base):
    """One packet sent by the ESP32/MAX30102 firmware."""
    __tablename__ = "vital_readings"

    id = Column(Integer, primary_key=True, index=True)
    device_id = Column(String(64), nullable=False, index=True)
    bpm = Column(Integer, nullable=False)
    # The ESP32 sends JSON null while no valid SpO2 estimate is available.
    spo2 = Column(Integer, nullable=True)
    # MAX30102 raw FIFO averages are unsigned 32-bit values.
    ir = Column(BigInteger, nullable=False)
    red = Column(BigInteger, nullable=False)
    # The supplied firmware currently sends an empty list: "ecg": [].
    # This JSON column is ready for ECG batches when firmware supports them.
    ecg_samples = Column(JSON, nullable=False, default=list)
    created_at = Column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.current_timestamp(),
    )
