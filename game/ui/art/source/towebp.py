"""python3 towebp.py <png folder> <out folder> <id...>: the card pictures as the game loads them, with Godot import settings."""
import sys, os
from PIL import Image
src, out, *ids = sys.argv[1:]
for i in ids: Image.open(f"{src}/{i}.png").convert("RGB").save(f"{out}/{i}.webp", quality=90)
