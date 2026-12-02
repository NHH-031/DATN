"""Lightweight JSON-backed storage for the PoC (zero external DB setup required)."""

from __future__ import annotations

import json
import uuid
from datetime import datetime, timezone
from pathlib import Path

from app.models import (
    CreateOrderRequest,
    InteractionEvent,
    MenuItem,
    OnboardingRequest,
    OrderResponse,
    Restaurant,
    UserProfile,
)
from app.recommender import HybridFoodRecommender


class PocStore:
    """Loads seed_data.json and maintains mutable PoC state in memory + runtime snapshot."""

    def __init__(self, seed_path: Path, runtime_path: Path | None = None) -> None:
        self.seed_path = seed_path
        self.runtime_path = runtime_path
        self.users: dict[str, UserProfile] = {}
        self.restaurants: dict[str, Restaurant] = {}
        self.items: dict[str, MenuItem] = {}
        self.interactions: list[InteractionEvent] = []
        self.orders: list[OrderResponse] = []
        self.recommender: HybridFoodRecommender

        self._load()

    def _load(self) -> None:
        source_path = (
            self.runtime_path
            if self.runtime_path is not None and self.runtime_path.exists()
            else self.seed_path
        )
        raw = json.loads(source_path.read_text(encoding="utf-8"))

        self.users = {u["id"]: UserProfile(**u) for u in raw["users"]}
        self.restaurants = {r["id"]: Restaurant(**r) for r in raw["restaurants"]}
        self.items = {m["id"]: MenuItem(**m) for m in raw["menu_items"]}
        self.interactions = [InteractionEvent(**ev) for ev in raw["interactions"]]
        self.orders = [OrderResponse(**o) for o in raw.get("orders", [])]

        self.recommender = HybridFoodRecommender(
            restaurants=list(self.restaurants.values()),
            items=list(self.items.values()),
            interactions=self.interactions,
        )

    def save_snapshot(self) -> None:
        if self.runtime_path is None:
            return
        payload = {
            "users": [u.model_dump() for u in self.users.values()],
            "restaurants": [r.model_dump() for r in self.restaurants.values()],
            "menu_items": [m.model_dump() for m in self.items.values()],
            "interactions": [ev.model_dump() for ev in self.interactions],
            "orders": [o.model_dump() for o in self.orders],
        }
        self.runtime_path.parent.mkdir(parents=True, exist_ok=True)
        self.runtime_path.write_text(
            json.dumps(payload, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )

    def create_user_onboarding(self, req: OnboardingRequest) -> UserProfile:
        user_id = f"u_demo_{uuid.uuid4().hex[:6]}"
        user = UserProfile(
            id=user_id,
            name=req.name.strip(),
            preferred_flavors=req.preferred_flavors,
            allergies=req.allergies,
            budget_avg=req.budget_avg,
        )
        self.users[user_id] = user
        self.save_snapshot()
        return user

    def update_user_preferences(
        self,
        user_id: str,
        preferred_flavors: list[str],
        allergies: list[str],
        budget_avg: int,
    ) -> UserProfile | None:
        user = self.users.get(user_id)
        if user is None:
            return None
        updated = user.model_copy(
            update={
                "preferred_flavors": preferred_flavors,
                "allergies": allergies,
                "budget_avg": budget_avg,
            }
        )
        self.users[user_id] = updated
        self.save_snapshot()
        return updated

    def record_interaction(self, event: InteractionEvent) -> None:
        if not event.timestamp:
            event = event.model_copy(update={"timestamp": datetime.now(timezone.utc).isoformat()})
        self.interactions.append(event)
        if event.event_type == "order" and event.item_id in self.items:
            item = self.items[event.item_id]
            self.items[event.item_id] = item.model_copy(
                update={"popularity_count": item.popularity_count + 1}
            )
        self.recommender.rebuild_cf_index(self.interactions)
        self.save_snapshot()

    def create_order(self, req: CreateOrderRequest) -> OrderResponse:
        now_iso = datetime.now(timezone.utc).isoformat()
        order_items: list[dict] = []
        total = 0

        for line in req.items:
            item = self.items.get(line.item_id)
            if item is None:
                raise KeyError(f"MenuItem {line.item_id} not found")
            line_total = item.price * line.quantity
            total += line_total
            order_items.append(
                {
                    "item_id": item.id,
                    "name": item.name,
                    "restaurant_name": item.restaurant_name,
                    "unit_price": item.price,
                    "quantity": line.quantity,
                    "line_total": line_total,
                }
            )
            # Feedback loop: placing an order updates interaction logs & popularity immediately
            self.interactions.append(
                InteractionEvent(
                    user_id=req.user_id,
                    item_id=item.id,
                    event_type="order",
                    context_meal_time=req.context_meal_time,
                    context_weather=req.context_weather,
                    timestamp=now_iso,
                )
            )
            self.items[item.id] = item.model_copy(
                update={"popularity_count": item.popularity_count + line.quantity}
            )

        self.recommender = HybridFoodRecommender(
            restaurants=list(self.restaurants.values()),
            items=list(self.items.values()),
            interactions=self.interactions,
        )

        order = OrderResponse(
            id=f"ord_{uuid.uuid4().hex[:8]}",
            user_id=req.user_id,
            items=order_items,
            total_amount=total,
            status="CONFIRMED",
            created_at=now_iso,
        )
        self.orders.insert(0, order)
        self.save_snapshot()
        return order
