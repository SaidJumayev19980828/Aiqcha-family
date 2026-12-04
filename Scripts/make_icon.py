"""Значок приложения из головы Мишки: python3 Scripts/make_icon.py (нужен Pillow).

Мишка крупно на голубом фоне приложения (Ink.sky). Без прозрачности и без скруглений: углы скругляет iOS.
"""
from pathlib import Path
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SKY = (0xE4, 0xEE, 0xF8)
WIDTH, TOP = 860, 96  # ширина головы и отступ сверху на холсте 1024

src = Image.open(ROOT / "App/Images/bear_head.png").convert("RGBA")
head = src.crop(src.getchannel("A").getbbox())
size = (WIDTH, round(head.height * WIDTH / head.width))
big = head.resize(size, Image.LANCZOS).filter(ImageFilter.UnsharpMask(radius=2.2, percent=60, threshold=2))
# Край вырезки: сглаживаем ступеньки от увеличения и убираем светлую кайму (край уходит чуть внутрь).
alpha = head.getchannel("A").resize(size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(5))
alpha = alpha.point(lambda v: max(0, min(255, round((v - 150) * 255 / 70)))).filter(ImageFilter.GaussianBlur(1.2))
big.putalpha(alpha)
canvas = Image.new("RGBA", (1024, 1024), SKY + (255,))
canvas.alpha_composite(big, ((1024 - big.width) // 2, TOP))
canvas.convert("RGB").save(ROOT / "App/Assets.xcassets/AppIcon.appiconset/AppIcon.png", optimize=True)
