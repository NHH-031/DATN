"""Automated tests verifying the 4 core PoC criteria (Allergy, Cold-Start, Context Shift, Feedback Loop)."""

from __future__ import annotations

import sys
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from app.main import app
from app.storage import PocStore


@pytest.fixture()
def client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    seed_path = Path(__file__).resolve().parent.parent / "data" / "seed_data.json"
    runtime_path = tmp_path / "runtime_data.json"
    store = PocStore(seed_path=seed_path, runtime_path=runtime_path)
    app.state.store = store
    return TestClient(app)


def test_health_and_metadata(client: TestClient) -> None:
    res = client.get("/health")
    assert res.status_code == 200
    body = res.json()
    assert body["status"] == "ok"
    assert body["menu_items"] >= 100
    assert body["restaurants"] >= 20

    web_res = client.get("/")
    assert web_res.status_code == 200
    assert "flutter" in web_res.text.lower()

    meta = client.get("/api/v1/metadata")
    assert meta.status_code == 200
    assert len(meta.json()["allergens"]) >= 5


def test_cold_start_and_zero_allergy_violation(client: TestClient) -> None:
    # Scenario 1: New user (cold-start) with seafood & peanut allergy
    onb = client.post(
        "/api/v1/users/onboarding",
        json={
            "name": "Sinh viên Test",
            "preferred_flavors": ["món_nước", "thanh_đạm"],
            "allergies": ["hải_sản", "đậu_phộng"],
            "budget_avg": 55000,
        },
    )
    assert onb.status_code == 200
    user_id = onb.json()["id"]

    rec_res = client.get(
        "/api/v1/recommendations",
        params={"user_id": user_id, "meal_time": "trưa", "weather": "mưa_lạnh", "top_k": 20},
    )
    assert rec_res.status_code == 200
    data = rec_res.json()
    assert len(data["recommendations"]) > 0

    for entry in data["recommendations"]:
        assert entry["score_breakdown"]["is_cold_start"] is True
        allergens = set(entry["item"]["allergens"])
        assert not (allergens & {"hải_sản", "đậu_phộng"})
        assert entry["reason"]


def test_context_shift_changes_ranking(client: TestClient) -> None:
    # Scenario 2: Changing context from morning sunny to night rainy shifts recommendations
    onb = client.post(
        "/api/v1/users/onboarding",
        json={
            "name": "Test Context",
            "preferred_flavors": ["món_nước", "cay", "đồ_uống"],
            "allergies": [],
            "budget_avg": 65000,
        },
    )
    user_id = onb.json()["id"]

    morning = client.get(
        "/api/v1/recommendations",
        params={"user_id": user_id, "meal_time": "sáng", "weather": "nắng_nóng", "top_k": 5},
    ).json()
    night_rain = client.get(
        "/api/v1/recommendations",
        params={"user_id": user_id, "meal_time": "tối", "weather": "mưa_lạnh", "top_k": 5},
    ).json()

    morning_ids = [r["item"]["id"] for r in morning["recommendations"]]
    night_ids = [r["item"]["id"] for r in night_rain["recommendations"]]
    assert morning_ids != night_ids


def test_order_feedback_loop_updates_recommendations(client: TestClient) -> None:
    # Scenario 3: Placing orders shifts future recommendations from cold-start to warm CF+CB
    onb = client.post(
        "/api/v1/users/onboarding",
        json={
            "name": "Test Feedback",
            "preferred_flavors": ["cơm"],
            "allergies": [],
            "budget_avg": 55000,
        },
    )
    user_id = onb.json()["id"]

    # Pick two chicken rice / com tam items from seed catalog
    rec_before = client.get(
        "/api/v1/recommendations",
        params={"user_id": user_id, "meal_time": "trưa", "weather": "nắng_nóng", "top_k": 10},
    ).json()
    assert rec_before["recommendations"][0]["score_breakdown"]["is_cold_start"] is True

    chosen_ids = [r["item"]["id"] for r in rec_before["recommendations"][:2]]
    order_res = client.post(
        "/api/v1/orders",
        json={
            "user_id": user_id,
            "items": [{"item_id": chosen_ids[0], "quantity": 1}, {"item_id": chosen_ids[1], "quantity": 1}],
            "context_meal_time": "trưa",
            "context_weather": "nắng_nóng",
        },
    )
    assert order_res.status_code == 201
    assert order_res.json()["status"] == "CONFIRMED"

    rec_after = client.get(
        "/api/v1/recommendations",
        params={"user_id": user_id, "meal_time": "trưa", "weather": "nắng_nóng", "top_k": 10},
    ).json()
    assert rec_after["recommendations"][0]["score_breakdown"]["is_cold_start"] is False
    assert any(r["score_breakdown"]["cf_score"] > 0 for r in rec_after["recommendations"])


def test_location_haversine_filtering_and_nearby_restaurants(client: TestClient) -> None:
    # Scenario 4: User near Tan Binh (10.8005, 106.6542) with tight radius 2.5km
    rest_res = client.get(
        "/api/v1/restaurants",
        params={"lat": 10.8005, "lng": 106.6542, "max_distance_km": 2.5},
    )
    assert rest_res.status_code == 200
    nearby = rest_res.json()
    assert any(r["id"] == "r11" and r["distance_km"] == 0.0 for r in nearby)
    assert all(r["distance_km"] <= 2.5 for r in nearby)

    onb = client.post(
        "/api/v1/users/onboarding",
        json={
            "name": "Test Location",
            "preferred_flavors": ["món_nước", "nướng"],
            "allergies": [],
            "budget_avg": 55000,
        },
    )
    user_id = onb.json()["id"]

    rec_res = client.get(
        "/api/v1/recommendations",
        params={
            "user_id": user_id,
            "meal_time": "trưa",
            "weather": "mọi_lúc" if False else "nắng_nóng",
            "lat": 10.8005,
            "lng": 106.6542,
            "max_distance_km": 2.5,
            "top_k": 10,
        },
    )
    assert rec_res.status_code == 200
    body = rec_res.json()
    assert len(body["recommendations"]) > 0
    assert all(r["restaurant"]["distance_km"] <= 2.5 for r in body["recommendations"])
