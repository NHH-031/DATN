"""FastAPI application for the Food Ordering & Smart Recommendation PoC."""

from __future__ import annotations

import os
from pathlib import Path

from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from app.models import (
    CreateOrderRequest,
    InteractionEvent,
    MealTime,
    OnboardingRequest,
    OrderResponse,
    RecommendationResponse,
    Restaurant,
    UserProfile,
    WeatherType,
)
from app.recommender import FLAVOR_TAG_LABELS, haversine_km
from app.storage import PocStore

BASE_DIR = Path(__file__).resolve().parent.parent
SEED_PATH = Path(os.getenv("POC_SEED_PATH", BASE_DIR / "data" / "seed_data.json"))
RUNTIME_PATH = Path(os.getenv("POC_RUNTIME_PATH", BASE_DIR / "data" / "runtime_data.json"))

app = FastAPI(
    title="Food Ordering & Smart Recommendation PoC API",
    version="0.1.0",
    description="PoC API cho đề tài Đặt đồ ăn trực tuyến tích hợp gợi ý món ăn thông minh theo ngữ cảnh.",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


def get_store() -> PocStore:
    if not hasattr(app.state, "store"):
        app.state.store = PocStore(seed_path=SEED_PATH, runtime_path=RUNTIME_PATH)
    return app.state.store


@app.get("/health")
def health_check() -> dict:
    store = get_store()
    return {
        "status": "ok",
        "restaurants": len(store.restaurants),
        "menu_items": len(store.items),
        "users": len(store.users),
        "interactions": len(store.interactions),
    }


@app.get("/api/v1/metadata")
def get_metadata() -> dict:
    return {
        "flavor_tags": [{"key": k, "label": v} for k, v in FLAVOR_TAG_LABELS.items()],
        "allergens": [
            {"key": "hải_sản", "label": "Hải sản (tôm, cua, mực)"},
            {"key": "đậu_phộng", "label": "Đậu phộng / Lạc"},
            {"key": "sữa", "label": "Sữa & phô mai"},
            {"key": "trứng", "label": "Trứng"},
            {"key": "đậu_nành", "label": "Đậu nành"},
            {"key": "gluten", "label": "Gluten (bột mì)"},
        ],
        "meal_times": ["sáng", "trưa", "xế", "tối", "khuya"],
        "weathers": [
            {"key": "nắng_nóng", "label": "Trời nắng nóng"},
            {"key": "mưa_lạnh", "label": "Trời mưa lạnh"},
            {"key": "mát_mẻ", "label": "Mát mẻ"},
        ],
    }


@app.post("/api/v1/users/onboarding", response_model=UserProfile)
def create_onboarding_user(req: OnboardingRequest) -> UserProfile:
    store = get_store()
    return store.create_user_onboarding(req)


@app.put("/api/v1/users/{user_id}/preferences", response_model=UserProfile)
def update_user_preferences(user_id: str, req: OnboardingRequest) -> UserProfile:
    store = get_store()
    updated = store.update_user_preferences(
        user_id=user_id,
        preferred_flavors=req.preferred_flavors,
        allergies=req.allergies,
        budget_avg=req.budget_avg,
    )
    if updated is None:
        raise HTTPException(status_code=404, detail="User not found")
    return updated


@app.get("/api/v1/users/{user_id}", response_model=UserProfile)
def get_user(user_id: str) -> UserProfile:
    store = get_store()
    user = store.users.get(user_id)
    if user is None:
        raise HTTPException(status_code=404, detail="User not found")
    return user


@app.get("/api/v1/restaurants", response_model=list[Restaurant])
def list_restaurants(
    lat: float = Query(10.7769, ge=-90, le=90),
    lng: float = Query(106.7009, ge=-180, le=180),
    max_distance_km: float = Query(10.0, ge=0.5, le=50.0),
) -> list[Restaurant]:
    store = get_store()
    nearby: list[Restaurant] = []
    for rest in store.restaurants.values():
        dist = round(haversine_km(lat, lng, rest.lat, rest.lng), 2)
        if dist <= max_distance_km:
            nearby.append(rest.model_copy(update={"distance_km": dist}))
    nearby.sort(key=lambda r: r.distance_km)
    return nearby


@app.get("/api/v1/recommendations", response_model=RecommendationResponse)
def get_recommendations(
    user_id: str = Query(..., description="User ID"),
    meal_time: MealTime = Query("trưa"),
    weather: WeatherType = Query("nắng_nóng"),
    lat: float = Query(10.7769, ge=-90, le=90, description="Vĩ độ người dùng"),
    lng: float = Query(106.7009, ge=-180, le=180, description="Kinh độ người dùng"),
    max_distance_km: float = Query(5.0, ge=0.5, le=50.0, description="Bán kính tối đa (km)"),
    top_k: int = Query(12, ge=1, le=50),
    search: str = Query("", description="Từ khóa tìm kiếm tùy chọn"),
) -> RecommendationResponse:
    store = get_store()
    user = store.users.get(user_id)
    if user is None:
        raise HTTPException(status_code=404, detail="User not found")

    recs, total_candidates = store.recommender.recommend(
        user=user,
        meal_time=meal_time,
        weather=weather,
        top_k=top_k,
        search_query=search,
        user_lat=lat,
        user_lng=lng,
        max_distance_km=max_distance_km,
    )
    return RecommendationResponse(
        user=user,
        context_meal_time=meal_time,
        context_weather=weather,
        user_lat=lat,
        user_lng=lng,
        max_distance_km=max_distance_km,
        total_candidates_after_filter=total_candidates,
        recommendations=recs,
    )


@app.post("/api/v1/interactions", status_code=201)
def log_interaction(event: InteractionEvent) -> dict:
    store = get_store()
    if event.user_id not in store.users:
        raise HTTPException(status_code=404, detail="User not found")
    if event.item_id not in store.items:
        raise HTTPException(status_code=404, detail="MenuItem not found")
    store.record_interaction(event)
    return {"status": "recorded"}


@app.post("/api/v1/orders", response_model=OrderResponse, status_code=201)
def create_order(req: CreateOrderRequest) -> OrderResponse:
    store = get_store()
    if req.user_id not in store.users:
        raise HTTPException(status_code=404, detail="User not found")
    try:
        return store.create_order(req)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


@app.get("/api/v1/orders", response_model=list[OrderResponse])
def list_orders(user_id: str = Query(...)) -> list[OrderResponse]:
    store = get_store()
    return [o for o in store.orders if o.user_id == user_id]


WEB_DIST_DIR = BASE_DIR / "web_dist"
if WEB_DIST_DIR.exists():
    app.mount("/", StaticFiles(directory=str(WEB_DIST_DIR), html=True), name="web_demo")
