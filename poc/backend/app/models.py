"""Pydantic models for the Food Ordering & Smart Recommendation PoC."""

from __future__ import annotations

from typing import Literal
from pydantic import BaseModel, Field


EventType = Literal["view", "click", "add_to_cart", "order"]
MealTime = Literal["sáng", "trưa", "xế", "tối", "khuya"]
WeatherType = Literal["nắng_nóng", "mưa_lạnh", "mát_mẻ"]


class UserProfile(BaseModel):
    id: str
    name: str
    preferred_flavors: list[str] = Field(default_factory=list)
    allergies: list[str] = Field(default_factory=list)
    budget_avg: int = 55000


class OnboardingRequest(BaseModel):
    name: str = Field(..., min_length=1, max_length=80)
    preferred_flavors: list[str] = Field(default_factory=list)
    allergies: list[str] = Field(default_factory=list)
    budget_avg: int = Field(default=55000, ge=15000, le=500000)


class Restaurant(BaseModel):
    id: str
    name: str
    area: str
    rating: float
    open_hour: int
    close_hour: int
    lat: float = 10.7769
    lng: float = 106.7009
    distance_km: float = 0.0


class MenuItem(BaseModel):
    id: str
    restaurant_id: str
    restaurant_name: str
    name: str
    category: str
    price: int
    calories: int
    description: str
    flavor_tags: list[str]
    meal_times: list[str]
    allergens: list[str]
    weather_suitability: list[str]
    popularity_count: int = 0
    rating: float = 4.5


class InteractionEvent(BaseModel):
    user_id: str
    item_id: str
    event_type: EventType
    context_meal_time: MealTime = "trưa"
    context_weather: WeatherType = "nắng_nóng"
    timestamp: str | None = None


class OrderItemInput(BaseModel):
    item_id: str
    quantity: int = Field(ge=1, le=20)


class CreateOrderRequest(BaseModel):
    user_id: str
    items: list[OrderItemInput] = Field(..., min_length=1)
    context_meal_time: MealTime = "trưa"
    context_weather: WeatherType = "nắng_nóng"
    note: str = ""


class OrderResponse(BaseModel):
    id: str
    user_id: str
    items: list[dict]
    total_amount: int
    status: str
    created_at: str


class ScoreBreakdown(BaseModel):
    cf_score: float
    cb_score: float
    context_score: float
    pop_score: float
    final_score: float
    is_cold_start: bool


class RecommendedItem(BaseModel):
    item: MenuItem
    restaurant: Restaurant
    reason: str
    score_breakdown: ScoreBreakdown


class RecommendationResponse(BaseModel):
    user: UserProfile
    context_meal_time: MealTime
    context_weather: WeatherType
    user_lat: float
    user_lng: float
    max_distance_km: float
    total_candidates_after_filter: int
    recommendations: list[RecommendedItem]
