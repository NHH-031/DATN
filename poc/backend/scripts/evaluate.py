"""Offline evaluation script comparing Popularity Baseline, Content-Based, and Hybrid Context-Aware."""

from __future__ import annotations

import json
import math
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from app.models import InteractionEvent, MenuItem, Restaurant, UserProfile
from app.recommender import HybridFoodRecommender


def dcg_at_k(relevances: list[int], k: int) -> float:
    return sum(rel / math.log2(idx + 2) for idx, rel in enumerate(relevances[:k]))


def evaluate_mode(
    recommender: HybridFoodRecommender,
    users_by_id: dict[str, UserProfile],
    test_events: list[InteractionEvent],
    mode: str,
    k: int = 5,
) -> dict[str, float]:
    # Group positive test ground-truth by (user_id, meal_time, weather)
    grouped_gt: dict[tuple[str, str, str], set[str]] = defaultdict(set)
    for ev in test_events:
        if ev.event_type in ("add_to_cart", "order", "click"):
            grouped_gt[(ev.user_id, ev.context_meal_time, ev.context_weather)].add(ev.item_id)

    precisions: list[float] = []
    recalls: list[float] = []
    ndcgs: list[float] = []
    allergy_violations = 0
    total_recommended = 0

    for (uid, meal_time, weather), gt_items in grouped_gt.items():
        user = users_by_id.get(uid)
        if user is None or not gt_items:
            continue

        recs, _ = recommender.recommend(
            user=user,
            meal_time=meal_time,  # type: ignore[arg-type]
            weather=weather,  # type: ignore[arg-type]
            top_k=k,
            mode=mode,
        )
        rec_ids = [r.item.id for r in recs]
        total_recommended += len(rec_ids)

        user_allergies = set(user.allergies)
        for r in recs:
            if user_allergies & set(r.item.allergens):
                allergy_violations += 1

        hits = [1 if iid in gt_items else 0 for iid in rec_ids]
        n_hits = sum(hits)

        precisions.append(n_hits / k)
        recalls.append(n_hits / len(gt_items))

        ideal_hits = [1] * min(len(gt_items), k)
        idcg = dcg_at_k(ideal_hits, k)
        ndcgs.append(dcg_at_k(hits, k) / idcg if idcg > 0 else 0.0)

    n_cases = max(len(precisions), 1)
    return {
        f"Precision@{k}": sum(precisions) / n_cases,
        f"Recall@{k}": sum(recalls) / n_cases,
        f"NDCG@{k}": sum(ndcgs) / n_cases,
        "AllergyViolationRate": allergy_violations / max(total_recommended, 1),
        "EvalCases": float(len(precisions)),
    }


def main() -> None:
    seed_path = Path(__file__).resolve().parent.parent / "data" / "seed_data.json"
    raw = json.loads(seed_path.read_text(encoding="utf-8"))

    users = {u["id"]: UserProfile(**u) for u in raw["users"]}
    restaurants = [Restaurant(**r) for r in raw["restaurants"]]
    items = [MenuItem(**m) for m in raw["menu_items"]]
    interactions = sorted(
        [InteractionEvent(**ev) for ev in raw["interactions"]],
        key=lambda e: e.timestamp or "",
    )

    split_idx = int(len(interactions) * 0.8)
    train_events = interactions[:split_idx]
    test_events = interactions[split_idx:]

    recommender = HybridFoodRecommender(restaurants=restaurants, items=items, interactions=train_events)

    print("=" * 72)
    print(f"OFFLINE EVALUATION (Time-based Split 80/20: {len(train_events)} train / {len(test_events)} test)")
    print("=" * 72)
    print(f"{'Model':<26} | {'Precision@5':>11} | {'Recall@5':>9} | {'NDCG@5':>8} | {'AllergyViol':>11}")
    print("-" * 72)

    results = {}
    for label, mode in [
        ("Popularity Baseline", "popularity"),
        ("Content-Based Only", "content"),
        ("Hybrid Context-Aware", "hybrid"),
    ]:
        metrics = evaluate_mode(recommender, users, test_events, mode=mode, k=5)
        results[mode] = metrics
        print(
            f"{label:<26} | "
            f"{metrics['Precision@5']:>11.4f} | "
            f"{metrics['Recall@5']:>9.4f} | "
            f"{metrics['NDCG@5']:>8.4f} | "
            f"{metrics['AllergyViolationRate'] * 100:>10.2f}%"
        )

    base_p = max(results["popularity"]["Precision@5"], 1e-9)
    hyb_p = results["hybrid"]["Precision@5"]
    gain = ((hyb_p - base_p) / base_p) * 100.0
    print("-" * 72)
    print(f"Relative Precision@5 gain (Hybrid vs Popularity): +{gain:.1f}%")


if __name__ == "__main__":
    main()
