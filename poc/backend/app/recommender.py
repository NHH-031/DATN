"""3-Stage Hybrid Context-Aware Food Recommendation Engine with Explainability."""

from __future__ import annotations

import math
from collections import defaultdict
from typing import Sequence

import numpy as np

from app.models import (
    InteractionEvent,
    MealTime,
    MenuItem,
    RecommendedItem,
    Restaurant,
    ScoreBreakdown,
    UserProfile,
    WeatherType,
)

EVENT_WEIGHTS: dict[str, float] = {
    "view": 1.0,
    "click": 2.0,
    "add_to_cart": 3.0,
    "order": 5.0,
}

MEAL_TIME_HOURS: dict[str, int] = {
    "sáng": 8,
    "trưa": 12,
    "xế": 16,
    "tối": 19,
    "khuya": 23,
}

FLAVOR_TAG_LABELS: dict[str, str] = {
    "món_nước": "món nước",
    "thanh_đạm": "thanh đạm",
    "đậm_đà": "đậm đà",
    "cay": "vị cay",
    "ngọt": "vị ngọt",
    "chua": "chua dịu",
    "chiên_rán": "chiên rán giòn",
    "nướng": "món nướng",
    "healthy": "healthy ít dầu",
    "chay": "món chay",
    "cơm": "cơm chắc bụng",
    "đồ_uống": "đồ uống giải nhiệt",
}


def haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    """Computes great-circle distance in kilometers between two GPS coordinates."""
    r_earth = 6371.0
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    d_phi = math.radians(lat2 - lat1)
    d_lambda = math.radians(lng2 - lng1)
    a = math.sin(d_phi / 2.0) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(d_lambda / 2.0) ** 2
    return 2.0 * r_earth * math.atan2(math.sqrt(a), math.sqrt(max(0.0, 1.0 - a)))


def _is_restaurant_open(restaurant: Restaurant, hour: int) -> bool:
    """Checks whether a restaurant is open at the simulated hour."""
    if restaurant.open_hour <= restaurant.close_hour:
        return restaurant.open_hour <= hour <= restaurant.close_hour
    # Overnight schedule (e.g., 17:00 to 02:00)
    return hour >= restaurant.open_hour or hour <= restaurant.close_hour


def _cosine_similarity(vec_a: np.ndarray, vec_b: np.ndarray) -> float:
    norm_a = float(np.linalg.norm(vec_a))
    norm_b = float(np.linalg.norm(vec_b))
    if norm_a == 0.0 or norm_b == 0.0:
        return 0.0
    return float(np.dot(vec_a, vec_b) / (norm_a * norm_b))


class HybridFoodRecommender:
    """Implements Stage 1 (Hard Filter), Stage 2 (Hybrid Scoring), Stage 3 (Diversity & Explain)."""

    def __init__(
        self,
        restaurants: Sequence[Restaurant],
        items: Sequence[MenuItem],
        interactions: Sequence[InteractionEvent],
    ) -> None:
        self.restaurants_by_id: dict[str, Restaurant] = {r.id: r for r in restaurants}
        self.items: list[MenuItem] = list(items)
        self.items_by_id: dict[str, MenuItem] = {it.id: it for it in items}
        self.item_idx: dict[str, int] = {it.id: idx for idx, it in enumerate(self.items)}

        # Vocabulary of flavor tags for content-based vectors
        all_tags = sorted({tag for it in self.items for tag in it.flavor_tags})
        self.tag_idx: dict[str, int] = {tag: idx for idx, tag in enumerate(all_tags)}

        # Build item content vectors
        self.item_content_matrix = np.zeros((len(self.items), len(all_tags)), dtype=np.float32)
        for idx, item in enumerate(self.items):
            for tag in item.flavor_tags:
                self.item_content_matrix[idx, self.tag_idx[tag]] = 1.0

        # Popularity normalization
        max_pop = max((math.log1p(it.popularity_count) for it in self.items), default=1.0)
        self.pop_scores: dict[str, float] = {
            it.id: (0.7 * (math.log1p(it.popularity_count) / max(max_pop, 1e-6)) + 0.3 * (it.rating / 5.0))
            for it in self.items
        }

        self.interactions: list[InteractionEvent] = []
        self.user_item_weights: dict[str, dict[str, float]] = defaultdict(lambda: defaultdict(float))
        self.item_sim_matrix = np.zeros((len(self.items), len(self.items)), dtype=np.float32)

        self.rebuild_cf_index(interactions)

    def rebuild_cf_index(self, interactions: Sequence[InteractionEvent]) -> None:
        """Builds user-item interaction matrix and item-item cosine similarity matrix."""
        self.interactions = list(interactions)
        self.user_item_weights = defaultdict(lambda: defaultdict(float))

        user_ids: list[str] = []
        user_idx: dict[str, int] = {}

        for ev in self.interactions:
            if ev.item_id not in self.item_idx:
                continue
            weight = EVENT_WEIGHTS.get(ev.event_type, 1.0)
            self.user_item_weights[ev.user_id][ev.item_id] += weight
            if ev.user_id not in user_idx:
                user_idx[ev.user_id] = len(user_ids)
                user_ids.append(ev.user_id)

        n_users = len(user_ids)
        n_items = len(self.items)
        if n_users == 0 or n_items == 0:
            self.item_sim_matrix = np.zeros((n_items, n_items), dtype=np.float32)
            return

        ui_mat = np.zeros((n_users, n_items), dtype=np.float32)
        for uid, item_map in self.user_item_weights.items():
            u_i = user_idx[uid]
            for iid, w in item_map.items():
                # Log-scaling prevents heavy repeat orders from dominating similarity
                ui_mat[u_i, self.item_idx[iid]] = math.log1p(w)

        # Item-item cosine similarity: normalize columns then multiply X^T X
        col_norms = np.linalg.norm(ui_mat, axis=0, keepdims=True)
        col_norms = np.where(col_norms == 0.0, 1.0, col_norms)
        normed = ui_mat / col_norms
        sim = normed.T @ normed
        np.fill_diagonal(sim, 0.0)
        self.item_sim_matrix = sim

    def _compute_user_content_vector(self, user: UserProfile) -> np.ndarray:
        vec = np.zeros(len(self.tag_idx), dtype=np.float32)
        for tag in user.preferred_flavors:
            if tag in self.tag_idx:
                vec[self.tag_idx[tag]] += 2.0

        for iid, weight in self.user_item_weights.get(user.id, {}).items():
            idx = self.item_idx.get(iid)
            if idx is not None:
                vec += float(math.log1p(weight)) * self.item_content_matrix[idx]

        return vec

    def _cf_score(self, user_id: str, item_id: str) -> float:
        history = self.user_item_weights.get(user_id)
        if not history:
            return 0.0
        target_idx = self.item_idx[item_id]
        numerator = 0.0
        denom = 0.0
        for hist_iid, w in history.items():
            hist_idx = self.item_idx.get(hist_iid)
            if hist_idx is None:
                continue
            sim = float(self.item_sim_matrix[target_idx, hist_idx])
            if sim > 0.0:
                numerator += sim * math.log1p(w)
                denom += sim
        if denom == 0.0:
            return 0.0
        # Normalize roughly into [0, 1]
        return float(min(1.0, numerator / (denom * math.log1p(10.0))))

    def _cb_score(self, user: UserProfile, user_vec: np.ndarray, item: MenuItem) -> float:
        idx = self.item_idx[item.id]
        tag_sim = _cosine_similarity(user_vec, self.item_content_matrix[idx])

        # Budget proximity factor in [0, 1]
        budget = max(user.budget_avg, 15000)
        price_diff_ratio = abs(item.price - budget) / budget
        budget_score = max(0.0, 1.0 - min(price_diff_ratio, 1.0))

        return 0.78 * tag_sim + 0.22 * budget_score

    @staticmethod
    def _context_score(
        item: MenuItem,
        meal_time: MealTime,
        weather: WeatherType,
        distance_km: float,
        max_distance_km: float,
    ) -> float:
        meal_match = 1.0 if meal_time in item.meal_times else 0.15
        if weather in item.weather_suitability:
            weather_match = 1.0
        elif "mọi_lúc" in item.weather_suitability:
            weather_match = 0.55
        else:
            weather_match = 0.1
        proximity_score = max(0.0, 1.0 - (distance_km / max(max_distance_km, 0.5)))
        return 0.48 * meal_match + 0.34 * weather_match + 0.18 * proximity_score

    def _build_explanation(
        self,
        user: UserProfile,
        item: MenuItem,
        meal_time: MealTime,
        weather: WeatherType,
        distance_km: float,
        cf_s: float,
        cb_s: float,
        is_cold_start: bool,
    ) -> str:
        reasons: list[str] = []

        if distance_km <= 2.5:
            reasons.append(f"Gần bạn ({distance_km:.1f} km)")

        if meal_time in item.meal_times:
            weather_label = {
                "nắng_nóng": "trời nắng",
                "mưa_lạnh": "trời mưa lạnh",
                "mát_mẻ": "tiết trời mát mẻ",
            }[weather]
            if weather in item.weather_suitability:
                reasons.append(f"Hợp bữa {meal_time} {weather_label}")
            else:
                reasons.append(f"Phù hợp bữa {meal_time}")

        matched_tags = [
            FLAVOR_TAG_LABELS.get(t, t)
            for t in item.flavor_tags
            if t in user.preferred_flavors
        ]
        if matched_tags:
            reasons.append(f"Hợp khẩu vị {', '.join(matched_tags[:2])}")
        elif not is_cold_start and cf_s >= 0.25:
            reasons.append("Tương tự món bạn từng chọn")
        elif cb_s >= 0.45:
            reasons.append("Khớp ngân sách & sở thích")

        if user.allergies:
            reasons.append("An toàn dị ứng")

        if not reasons:
            reasons.append(f"Món nổi bật ({item.rating:.1f}★)")

        return " • ".join(reasons[:3])

    def recommend(
        self,
        user: UserProfile,
        meal_time: MealTime = "trưa",
        weather: WeatherType = "nắng_nóng",
        top_k: int = 10,
        max_per_restaurant: int = 2,
        search_query: str = "",
        mode: str = "hybrid",
        user_lat: float = 10.7769,
        user_lng: float = 106.7009,
        max_distance_km: float = 10.0,
    ) -> tuple[list[RecommendedItem], int]:
        """Runs the 3-stage pipeline and returns (recommendations, total_candidates)."""
        sim_hour = MEAL_TIME_HOURS[meal_time]
        user_allergies = set(user.allergies)
        query_lower = search_query.strip().lower()

        # Pre-compute dynamic Haversine distances from user's location to each restaurant
        rest_distances: dict[str, float] = {
            rid: round(haversine_km(user_lat, user_lng, rest.lat, rest.lng), 2)
            for rid, rest in self.restaurants_by_id.items()
        }

        # Stage 1: Hard Constraint Filtering
        candidates: list[MenuItem] = []
        for item in self.items:
            rest = self.restaurants_by_id.get(item.restaurant_id)
            if rest is None or not _is_restaurant_open(rest, sim_hour):
                continue
            if rest_distances[item.restaurant_id] > max_distance_km:
                continue
            if user_allergies and (user_allergies & set(item.allergens)):
                continue
            if query_lower:
                haystack = f"{item.name} {item.category} {item.restaurant_name} {' '.join(item.flavor_tags)}".lower()
                if query_lower not in haystack:
                    continue
            candidates.append(item)

        history = self.user_item_weights.get(user.id, {})
        is_cold_start = len(history) < 2
        user_vec = self._compute_user_content_vector(user)

        # Dynamic weights depending on Cold-Start state or baseline mode
        if mode == "popularity":
            w_cf, w_cb, w_ctx, w_pop = 0.0, 0.0, 0.0, 1.0
        elif mode == "content":
            w_cf, w_cb, w_ctx, w_pop = 0.0, 0.85, 0.0, 0.15
        elif is_cold_start:
            w_cf, w_cb, w_ctx, w_pop = 0.0, 0.45, 0.40, 0.15
        else:
            w_cf, w_cb, w_ctx, w_pop = 0.35, 0.25, 0.28, 0.12

        # Stage 2: Scoring
        scored: list[tuple[float, MenuItem, ScoreBreakdown]] = []
        for item in candidates:
            dist_km = rest_distances[item.restaurant_id]
            cf_s = self._cf_score(user.id, item.id) if w_cf > 0 else 0.0
            cb_s = self._cb_score(user, user_vec, item)
            ctx_s = self._context_score(item, meal_time, weather, dist_km, max_distance_km)
            pop_s = self.pop_scores[item.id]

            final_s = w_cf * cf_s + w_cb * cb_s + w_ctx * ctx_s + w_pop * pop_s
            breakdown = ScoreBreakdown(
                cf_score=round(cf_s, 4),
                cb_score=round(cb_s, 4),
                context_score=round(ctx_s, 4),
                pop_score=round(pop_s, 4),
                final_score=round(final_s, 4),
                is_cold_start=is_cold_start,
            )
            scored.append((final_s, item, breakdown))

        scored.sort(key=lambda x: x[0], reverse=True)

        def _build_rec(item: MenuItem, breakdown: ScoreBreakdown) -> RecommendedItem:
            dist_km = rest_distances[item.restaurant_id]
            rest_with_dist = self.restaurants_by_id[item.restaurant_id].model_copy(
                update={"distance_km": dist_km}
            )
            reason = self._build_explanation(
                user, item, meal_time, weather, dist_km,
                breakdown.cf_score, breakdown.cb_score, is_cold_start,
            )
            return RecommendedItem(
                item=item,
                restaurant=rest_with_dist,
                reason=reason,
                score_breakdown=breakdown,
            )

        # Stage 3: Diversity Reranking (cap per restaurant) & Explanation
        results: list[RecommendedItem] = []
        rest_counts: dict[str, int] = defaultdict(int)
        overflow: list[tuple[float, MenuItem, ScoreBreakdown]] = []

        for final_s, item, breakdown in scored:
            if len(results) >= top_k:
                break
            if rest_counts[item.restaurant_id] < max_per_restaurant:
                rest_counts[item.restaurant_id] += 1
                results.append(_build_rec(item, breakdown))
            else:
                overflow.append((final_s, item, breakdown))

        # Backfill if strict restaurant cap produced fewer than top_k
        for _, item, breakdown in overflow:
            if len(results) >= top_k:
                break
            results.append(_build_rec(item, breakdown))

        return results, len(candidates)
