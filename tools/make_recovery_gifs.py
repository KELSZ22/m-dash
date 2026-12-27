#!/usr/bin/env python3
"""Assemble recovery preview GIFs from captured PNG frames."""
from pathlib import Path
from PIL import Image

ROOT = Path(".godot/recovery/frames")
OUT = Path(".godot/recovery")
LABELS = ["crouch", "climb", "redirect_left", "redirect_right", "capture"]


def frames_for(label: str, kind: str) -> list[Image.Image]:
    paths = sorted(ROOT.glob(f"{label}_{kind}_*.png"))
    images = []
    for path in paths:
        image = Image.open(path).convert("RGB")
        image.thumbnail((360, 640))
        images.append(image)
    return images


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for label in LABELS:
        for kind in ("game", "side"):
            images = frames_for(label, kind)
            if not images:
                continue
            dest = OUT / f"{label}_{kind}.gif"
            images[0].save(
                dest,
                save_all=True,
                append_images=images[1:],
                duration=66,
                loop=0,
            )
            print(f"{dest} ({len(images)} frames)")


if __name__ == "__main__":
    main()
