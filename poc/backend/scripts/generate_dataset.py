"""Generates a realistic Vietnamese food dataset (restaurants, dishes, users, interactions) for PoC."""

from __future__ import annotations

import json
import math
import random
from datetime import datetime, timedelta, timezone
from pathlib import Path

RANDOM_SEED = 42

# (id, name, area, rating, open_h, close_h, lat, lng) - Real HCMC district coordinates
RESTAURANTS_SPEC = [
    ("r01", "Phở Thìn Bờ Hồ", "Quận 1", 4.8, 6, 22, 10.7745, 106.7012),
    ("r02", "Cơm Tấm Ba Ghiền", "Phú Nhuận", 4.7, 7, 22, 10.7955, 106.6782),
    ("r03", "Bún Bò Huế O Xuân", "Quận 3", 4.6, 6, 23, 10.7824, 106.6908),
    ("r04", "Bếp Chay An Lạc", "Quận 1", 4.8, 8, 21, 10.7712, 106.6945),
    ("r05", "Bún Chả Hàng Quạt", "Quận 3", 4.7, 10, 21, 10.7858, 106.6871),
    ("r06", "Gà Rán & Burger Phố", "Bình Thạnh", 4.4, 10, 2, 10.8018, 106.7124),
    ("r07", "Healthy Bowl & Salad Fit", "Quận 1", 4.7, 8, 21, 10.7792, 106.7036),
    ("r08", "Hải Sản Nướng Đêm", "Quận 4", 4.5, 16, 2, 10.7615, 106.7058),
    ("r09", "Bánh Mì Phượng Hội An", "Quận 1", 4.8, 6, 22, 10.7729, 106.6980),
    ("r10", "Lẩu Nấm & Lẩu Thái Chú Béo", "Quận 10", 4.6, 11, 23, 10.7726, 106.6678),
    ("r11", "Mì Quảng Bà Mua", "Tân Bình", 4.5, 7, 21, 10.8005, 106.6542),
    ("r12", "Cháo Sườn & Cháo Dinh Dưỡng", "Quận 3", 4.6, 6, 23, 10.7801, 106.6849),
    ("r13", "Cơm Gà Xối Mỡ Hồng Ký", "Bình Thạnh", 4.5, 10, 22, 10.7989, 106.7042),
    ("r14", "Trà Sữa & Matcha Mây", "Quận 1", 4.7, 9, 23, 10.7761, 106.7019),
    ("r15", "Bún Đậu Mắm Tôm Cô Tư", "Quận 10", 4.5, 10, 22, 10.7694, 106.6712),
    ("r16", "Hủ Tiếu Nam Vang Thành Đạt", "Quận 5", 4.6, 6, 24, 10.7572, 106.6754),
    ("r17", "Xôi Mặn & Bánh Cuốn Nóng", "Phú Nhuận", 4.7, 6, 13, 10.7932, 106.6854),
    ("r18", "Bò Né & Steak Việt", "Quận 3", 4.5, 7, 22, 10.7779, 106.6895),
    ("r19", "Cơm Văn Phòng Nhà Làm", "Quận 1", 4.6, 10, 15, 10.7753, 106.6974),
    ("r20", "Đồ Ăn Đêm Xiên Que & Mì Cay", "Bình Thạnh", 4.4, 17, 2, 10.7964, 106.7165),
]

# Each template: (rest_id, name, category, price, calories, flavor_tags, meal_times, allergens, weather)
DISH_TEMPLATES = [
    # Phở Thìn (r01)
    ("r01", "Phở bò tái lăn đặc biệt", "Phở", 65000, 520, ["món_nước", "đậm_đà"], ["sáng", "trưa", "tối"], [], ["mưa_lạnh", "mát_mẻ"]),
    ("r01", "Phở bò chín thanh đạm", "Phở", 55000, 440, ["món_nước", "thanh_đạm"], ["sáng", "trưa", "tối"], [], ["mưa_lạnh", "mọi_lúc"]),
    ("r01", "Phở gà ta xé phay", "Phở", 55000, 410, ["món_nước", "thanh_đạm", "healthy"], ["sáng", "trưa", "tối"], [], ["mọi_lúc"]),
    ("r01", "Phở tái nạm gầu", "Phở", 68000, 560, ["món_nước", "đậm_đà"], ["sáng", "trưa", "tối"], [], ["mưa_lạnh"]),
    ("r01", "Phở bò sốt vang", "Phở", 70000, 580, ["món_nước", "đậm_đà", "cay"], ["trưa", "tối"], [], ["mưa_lạnh"]),
    # Cơm Tấm (r02)
    ("r02", "Cơm tấm sườn bì chả", "Cơm", 58000, 720, ["cơm", "nướng", "đậm_đà"], ["sáng", "trưa", "tối"], ["trứng"], ["mọi_lúc"]),
    ("r02", "Cơm tấm sườn nướng mật ong", "Cơm", 52000, 650, ["cơm", "nướng", "ngọt"], ["trưa", "tối"], [], ["mọi_lúc"]),
    ("r02", "Cơm tấm đùi gà nướng", "Cơm", 55000, 640, ["cơm", "nướng", "đậm_đà"], ["trưa", "tối"], [], ["mọi_lúc"]),
    ("r02", "Cơm tấm ốp la chả cua", "Cơm", 56000, 670, ["cơm", "đậm_đà"], ["sáng", "trưa"], ["trứng", "hải_sản"], ["mọi_lúc"]),
    ("r02", "Cơm tấm ba rọi nướng sả ớt", "Cơm", 59000, 700, ["cơm", "nướng", "cay"], ["trưa", "tối"], [], ["mưa_lạnh", "mát_mẻ"]),
    # Bún Bò Huế (r03)
    ("r03", "Bún bò Huế đặc biệt", "Bún", 62000, 560, ["món_nước", "đậm_đà", "cay"], ["sáng", "trưa", "tối", "khuya"], [], ["mưa_lạnh"]),
    ("r03", "Bún bò tái chả cua", "Bún", 65000, 540, ["món_nước", "đậm_đà", "cay"], ["sáng", "trưa", "tối"], ["hải_sản"], ["mưa_lạnh"]),
    ("r03", "Bún bò giò heo ít cay", "Bún", 58000, 590, ["món_nước", "đậm_đà"], ["sáng", "trưa", "tối"], [], ["mưa_lạnh", "mát_mẻ"]),
    ("r03", "Bún bò gân nạm cay nồng", "Bún", 60000, 530, ["món_nước", "cay", "đậm_đà"], ["trưa", "tối", "khuya"], [], ["mưa_lạnh"]),
    # Bếp Chay (r04)
    ("r04", "Cơm gạo lứt nấm kho tiêu chay", "Món chay", 48000, 420, ["chay", "cơm", "thanh_đạm", "healthy"], ["trưa", "tối"], ["đậu_nành"], ["mọi_lúc"]),
    ("r04", "Phở chay nấm hương thanh đạm", "Món chay", 45000, 360, ["chay", "món_nước", "thanh_đạm", "healthy"], ["sáng", "trưa", "tối"], ["đậu_nành"], ["mưa_lạnh", "mát_mẻ"]),
    ("r04", "Bún Thái chay chua cay", "Món chay", 49000, 390, ["chay", "món_nước", "chua", "cay"], ["trưa", "tối"], ["đậu_nành"], ["mưa_lạnh"]),
    ("r04", "Gỏi cuốn ngũ sắc sốt đậu phộng", "Món chay", 38000, 290, ["chay", "thanh_đạm", "healthy"], ["xế", "trưa", "tối"], ["đậu_phộng"], ["nắng_nóng"]),
    ("r04", "Bún riêu chay đậu hũ non", "Món chay", 46000, 370, ["chay", "món_nước", "chua", "thanh_đạm"], ["sáng", "trưa", "tối"], ["đậu_nành"], ["nắng_nóng", "mát_mẻ"]),
    # Bún Chả (r05)
    ("r05", "Bún chả Hà Nội truyền thống", "Bún", 55000, 580, ["nướng", "chua", "ngọt", "đậm_đà"], ["trưa", "tối"], [], ["nắng_nóng", "mát_mẻ"]),
    ("r05", "Bún chả nem cua bể", "Bún", 72000, 680, ["nướng", "chiên_rán", "đậm_đà"], ["trưa", "tối"], ["hải_sản", "gluten"], ["mọi_lúc"]),
    ("r05", "Bún nem rán giòn", "Bún", 50000, 540, ["chiên_rán", "chua", "ngọt"], ["trưa", "xế", "tối"], ["trứng", "gluten"], ["mọi_lúc"]),
    # Gà rán & Burger (r06)
    ("r06", "Combo gà rán giòn cay 2 miếng", "Đồ ăn nhanh", 79000, 820, ["chiên_rán", "cay", "đậm_đà"], ["trưa", "xế", "tối", "khuya"], ["gluten"], ["mọi_lúc"]),
    ("r06", "Burger bò phô mai nướng", "Đồ ăn nhanh", 69000, 690, ["nướng", "đậm_đà", "ngọt"], ["trưa", "xế", "tối", "khuya"], ["gluten", "sữa", "trứng"], ["mọi_lúc"]),
    ("r06", "Khoai tây lắc phô mai", "Ăn vặt", 35000, 410, ["chiên_rán", "ngọt"], ["xế", "tối", "khuya"], ["sữa"], ["mọi_lúc"]),
    ("r06", "Gà rán sốt mật ong tỏi", "Đồ ăn nhanh", 75000, 760, ["chiên_rán", "ngọt", "đậm_đà"], ["trưa", "tối", "khuya"], ["gluten", "đậu_nành"], ["mọi_lúc"]),
    # Healthy Bowl (r07)
    ("r07", "Salad ức gà áp chảo sốt mè rang", "Healthy", 68000, 380, ["healthy", "thanh_đạm"], ["trưa", "tối"], ["trứng", "đậu_nành"], ["nắng_nóng", "mát_mẻ"]),
    ("r07", "Cơm gạo lứt cá hồi nướng teriyaki", "Healthy", 89000, 490, ["healthy", "cơm", "nướng", "thanh_đạm"], ["trưa", "tối"], ["hải_sản", "đậu_nành"], ["mọi_lúc"]),
    ("r07", "Poke bowl ức gà bơ hạt điều", "Healthy", 72000, 430, ["healthy", "thanh_đạm"], ["trưa", "xế", "tối"], [], ["nắng_nóng"]),
    ("r07", "Súp bí đỏ ức gà ít béo", "Healthy", 52000, 310, ["healthy", "món_nước", "thanh_đạm"], ["sáng", "tối"], ["sữa"], ["mưa_lạnh"]),
    ("r07", "Cuốn diếp cá hồi tươi", "Healthy", 65000, 330, ["healthy", "thanh_đạm"], ["trưa", "xế"], ["hải_sản"], ["nắng_nóng"]),
    # Hải sản (r08)
    ("r08", "Tôm sú nướng muối ớt", "Hải sản", 115000, 460, ["nướng", "cay", "đậm_đà"], ["tối", "khuya"], ["hải_sản"], ["mưa_lạnh", "mát_mẻ"]),
    ("r08", "Mực nướng sa tế cay", "Hải sản", 109000, 440, ["nướng", "cay", "đậm_đà"], ["tối", "khuya"], ["hải_sản"], ["mưa_lạnh"]),
    ("r08", "Cháo hàu sữa hành phi", "Hải sản", 59000, 410, ["món_nước", "đậm_đà"], ["tối", "khuya"], ["hải_sản"], ["mưa_lạnh"]),
    ("r08", "Miến xào cua bể", "Hải sản", 95000, 560, ["đậm_đà", "chiên_rán"], ["tối", "khuya"], ["hải_sản"], ["mọi_lúc"]),
    # Bánh mì (r09)
    ("r09", "Bánh mì thập cẩm pate thịt nướng", "Bánh mì", 35000, 490, ["nướng", "đậm_đà"], ["sáng", "trưa", "xế", "tối"], ["gluten"], ["mọi_lúc"]),
    ("r09", "Bánh mì gà xé sốt bơ trứng", "Bánh mì", 32000, 440, ["ngọt", "thanh_đạm"], ["sáng", "xế"], ["gluten", "trứng"], ["nắng_nóng", "mát_mẻ"]),
    ("r09", "Bánh mì chả cá nóng giòn", "Bánh mì", 30000, 420, ["chiên_rán", "cay"], ["sáng", "xế", "tối"], ["gluten", "hải_sản"], ["mọi_lúc"]),
    ("r09", "Bánh mì xíu mại sốt cà", "Bánh mì", 33000, 460, ["đậm_đà", "chua"], ["sáng", "tối"], ["gluten"], ["mưa_lạnh"]),
    # Lẩu (r10)
    ("r10", "Lẩu Thái Tomyum hải sản 1 người", "Lẩu", 99000, 640, ["món_nước", "chua", "cay", "đậm_đà"], ["trưa", "tối", "khuya"], ["hải_sản"], ["mưa_lạnh"]),
    ("r10", "Lẩu nấm bò Mỹ thanh ngọt 1 người", "Lẩu", 105000, 590, ["món_nước", "thanh_đạm", "ngọt"], ["trưa", "tối", "khuya"], [], ["mưa_lạnh"]),
    ("r10", "Lẩu riêu cua bắp bò 1 người", "Lẩu", 98000, 620, ["món_nước", "chua", "đậm_đà"], ["trưa", "tối"], ["hải_sản"], ["mưa_lạnh", "mát_mẻ"]),
    # Mì Quảng (r11)
    ("r11", "Mì Quảng gà ta trứng cút", "Mì", 52000, 510, ["đậm_đà", "món_nước"], ["sáng", "trưa", "tối"], ["đậu_phộng", "trứng", "gluten"], ["mọi_lúc"]),
    ("r11", "Mì Quảng tôm thịt đặc biệt", "Mì", 58000, 550, ["đậm_đà", "món_nước"], ["sáng", "trưa", "tối"], ["hải_sản", "đậu_phộng", "gluten"], ["mọi_lúc"]),
    ("r11", "Mì Quảng ếch cay đậm vị", "Mì", 60000, 530, ["cay", "đậm_đà"], ["trưa", "tối"], ["đậu_phộng", "gluten"], ["mưa_lạnh"]),
    # Cháo (r12)
    ("r12", "Cháo sườn sụn quẩy giòn", "Cháo", 38000, 390, ["món_nước", "thanh_đạm"], ["sáng", "xế", "tối", "khuya"], ["gluten"], ["mưa_lạnh", "mát_mẻ"]),
    ("r12", "Cháo gà ác hạt sen bổ dưỡng", "Cháo", 55000, 360, ["món_nước", "thanh_đạm", "healthy"], ["sáng", "trưa", "tối"], [], ["mưa_lạnh", "mọi_lúc"]),
    ("r12", "Cháo thịt bằm rau củ", "Cháo", 36000, 320, ["món_nước", "thanh_đạm", "healthy"], ["sáng", "tối", "khuya"], [], ["mưa_lạnh", "mọi_lúc"]),
    # Cơm gà (r13)
    ("r13", "Cơm gà xối mỡ da giòn", "Cơm", 54000, 740, ["cơm", "chiên_rán", "đậm_đà"], ["trưa", "tối"], [], ["mọi_lúc"]),
    ("r13", "Cơm gà luộc Hải Nam thanh đạm", "Cơm", 56000, 560, ["cơm", "thanh_đạm", "healthy"], ["trưa", "tối"], [], ["nắng_nóng", "mát_mẻ"]),
    ("r13", "Cơm gà nướng sốt tiêu đen", "Cơm", 58000, 620, ["cơm", "nướng", "cay", "đậm_đà"], ["trưa", "tối"], ["đậu_nành"], ["mưa_lạnh"]),
    # Trà sữa & Đồ uống (r14)
    ("r14", "Trà đào cam sả mát lạnh", "Đồ uống", 38000, 140, ["đồ_uống", "chua", "ngọt", "thanh_đạm"], ["sáng", "trưa", "xế", "tối"], [], ["nắng_nóng"]),
    ("r14", "Trà sữa Ô Long trân châu đường đen", "Đồ uống", 45000, 320, ["đồ_uống", "ngọt"], ["xế", "trưa", "tối", "khuya"], ["sữa"], ["nắng_nóng", "mát_mẻ"]),
    ("r14", "Matcha Latte ít đường", "Đồ uống", 49000, 210, ["đồ_uống", "thanh_đạm", "ngọt"], ["sáng", "xế", "trưa"], ["sữa"], ["nắng_nóng"]),
    ("r14", "Nước ép cam dứa tươi không đường", "Đồ uống", 39000, 110, ["đồ_uống", "chua", "healthy", "thanh_đạm"], ["sáng", "trưa", "xế"], [], ["nắng_nóng"]),
    ("r14", "Trà gừng mật ong nóng", "Đồ uống", 35000, 95, ["đồ_uống", "cay", "ngọt", "thanh_đạm"], ["sáng", "tối", "khuya"], [], ["mưa_lạnh"]),
    # Bún đậu (r15)
    ("r15", "Bún đậu mắm tôm mẹt đầy đủ", "Bún", 65000, 750, ["chiên_rán", "đậm_đà"], ["trưa", "xế", "tối"], ["đậu_nành"], ["mọi_lúc"]),
    ("r15", "Bún đậu chả cốm nước mắm chua ngọt", "Bún", 55000, 620, ["chiên_rán", "chua", "ngọt"], ["trưa", "tối"], ["đậu_nành"], ["nắng_nóng", "mát_mẻ"]),
    # Hủ tiếu (r16)
    ("r16", "Hủ tiếu Nam Vang nước", "Hủ tiếu", 55000, 480, ["món_nước", "thanh_đạm", "ngọt"], ["sáng", "trưa", "tối", "khuya"], ["hải_sản", "trứng"], ["mưa_lạnh", "mát_mẻ"]),
    ("r16", "Hủ tiếu Nam Vang khô sốt tương", "Hủ tiếu", 57000, 520, ["đậm_đà", "ngọt"], ["sáng", "trưa", "tối", "khuya"], ["hải_sản", "đậu_nành", "trứng"], ["nắng_nóng"]),
    ("r16", "Hủ tiếu thịt bằm xí quách", "Hủ tiếu", 54000, 510, ["món_nước", "đậm_đà"], ["sáng", "tối", "khuya"], [], ["mưa_lạnh"]),
    # Xôi & Bánh cuốn (r17)
    ("r17", "Bánh cuốn nóng chả lụa hành phi", "Ăn sáng", 40000, 410, ["thanh_đạm"], ["sáng", "trưa"], [], ["mọi_lúc"]),
    ("r17", "Xôi mặn thập cẩm chà bông pate", "Ăn sáng", 35000, 540, ["đậm_đà"], ["sáng", "trưa"], ["đậu_phộng"], ["mọi_lúc"]),
    ("r17", "Xôi gà xé nấm đông cô", "Ăn sáng", 42000, 510, ["đậm_đà", "thanh_đạm"], ["sáng", "trưa"], [], ["mọi_lúc"]),
    # Bò né (r18)
    ("r18", "Bò né 3 ngon trứng pate", "Bò", 68000, 660, ["nướng", "đậm_đà"], ["sáng", "trưa", "tối"], ["trứng", "gluten"], ["mưa_lạnh", "mát_mẻ"]),
    ("r18", "Bò lúc lắc khoai tây chiên", "Bò", 78000, 690, ["chiên_rán", "đậm_đà"], ["trưa", "tối"], ["đậu_nành"], ["mọi_lúc"]),
    # Cơm văn phòng (r19)
    ("r19", "Cơm cá hú kho tộ canh chua", "Cơm", 52000, 590, ["cơm", "đậm_đà", "chua"], ["trưa"], ["hải_sản"], ["mưa_lạnh", "nắng_nóng"]),
    ("r19", "Cơm thịt luộc cà pháo mắm tôm", "Cơm", 49000, 540, ["cơm", "thanh_đạm"], ["trưa"], [], ["nắng_nóng"]),
    ("r19", "Cơm đậu hũ nhồi thịt sốt cà", "Cơm", 48000, 560, ["cơm", "thanh_đạm", "chua"], ["trưa"], ["đậu_nành"], ["mọi_lúc"]),
    ("r19", "Cơm canh cua rau đay thịt kho tiêu", "Cơm", 55000, 580, ["cơm", "thanh_đạm", "đậm_đà"], ["trưa"], ["hải_sản"], ["nắng_nóng"]),
    # Đồ ăn đêm (r20)
    ("r20", "Mì cay Hàn Quốc bò Mỹ cấp độ 2", "Mì", 59000, 610, ["món_nước", "cay", "đậm_đà"], ["tối", "khuya"], ["gluten"], ["mưa_lạnh"]),
    ("r20", "Mì cay hải sản xúc xích", "Mì", 62000, 640, ["món_nước", "cay", "đậm_đà"], ["tối", "khuya"], ["hải_sản", "gluten"], ["mưa_lạnh"]),
    ("r20", "Bánh tráng trộn bò khô sa tế", "Ăn vặt", 32000, 380, ["cay", "chua", "đậm_đà"], ["xế", "tối", "khuya"], ["đậu_phộng", "trứng"], ["nắng_nóng", "mát_mẻ"]),
    ("r20", "Xiên que thập cẩm chiên giòn", "Ăn vặt", 45000, 520, ["chiên_rán", "cay"], ["xế", "tối", "khuya"], ["hải_sản", "gluten"], ["mọi_lúc"]),
]

# User persona archetypes so synthetic interactions reflect consistent preferences
PERSONAS = [
    {"label": "Món nước thanh đạm", "flavors": ["món_nước", "thanh_đạm"], "allergies": ["hải_sản"], "budget": 55000},
    {"label": "Tín đồ cay đậm đà", "flavors": ["cay", "đậm_đà", "món_nước"], "allergies": [], "budget": 60000},
    {"label": "Văn phòng ăn cơm", "flavors": ["cơm", "nướng", "đậm_đà"], "allergies": ["đậu_phộng"], "budget": 55000},
    {"label": "Healthy & ít dầu", "flavors": ["healthy", "thanh_đạm", "đồ_uống"], "allergies": ["sữa"], "budget": 68000},
    {"label": "Ăn chay thanh lọc", "flavors": ["chay", "thanh_đạm", "healthy"], "allergies": ["hải_sản", "trứng"], "budget": 48000},
    {"label": "Sinh viên ăn nhanh & khuya", "flavors": ["chiên_rán", "cay", "ngọt"], "allergies": [], "budget": 45000},
    {"label": "Mê hải sản & lẩu nướng", "flavors": ["nướng", "cay", "món_nước"], "allergies": ["đậu_phộng"], "budget": 90000},
    {"label": "Trà giải nhiệt & đồ nhẹ", "flavors": ["đồ_uống", "chua", "ngọt", "thanh_đạm"], "allergies": ["gluten"], "budget": 40000},
]


def _haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    r_earth = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lng2 - lng1)
    a = math.sin(dp / 2.0) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2.0) ** 2
    return 2.0 * r_earth * math.atan2(math.sqrt(a), math.sqrt(max(0.0, 1.0 - a)))


def build_dataset() -> dict:
    rng = random.Random(RANDOM_SEED)
    default_lat, default_lng = 10.7769, 106.7009

    restaurants = [
        {
            "id": rid,
            "name": name,
            "area": area,
            "rating": rating,
            "open_hour": open_h,
            "close_hour": close_h,
            "lat": lat,
            "lng": lng,
            "distance_km": round(_haversine_km(default_lat, default_lng, lat, lng), 2),
        }
        for rid, name, area, rating, open_h, close_h, lat, lng in RESTAURANTS_SPEC
    ]
    rest_name_map = {r["id"]: r["name"] for r in restaurants}

    # Expand DISH_TEMPLATES with minor realistic size/topping variants to reach ~150 dishes
    menu_items: list[dict] = []
    idx_counter = 1
    for rest_id, name, cat, price, cal, flavors, meals, allergens, weather in DISH_TEMPLATES:
        pop = rng.randint(45, 420)
        rating = round(rng.uniform(4.2, 4.9), 1)
        menu_items.append(
            {
                "id": f"m{idx_counter:03d}",
                "restaurant_id": rest_id,
                "restaurant_name": rest_name_map[rest_id],
                "name": name,
                "category": cat,
                "price": price,
                "calories": cal,
                "description": f"{name} tại {rest_name_map[rest_id]}, chuẩn vị giao nóng tận nơi.",
                "flavor_tags": flavors,
                "meal_times": meals,
                "allergens": allergens,
                "weather_suitability": weather,
                "popularity_count": pop,
                "rating": rating,
            }
        )
        idx_counter += 1

        # Add a variant (e.g., "Cỡ lớn / Thêm topping" or "Ít béo / Phần nhỏ") for richer catalog
        if idx_counter % 2 == 0:
            variant_name = f"{name} (Phần đặc biệt)"
            variant_price = price + 12000
            variant_cal = cal + 110
            menu_items.append(
                {
                    "id": f"m{idx_counter:03d}",
                    "restaurant_id": rest_id,
                    "restaurant_name": rest_name_map[rest_id],
                    "name": variant_name,
                    "category": cat,
                    "price": variant_price,
                    "calories": variant_cal,
                    "description": f"{variant_name} nhiều topping hơn tại {rest_name_map[rest_id]}.",
                    "flavor_tags": flavors,
                    "meal_times": meals,
                    "allergens": allergens,
                    "weather_suitability": weather,
                    "popularity_count": max(15, pop - rng.randint(10, 60)),
                    "rating": rating,
                }
            )
            idx_counter += 1

    # Generate 80 synthetic users
    users: list[dict] = []
    for u_i in range(1, 81):
        persona = PERSONAS[(u_i - 1) % len(PERSONAS)]
        # Add small noise to budget
        budget = persona["budget"] + rng.choice([-5000, 0, 5000, 10000])
        users.append(
            {
                "id": f"u{u_i:03d}",
                "name": f"Người dùng mẫu #{u_i:02d} ({persona['label']})",
                "preferred_flavors": list(persona["flavors"]),
                "allergies": list(persona["allergies"]),
                "budget_avg": max(25000, budget),
            }
        )

    # Generate ~2,400 time-ordered interactions aligned with user persona + context
    interactions: list[dict] = []
    base_time = datetime(2026, 11, 1, 7, 0, tzinfo=timezone.utc)
    meal_choices = ["sáng", "trưa", "xế", "tối", "khuya"]
    weather_choices = ["nắng_nóng", "mưa_lạnh", "mát_mẻ"]

    for step in range(2400):
        user = rng.choice(users)
        u_allergies = set(user["allergies"])
        u_flavors = set(user["preferred_flavors"])
        meal_t = rng.choices(meal_choices, weights=[18, 34, 15, 25, 8], k=1)[0]
        weather = rng.choices(weather_choices, weights=[45, 30, 25], k=1)[0]

        # Score candidate items according to user's true latent preference + context
        safe_items = [it for it in menu_items if not (u_allergies & set(it["allergens"]))]
        weights: list[float] = []
        for it in safe_items:
            tag_overlap = len(u_flavors & set(it["flavor_tags"]))
            meal_bonus = 2.5 if meal_t in it["meal_times"] else 0.2
            weather_bonus = 1.8 if weather in it["weather_suitability"] else (1.0 if "mọi_lúc" in it["weather_suitability"] else 0.3)
            price_gap = abs(it["price"] - user["budget_avg"]) / max(user["budget_avg"], 1)
            budget_bonus = max(0.2, 1.5 - price_gap)
            w = (0.3 + 2.2 * tag_overlap) * meal_bonus * weather_bonus * budget_bonus
            weights.append(w)

        chosen = rng.choices(safe_items, weights=weights, k=1)[0]
        event_type = rng.choices(["view", "click", "add_to_cart", "order"], weights=[35, 30, 15, 20], k=1)[0]
        ts = (base_time + timedelta(minutes=step * 18)).isoformat()

        interactions.append(
            {
                "user_id": user["id"],
                "item_id": chosen["id"],
                "event_type": event_type,
                "context_meal_time": meal_t,
                "context_weather": weather,
                "timestamp": ts,
            }
        )

    return {
        "restaurants": restaurants,
        "menu_items": menu_items,
        "users": users,
        "interactions": interactions,
        "orders": [],
    }


def main() -> None:
    out_path = Path(__file__).resolve().parent.parent / "data" / "seed_data.json"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    dataset = build_dataset()
    out_path.write_text(json.dumps(dataset, ensure_ascii=False, indent=2), encoding="utf-8")
    print(
        f"Generated {out_path}: "
        f"{len(dataset['restaurants'])} restaurants, "
        f"{len(dataset['menu_items'])} dishes, "
        f"{len(dataset['users'])} users, "
        f"{len(dataset['interactions'])} interactions."
    )


if __name__ == "__main__":
    main()
