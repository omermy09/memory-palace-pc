#!/usr/bin/env python3
"""Ağ gerektirmeyen görsel varlık üreticisi.

Promptun ağ kapalı yedek planını uygular: 1024 px tileable PBR setleri ve
36 benzersiz parşömen tipografik levha üretir. Mevcut resimleri silmez.
"""

from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
SIZE = 1024
TEXTURE_ROOT = ROOT / "assets" / "textures"
PORTRAIT_ROOT = ROOT / "assets" / "portraits"
MODEL_ROOT = ROOT / "assets" / "models"
MAX_TOTAL_BYTES = 150 * 1024 * 1024
MAX_FILE_BYTES = 25 * 1024 * 1024

# base RGB, accent RGB, pattern, roughness, metallic, UV scale
MATERIALS = {
    "walnut_dark": ((52, 29, 18), (112, 67, 35), "wood", 0.34, 0.0, 0.65),
    "walnut_tabletop": ((83, 46, 24), (151, 96, 48), "wood", 0.30, 0.0, 0.65),
    "leather_cognac": ((91, 43, 24), (145, 78, 39), "leather", 0.72, 0.0, 1.50),
    "leather_espresso": ((40, 23, 17), (79, 45, 29), "leather", 0.76, 0.0, 1.50),
    "brass_antique": ((126, 88, 35), (211, 169, 82), "metal", 0.31, 0.90, 0.65),
    "iron_blackened": ((30, 31, 32), (70, 72, 72), "metal", 0.43, 0.82, 0.65),
    "slate_stone": ((60, 62, 61), (118, 119, 111), "stone", 0.90, 0.0, 0.45),
    "rug_persian": ((88, 30, 27), (185, 133, 60), "rug", 0.93, 0.0, 1.50),
    "curtain_taupe": ((104, 88, 72), (157, 137, 111), "fabric", 0.91, 0.0, 1.50),
    "pillow_damask": ((70, 40, 45), (145, 105, 70), "fabric", 0.88, 0.0, 1.50),
    "gilt_frame": ((130, 90, 35), (222, 184, 91), "metal", 0.29, 0.92, 0.65),
    "book_paper_edges": ((190, 174, 139), (239, 226, 191), "paper", 0.91, 0.0, 1.50),
    "book_leather_atlas": ((50, 27, 20), (112, 60, 35), "leather", 0.69, 0.0, 1.50),
    "sandstone_kurulus": ((145, 112, 70), (198, 165, 119), "stone", 0.91, 0.0, 0.45),
    "iznik_tile": ((20, 60, 104), (30, 145, 154), "tile", 0.36, 0.0, 1.0),
    "marble_dark_bronze": ((40, 38, 35), (105, 90, 70), "marble", 0.42, 0.12, 0.45),
    "marble_cream_baroque": ((174, 157, 128), (231, 219, 190), "marble", 0.46, 0.0, 0.45),
    "emerald_plaster_late": ((30, 70, 57), (70, 112, 88), "plaster", 0.90, 0.0, 0.45),
    "corridor_carpet_runner": ((105, 27, 24), (190, 145, 60), "rug", 0.94, 0.0, 1.50),
    "wood_floor_parquet": ((60, 38, 22), (126, 84, 45), "parquet", 0.55, 0.0, 0.65),
}


def periodic_noise(u: np.ndarray, v: np.ndarray, seed: int, octaves: int = 4) -> np.ndarray:
    """Tiling sınırında kesintisiz çok oktavlı sinüzoidal gürültü."""
    rng = np.random.default_rng(seed)
    result = np.zeros_like(u, dtype=np.float32)
    amplitude = 1.0
    total = 0.0
    for octave in range(octaves):
        frequency = 2 ** (octave + 1)
        for _ in range(3):
            kx = int(rng.integers(1, frequency + 1))
            ky = int(rng.integers(1, frequency + 1))
            phase = float(rng.random() * math.tau)
            result += amplitude * np.sin(math.tau * (kx * u + ky * v) + phase)
            total += amplitude
        amplitude *= 0.55
    return result / max(total, 0.001)


def pattern_height(
    kind: str, u: np.ndarray, v: np.ndarray, seed: int
) -> tuple[np.ndarray, np.ndarray]:
    noise = periodic_noise(u, v, seed)
    fine = periodic_noise(u, v, seed + 101, octaves=2)
    if kind == "wood":
        grain = np.sin(math.tau * (22.0 * u + 0.65 * np.sin(math.tau * 3.0 * v)) + noise * 2.2)
        height = 0.55 * grain + 0.25 * noise + 0.20 * fine
        tone = 0.5 + 0.5 * grain
    elif kind == "parquet":
        row = np.floor(v * 8.0)
        offset = (row % 2.0) * 0.5
        plank_u = (u + offset) % 1.0
        seam = np.minimum(np.abs((v * 8.0) % 1.0 - 0.5), np.abs(plank_u - 0.5))
        grain = np.sin(math.tau * (18.0 * plank_u + row * 0.37) + noise)
        height = 0.35 * grain - 0.65 * np.exp(-seam * 28.0) + 0.20 * fine
        tone = 0.5 + 0.5 * grain
    elif kind == "leather":
        cells = np.sin(math.tau * 28.0 * u) * np.sin(math.tau * 28.0 * v)
        height = 0.40 * cells + 0.40 * noise + 0.20 * fine
        tone = 0.5 + 0.5 * cells
    elif kind == "metal":
        brushed = np.sin(math.tau * (150.0 * v + 0.15 * noise))
        height = 0.25 * brushed + 0.45 * fine + 0.30 * noise
        tone = 0.5 + 0.5 * brushed
    elif kind == "stone":
        blocks = np.sin(math.tau * 5.0 * u + noise) * np.sin(math.tau * 7.0 * v - noise)
        mortar = np.exp(
            -np.minimum(
                np.abs((u * 5.0) % 1.0 - 0.5), np.abs((v * 7.0) % 1.0 - 0.5)
            )
            * 24.0
        )
        height = 0.35 * blocks + 0.35 * noise - 0.30 * mortar + 0.20 * fine
        tone = 0.5 + 0.5 * blocks
    elif kind == "marble":
        vein = np.abs(np.sin(math.tau * (3.0 * u + 2.0 * v + 0.35 * noise)))
        height = 0.25 * noise + 0.20 * fine - 0.35 * np.exp(-vein * 16.0)
        tone = np.clip(1.0 - vein, 0.0, 1.0)
    elif kind == "plaster":
        height = 0.65 * noise + 0.35 * fine
        tone = 0.5 + 0.5 * noise
    elif kind == "fabric":
        weave = np.sin(math.tau * 120.0 * u) * np.sin(math.tau * 120.0 * v)
        height = 0.45 * weave + 0.30 * noise + 0.25 * fine
        tone = 0.5 + 0.5 * weave
    elif kind == "paper":
        height = 0.45 * fine + 0.55 * noise
        tone = 0.5 + 0.5 * fine
    elif kind == "rug":
        border = np.minimum(np.minimum(u, 1.0 - u), np.minimum(v, 1.0 - v))
        diamond = np.abs(u - 0.5) + np.abs(v - 0.5)
        motif = np.abs(np.sin(math.tau * 4.0 * u) * np.sin(math.tau * 4.0 * v))
        motif += np.exp(-np.abs(diamond - 0.28) * 18.0)
        height = 0.35 * motif + 0.35 * fine + 0.30 * (border < 0.09)
        tone = np.clip(0.5 + 0.5 * motif, 0.0, 1.0)
    elif kind == "tile":
        cell_u = (u * 4.0) % 1.0 - 0.5
        cell_v = (v * 4.0) % 1.0 - 0.5
        radius = np.sqrt(cell_u * cell_u + cell_v * cell_v)
        petals = np.abs(np.sin(math.tau * 4.0 * np.arctan2(cell_v, cell_u)))
        motif = np.exp(-((radius - 0.28) ** 2) * 80.0) * (0.4 + 0.6 * petals)
        grout = np.exp(
            -np.minimum(
                np.abs((u * 4.0) % 1.0 - 0.5), np.abs((v * 4.0) % 1.0 - 0.5)
            )
            * 30.0
        )
        height = 0.50 * motif + 0.25 * fine - 0.25 * grout
        tone = np.clip(motif + 0.25 * noise, 0.0, 1.0)
    else:
        height = noise
        tone = 0.5 + 0.5 * noise
    return height.astype(np.float32), np.clip(tone, 0.0, 1.0).astype(np.float32)


def normal_from_height(height: np.ndarray, strength: float = 2.2) -> np.ndarray:
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=-1)
    normal /= np.maximum(np.linalg.norm(normal, axis=-1, keepdims=True), 0.0001)
    return np.clip((normal * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)


def save_if_missing(path: Path, image: Image.Image, **save_options) -> None:
    if path.exists():
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, **save_options)


def generate_textures() -> list[dict]:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    u = xx / float(SIZE)
    v = yy / float(SIZE)
    manifest: list[dict] = []
    for index, (key, spec) in enumerate(MATERIALS.items()):
        base = np.array(spec[0], dtype=np.float32)
        accent = np.array(spec[1], dtype=np.float32)
        kind, roughness, metallic, scale = spec[2], spec[3], spec[4], spec[5]
        height, tone = pattern_height(kind, u, v, 7000 + index * 97)
        mix = np.clip(0.18 + 0.64 * tone + 0.10 * height, 0.0, 1.0)[..., None]
        albedo = np.clip(
            base[None, None, :] * (1.0 - mix) + accent[None, None, :] * mix, 0, 255
        ).astype(np.uint8)
        rough = np.clip(roughness + (tone - 0.5) * 0.10 + height * 0.025, 0.05, 0.98)
        folder = TEXTURE_ROOT / key
        save_if_missing(
            folder / "albedo.jpg", Image.fromarray(albedo, mode="RGB"), quality=88, optimize=True
        )
        save_if_missing(
            folder / "normal_gl.png",
            Image.fromarray(normal_from_height(height), mode="RGB"),
            optimize=True,
        )
        save_if_missing(
            folder / "roughness.jpg",
            Image.fromarray(np.clip(rough * 255.0, 0, 255).astype(np.uint8), mode="L"),
            quality=90,
            optimize=True,
        )
        manifest.append(
            {
                "key": key,
                "mode": "project_generated_pbr",
                "license": "CC0-1.0",
                "source": "tools/generate_visual_assets.py",
                "size": [SIZE, SIZE],
                "albedo": f"assets/textures/{key}/albedo.jpg",
                "normal_gl": f"assets/textures/{key}/normal_gl.png",
                "roughness": f"assets/textures/{key}/roughness.jpg",
                "uv1_scale": scale,
                "roughness_value": roughness,
                "metallic": metallic,
            }
        )
    (TEXTURE_ROOT / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    return manifest


def load_font(size: int, bold: bool = False):
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
        if bold
        else "/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
        if bold
        else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for candidate in candidates:
        if Path(candidate).exists():
            return ImageFont.truetype(candidate, size)
    return ImageFont.load_default()


def centered_text(
    draw: ImageDraw.ImageDraw,
    x: float,
    y: float,
    text: str,
    font_obj,
    fill: tuple[int, int, int],
) -> None:
    box = draw.textbbox((0, 0), text, font=font_obj)
    draw.text((x - (box[2] - box[0]) * 0.5, y), text, font=font_obj, fill=fill)


def generate_portraits() -> list[dict]:
    sultans = json.loads((ROOT / "data" / "sultans.json").read_text(encoding="utf-8"))
    PORTRAIT_ROOT.mkdir(parents=True, exist_ok=True)
    manifest: list[dict] = []
    width, height = 720, 960
    for sultan in sultans:
        code = str(sultan.get("code", f"{int(sultan.get('id', 0)):02d}"))
        path = PORTRAIT_ROOT / f"{code}.jpg"
        if not path.exists():
            rng = np.random.default_rng(9000 + int(sultan.get("id", 0)))
            noise = rng.normal(0, 4.0, (height, width, 1))
            parchment = np.clip(
                np.array([224, 202, 158])[None, None, :] + noise, 0, 255
            ).astype(np.uint8)
            image = Image.fromarray(parchment, mode="RGB")
            draw = ImageDraw.Draw(image)
            draw.rectangle((22, 22, width - 23, height - 23), outline=(112, 70, 30), width=5)
            draw.rectangle((36, 36, width - 37, height - 37), outline=(155, 117, 50), width=2)
            center = (width // 2, 142)
            for radius, color in ((60, (145, 105, 45)), (44, (112, 75, 30)), (26, (155, 117, 50))):
                draw.ellipse(
                    (center[0] - radius, center[1] - radius, center[0] + radius, center[1] + radius),
                    outline=color,
                    width=3,
                )
            for angle in range(0, 360, 45):
                radians = math.radians(angle)
                x2 = center[0] + int(78 * math.cos(radians))
                y2 = center[1] + int(78 * math.sin(radians))
                draw.line((center, (x2, y2)), fill=(145, 105, 45), width=2)
            centered_text(draw, width / 2, 270, code, load_font(30, True), (90, 60, 30))
            centered_text(
                draw, width / 2, 340, str(sultan.get("name", "Padişah")), load_font(46, True), (60, 38, 22)
            )
            draw.line((100, 420, width - 100, 420), fill=(145, 105, 45), width=3)
            centered_text(draw, width / 2, 470, str(sultan.get("reign", "")), load_font(29), (70, 45, 30))
            centered_text(draw, width / 2, 540, str(sultan.get("epithet", "")), load_font(26), (90, 60, 40))
            centered_text(
                draw,
                width / 2,
                610,
                str(sultan.get("period", "")).replace("_", " ").title(),
                load_font(25),
                (90, 60, 40),
            )
            centered_text(draw, width / 2, 790, "OSMANLI HAFIZA SARAYI", load_font(22, True), (112, 75, 30))
            centered_text(draw, width / 2, 845, "TARİHİ KİŞİLİK LEVHASI", load_font(19), (112, 75, 30))
            image.save(path, quality=88, optimize=True)
        with Image.open(path) as image:
            actual_width, actual_height = image.size
        manifest.append(
            {
                "code": code,
                "status": "fallback_placard",
                "source_url": "",
                "width": actual_width,
                "height": actual_height,
                "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
                "note": "Ağ kısıtı nedeniyle yerel parşömen tipografik levha; gerçek portre indirilemedi.",
            }
        )
    (PORTRAIT_ROOT / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    return manifest


def write_model_manifest() -> None:
    keys = [
        "brass_table_lamp", "tall_brass_urn_lamp", "wall_sconce", "hex_lantern_chandelier",
        "books_and_stacks", "executive_desk", "leather_armchair", "chesterfield_sofa", "desk_chair",
        "round_coffee_table", "hearth_coffee_table", "end_table", "credenza", "vintage_globe",
        "ceramic_bowl", "brass_tray", "inkwell_set", "bust_or_statuette", "ornate_frame",
        "kilic_kalkan_migfer", "sahi_topu", "fetih_haritasi", "kadirga_maketi", "usturlap",
        "iznik_cini_panosu", "kulliye_kubbe_maketi", "ferman_rahlesi", "dunya_kuresi",
        "nisan_kutusu", "divit_takimi", "matbaa_baski", "hilafet_sancagi", "hat_levhasi",
    ]
    manifest = [
        {
            "key": key,
            "source": "scripts/builders (yerel çok parçalı prosedürel geometri)",
            "url": "",
            "license": "CC0-1.0",
            "mode": "detailed_procedural",
            "target_size": [1.0, 1.0, 1.0],
            "front_yaw_deg": 0,
            "note": "CC0 GLB indirilemedi; harici GLB eklendiğinde ModelLoader ile yüklenebilir.",
        }
        for key in keys
    ]
    MODEL_ROOT.mkdir(parents=True, exist_ok=True)
    (MODEL_ROOT / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


def write_attribution() -> None:
    (ROOT / "assets" / "ATTRIBUTION.md").write_text(
        """# Varlık ve lisans kaydı

Bu çalışma kopyasında Poly Haven, ambientCG ve Wikimedia Commons'a erişim izni yoktur; bu nedenle dış varlık indirilmemiştir.

- `assets/textures/`: `tools/generate_visual_assets.py` tarafından yerel olarak üretilen 1024×1024 tileable PBR setleridir. Proje tarafından CC0-1.0 olarak serbest bırakılmıştır.
- `assets/portraits/01.jpg` … `36.jpg`: Aynı üretici tarafından oluşturulan benzersiz parşömen tipografik levhalardır. Gerçek portre değildir; manifestte `fallback_placard` olarak işaretlenmiştir. Proje tarafından CC0-1.0 olarak serbest bırakılmıştır.
- `assets/models/manifest.json`: Harici GLB bulunamadığı için detaylandırılmış prosedürel geometri fallback'ini kayıt altına alır. GLB dosyası üretilmemiştir.
- `assets/music/`: Önceden projeye eklenmiş müzik dosyaları korunmuştur; lisansları için orijinal kaynak bilgileri kullanıcı tarafından sağlanmalıdır.

Harici bir varlık daha sonra eklendiğinde kaynak URL'si, yazar, lisans ve SHA256 değeri bu dosyaya ve ilgili manifest'e eklenmelidir.
""",
        encoding="utf-8",
    )


def check_sizes() -> None:
    roots = [TEXTURE_ROOT, PORTRAIT_ROOT, MODEL_ROOT]
    files = [path for root in roots for path in root.rglob("*") if path.is_file()]
    total = sum(path.stat().st_size for path in files)
    largest = max((path.stat().st_size for path in files), default=0)
    if total >= MAX_TOTAL_BYTES:
        raise RuntimeError(f"Toplam asset boyutu sınırı aşıldı: {total}")
    if largest >= MAX_FILE_BYTES:
        raise RuntimeError(f"Tekil dosya boyutu sınırı aşıldı: {largest}")
    print(f"Generated asset files: {len(files)}")
    print(f"Generated asset bytes: {total} ({total / 1024 / 1024:.2f} MiB)")
    print(f"Largest file bytes: {largest}")


def main() -> None:
    textures = generate_textures()
    portraits = generate_portraits()
    write_model_manifest()
    write_attribution()
    check_sizes()
    print(f"PBR materials: {len(textures)}")
    print(f"Portrait fallbacks: {len(portraits)}")


if __name__ == "__main__":
    main()
