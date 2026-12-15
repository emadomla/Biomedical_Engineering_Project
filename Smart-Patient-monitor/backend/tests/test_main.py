import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

from backend.app import main as main_module
from backend.app.database import Base, get_db
from backend.app.main import app

AUTH_HEADERS = {"X-API-Key": main_module.EXPECTED_API_KEY}


@pytest.fixture
def client(tmp_path):
    """Use a separate temporary SQLite file for every test."""
    db_path = (tmp_path / "test_smart_patient_monitor.db").as_posix()
    test_engine = create_engine(
        f"sqlite:///{db_path}",
        connect_args={"check_same_thread": False},
    )
    TestingSessionLocal = sessionmaker(
        bind=test_engine,
        autoflush=False,
        autocommit=False,
    )
    Base.metadata.create_all(bind=test_engine)

    def override_get_db():
        db = TestingSessionLocal()
        try:
            yield db
        finally:
            db.close()

    main_module.latest_measurement = None
    app.dependency_overrides[get_db] = override_get_db
    try:
        with TestClient(app) as test_client:
            yield test_client
    finally:
        main_module.latest_measurement = None
        app.dependency_overrides.pop(get_db, None)
        test_engine.dispose()


def esp32_packet(**overrides):
    # This matches the original ESP32 sketch, which has no device_id field.
    packet = {
        "bpm": 75,
        "spo2": 98,
        "ir": 90000,
        "red": 75000,
        "ecg": [],
    }
    packet.update(overrides)
    return packet


# Authentication tests


@pytest.mark.parametrize(
    "method,path,json_body",
    [
        ("POST", "/api/v1/measurements", {"device_id": "esp32-001", "heart_rate_bpm": 75, "spo2_percent": 98}),
        ("GET", "/api/v1/measurements", None),
        ("GET", "/api/v1/measurements/latest", None),
        ("POST", "/api/vitals", esp32_packet()),
        ("GET", "/api/vitals", None),
    ],
)
def test_protected_routes_reject_missing_or_invalid_api_key(client, method, path, json_body):
    missing_resp = client.request(method, path, json=json_body)
    assert missing_resp.status_code == 401

    invalid_resp = client.request(
        method,
        path,
        json=json_body,
        headers={"X-API-Key": "wrong_secret_key"},
    )
    assert invalid_resp.status_code == 401


# Original API regression tests


def test_valid_measurement(client):
    response = client.post(
        "/api/v1/measurements",
        headers=AUTH_HEADERS,
        json={"device_id": "esp32-001", "heart_rate_bpm": 75, "spo2_percent": 98},
    )
    assert response.status_code == 200
    assert response.json()["data"]["heart_rate_bpm"] == 75


def test_get_measurements_empty(client):
    response = client.get("/api/v1/measurements", headers=AUTH_HEADERS)
    assert response.status_code == 200
    assert response.json()["count"] == 0
    assert response.json()["data"] == []


def test_measurement_saved_and_returned(client):
    post = client.post(
        "/api/v1/measurements",
        headers=AUTH_HEADERS,
        json={"device_id": "esp32-001", "heart_rate_bpm": 75, "spo2_percent": 98},
    )
    assert post.status_code == 200
    get = client.get("/api/v1/measurements", headers=AUTH_HEADERS)
    assert get.status_code == 200
    assert get.json()["count"] == 1
    assert get.json()["data"][0]["device_id"] == "esp32-001"


def test_invalid_legacy_spo2(client):
    response = client.post(
        "/api/v1/measurements",
        headers=AUTH_HEADERS,
        json={"device_id": "esp32-001", "heart_rate_bpm": 75, "spo2_percent": 150},
    )
    assert response.status_code == 422


def test_invalid_legacy_heart_rate(client):
    response = client.post(
        "/api/v1/measurements",
        headers=AUTH_HEADERS,
        json={"device_id": "esp32-001", "heart_rate_bpm": -5, "spo2_percent": 98},
    )
    assert response.status_code == 422


def test_missing_legacy_heart_rate(client):
    response = client.post(
        "/api/v1/measurements",
        headers=AUTH_HEADERS,
        json={"device_id": "esp32-001", "spo2_percent": 98},
    )
    assert response.status_code == 422


def test_legacy_device_filter_and_limit(client):
    for device, bpm in [("esp32-001", 75), ("esp32-002", 80), ("esp32-001", 77)]:
        client.post(
            "/api/v1/measurements",
            headers=AUTH_HEADERS,
            json={"device_id": device, "heart_rate_bpm": bpm, "spo2_percent": 98},
        )
    response = client.get(
        "/api/v1/measurements",
        headers=AUTH_HEADERS,
        params={"device_id": "esp32-001", "limit": 1},
    )
    assert response.status_code == 200
    assert response.json()["count"] == 1


def test_latest_measurement_lifecycle(client):
    initial = client.get("/api/v1/measurements/latest", headers=AUTH_HEADERS)
    assert initial.status_code == 200
    assert initial.json() == {"status": "no_data"}

    post_m = client.post(
        "/api/v1/measurements",
        headers=AUTH_HEADERS,
        json={
            "device_id": "esp32-01",
            "heart_rate_bpm": 82,
            "spo2_percent": None,
            "ir": 55000,
            "red": 48000,
            "ecg": [2048, -1, 2100],
        },
    )
    assert post_m.status_code == 200

    latest_after_m = client.get("/api/v1/measurements/latest", headers=AUTH_HEADERS)
    assert latest_after_m.status_code == 200
    payload_m = latest_after_m.json()
    assert payload_m["device_id"] == "esp32-01"
    assert payload_m["heart_rate_bpm"] == 82
    assert payload_m["spo2_percent"] is None
    assert payload_m["ir"] == 55000
    assert payload_m["red"] == 48000
    assert payload_m["ecg"] == [2048, -1, 2100]
    assert "server_timestamp" in payload_m

    post_v = client.post(
        "/api/vitals",
        headers=AUTH_HEADERS,
        json=esp32_packet(device_id="esp32-002", bpm=74, spo2=97, ecg=[1900, 1950]),
    )
    assert post_v.status_code == 201

    latest_after_v = client.get("/api/v1/measurements/latest", headers=AUTH_HEADERS)
    assert latest_after_v.status_code == 200
    payload_v = latest_after_v.json()
    assert payload_v["device_id"] == "esp32-002"
    assert payload_v["heart_rate_bpm"] == 74
    assert payload_v["spo2_percent"] == 97.0
    assert payload_v["ecg"] == [1900, 1950]
    assert "server_timestamp" in payload_v


# ESP32-compatible API tests


def test_original_esp32_packet_without_device_id_is_saved(client):
    response = client.post("/api/vitals", headers=AUTH_HEADERS, json=esp32_packet())
    assert response.status_code == 201
    data = response.json()["data"]
    assert data["device_id"] == "esp32-001"  # server-side default
    assert data["bpm"] == 75
    assert data["spo2"] == 98
    assert data["ir"] == 90000
    assert data["red"] == 75000
    assert data["ecg"] == []
    assert data["id"] is not None
    assert data["created_at"] is not None


def test_esp32_packet_with_device_id_is_saved(client):
    response = client.post(
        "/api/vitals",
        headers=AUTH_HEADERS,
        json=esp32_packet(device_id="esp32-002"),
    )
    assert response.status_code == 201
    assert response.json()["data"]["device_id"] == "esp32-002"


def test_esp32_packet_accepts_null_spo2(client):
    response = client.post("/api/vitals", headers=AUTH_HEADERS, json=esp32_packet(spo2=None))
    assert response.status_code == 201
    assert response.json()["data"]["spo2"] is None


@pytest.mark.parametrize("bpm", [0, -1, 301])
def test_esp32_rejects_invalid_bpm(client, bpm):
    response = client.post("/api/vitals", headers=AUTH_HEADERS, json=esp32_packet(bpm=bpm))
    assert response.status_code == 422


@pytest.mark.parametrize("spo2", [-1, 101])
def test_esp32_rejects_invalid_spo2(client, spo2):
    response = client.post("/api/vitals", headers=AUTH_HEADERS, json=esp32_packet(spo2=spo2))
    assert response.status_code == 422


@pytest.mark.parametrize("field", ["ir", "red"])
def test_esp32_rejects_negative_raw_sensor_values(client, field):
    response = client.post("/api/vitals", headers=AUTH_HEADERS, json=esp32_packet(**{field: -1}))
    assert response.status_code == 422


def test_esp32_rejects_raw_value_above_uint32(client):
    response = client.post(
        "/api/vitals",
        headers=AUTH_HEADERS,
        json=esp32_packet(ir=4_294_967_296),
    )
    assert response.status_code == 422


def test_esp32_rejects_oversized_ecg_batch(client):
    response = client.post(
        "/api/vitals",
        headers=AUTH_HEADERS,
        json=esp32_packet(ecg=[0.1] * 5001),
    )
    assert response.status_code == 422


def test_esp32_rejects_unknown_fields(client):
    response = client.post(
        "/api/vitals",
        headers=AUTH_HEADERS,
        json=esp32_packet(unexpected_field=1),
    )
    assert response.status_code == 422


def test_get_vitals_filters_by_device_and_limit(client):
    client.post("/api/vitals", headers=AUTH_HEADERS, json=esp32_packet(device_id="esp32-001", bpm=70))
    client.post("/api/vitals", headers=AUTH_HEADERS, json=esp32_packet(device_id="esp32-002", bpm=80))
    client.post("/api/vitals", headers=AUTH_HEADERS, json=esp32_packet(device_id="esp32-001", bpm=77))

    response = client.get(
        "/api/vitals",
        headers=AUTH_HEADERS,
        params={"device_id": "esp32-001", "limit": 1},
    )
    assert response.status_code == 200
    result = response.json()
    assert result["count"] == 1
    assert result["data"][0]["device_id"] == "esp32-001"
    assert result["data"][0]["bpm"] == 77


def test_health_checks_database(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok", "database": "ok"}
