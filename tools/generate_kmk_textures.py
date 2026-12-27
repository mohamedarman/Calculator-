"""Procedural CC0-compatible texture generator (<=1K) for the Kattumannarkoil 100 m street test.
Generates seamless albedo + tangent-space normal maps and a tropical sky panorama.
All assets are generated from scratch using only Python stdlib + Pillow (no external downloads).
"""
import math
import pathlib
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT_DIR = pathlib.Path(__file__).resolve().parent.parent / "OpenWorldAutoSimulator" / "textures" / "kmk"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def hash2(x: int, y: int, period: int, seed: int) -> float:
    x = x % period
    y = y % period
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n = n ^ (n >> 16)
    return n / 4294967295.0


def value_noise_tile(size: int, grid: int, seed: int) -> list[list[float]]:
    out = [[0.0] * size for _ in range(size)]
    scale = grid / size
    for y in range(size):
        fy = y * scale
        iy = int(fy)
        ty = fy - iy
        sy = ty * ty * (3.0 - 2.0 * ty)
        for x in range(size):
            fx = x * scale
            ix = int(fx)
            tx = fx - ix
            sx = tx * tx * (3.0 - 2.0 * tx)
            v00 = hash2(ix, iy, grid, seed)
            v10 = hash2(ix + 1, iy, grid, seed)
            v01 = hash2(ix, iy + 1, grid, seed)
            v11 = hash2(ix + 1, iy + 1, grid, seed)
            a = v00 + (v10 - v00) * sx
            b = v01 + (v11 - v01) * sx
            out[y][x] = a + (b - a) * sy
    return out


def fbm_tile(size: int, octaves: list[tuple[int, float]], seed: int) -> list[list[float]]:
    acc = [[0.0] * size for _ in range(size)]
    total_w = 0.0
    for idx, (grid, w) in enumerate(octaves):
        layer = value_noise_tile(size, grid, seed + idx * 31)
        for y in range(size):
            row_a = acc[y]
            row_l = layer[y]
            for x in range(size):
                row_a[x] += row_l[x] * w
        total_w += w
    inv = 1.0 / total_w
    for y in range(size):
        row = acc[y]
        for x in range(size):
            row[x] *= inv
    return acc


def clamp_u8(v: float) -> int:
    if v < 0.0:
        return 0
    if v > 255.0:
        return 255
    return int(v)


def height_to_normal(height: list[list[float]], strength: float) -> Image.Image:
    size = len(height)
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        ym = (y - 1) % size
        yp = (y + 1) % size
        for x in range(size):
            xm = (x - 1) % size
            xp = (x + 1) % size
            dx = (height[y][xp] - height[y][xm]) * strength
            dy = (height[yp][x] - height[ym][x]) * strength
            nx, ny, nz = -dx, -dy, 1.0
            inv_l = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            px[x, y] = (
                clamp_u8((nx * inv_l * 0.5 + 0.5) * 255.0),
                clamp_u8((ny * inv_l * 0.5 + 0.5) * 255.0),
                clamp_u8((nz * inv_l * 0.5 + 0.5) * 255.0),
            )
    return img


def make_road() -> None:
    """Dusty warm-grey Tamil Nadu asphalt with subtle tire-wear tracks and sandy edge dusting."""
    size = 512
    n_coarse = fbm_tile(size, [(4, 1.0), (8, 0.55), (16, 0.35), (32, 0.2)], 10)
    n_fine = fbm_tile(size, [(32, 0.6), (64, 0.5), (128, 0.4)], 20)
    img = Image.new("RGB", (size, size))
    px = img.load()
    h = [[0.0] * size for _ in range(size)]
    for y in range(size):
        for x in range(size):
            u = x / size
            # Sandy dust builds up gently near road shoulders (u near 0 or 1)
            edge_dist = min(u, 1.0 - u)
            dust = max(0.0, 1.0 - edge_dist / 0.22) ** 1.7
            # Subtle twin darker tire tracks
            track = math.exp(-((u - 0.31) / 0.08) ** 2) + math.exp(-((u - 0.69) / 0.08) ** 2)
            # Base weathered warm asphalt
            c = n_coarse[y][x]
            f = n_fine[y][x]
            r = 104 + (c - 0.5) * 26 + (f - 0.5) * 18 - track * 14
            g = 97 + (c - 0.5) * 24 + (f - 0.5) * 17 - track * 13
            b = 88 + (c - 0.5) * 20 + (f - 0.5) * 16 - track * 11
            # Blend warm dusty delta sand on edges
            sr = 152 + (f - 0.5) * 18
            sg = 132 + (f - 0.5) * 16
            sb = 102 + (f - 0.5) * 14
            r = r + (sr - r) * dust * 0.78
            g = g + (sg - g) * dust * 0.78
            b = b + (sb - b) * dust * 0.78
            px[x, y] = (clamp_u8(r), clamp_u8(g), clamp_u8(b))
            h[y][x] = f * 0.65 + c * 0.35
    img.save(OUT_DIR / "tex_road_albedo.png")
    height_to_normal(h, 4.0).save(OUT_DIR / "tex_road_normal.png")


def make_ground() -> None:
    """Dry sandy Cauvery delta earth with scattered dry grass patches."""
    size = 512
    n1 = fbm_tile(size, [(4, 1.0), (8, 0.6), (16, 0.4), (32, 0.25)], 40)
    n2 = fbm_tile(size, [(32, 0.5), (64, 0.5), (128, 0.3)], 55)
    img = Image.new("RGB", (size, size))
    px = img.load()
    h = [[0.0] * size for _ in range(size)]
    for y in range(size):
        for x in range(size):
            a = n1[y][x]
            f = n2[y][x]
            # Grass patches where a > 0.54
            grass = max(0.0, min(1.0, (a - 0.48) * 3.2))
            er = 138 + (f - 0.5) * 28
            eg = 112 + (f - 0.5) * 24
            eb = 78 + (f - 0.5) * 18
            gr = 78 + (f - 0.5) * 22
            gg = 102 + (f - 0.5) * 26
            gb = 52 + (f - 0.5) * 16
            px[x, y] = (
                clamp_u8(er + (gr - er) * grass * 0.65),
                clamp_u8(eg + (gg - eg) * grass * 0.65),
                clamp_u8(eb + (gb - eb) * grass * 0.65),
            )
            h[y][x] = f * 0.7 + a * 0.3
    img.save(OUT_DIR / "tex_ground_albedo.png")
    height_to_normal(h, 5.0).save(OUT_DIR / "tex_ground_normal.png")


def make_sidewalk() -> None:
    """Weathered concrete slabs with dusty mortar joints."""
    size = 512
    n = fbm_tile(size, [(4, 0.8), (16, 0.5), (64, 0.35)], 77)
    img = Image.new("RGB", (size, size))
    px = img.load()
    tile = 128
    for y in range(size):
        for x in range(size):
            gx = x % tile
            gy = y % tile
            seam = gx < 4 or gy < 4
            f = n[y][x]
            if seam:
                px[x, y] = (clamp_u8(98 + f * 20), clamp_u8(90 + f * 18), clamp_u8(78 + f * 16))
            else:
                v = 148 + (f - 0.5) * 34
                px[x, y] = (clamp_u8(v + 6), clamp_u8(v + 2), clamp_u8(v - 6))
    img.save(OUT_DIR / "tex_sidewalk_albedo.png")


def make_plaster() -> None:
    """Neutral lime-wash stucco plaster (tinted per house in Godot material)."""
    size = 512
    n1 = fbm_tile(size, [(4, 1.0), (8, 0.6), (16, 0.4), (32, 0.25)], 91)
    n2 = fbm_tile(size, [(64, 0.6), (128, 0.4)], 99)
    img = Image.new("RGB", (size, size))
    px = img.load()
    h = [[0.0] * size for _ in range(size)]
    for y in range(size):
        # Slight damp weathering near bottom edge
        damp = max(0.0, (y / size - 0.72) / 0.28) * 0.22
        for x in range(size):
            c = n1[y][x]
            f = n2[y][x]
            v = 216 + (c - 0.5) * 30 + (f - 0.5) * 16
            v *= (1.0 - damp)
            px[x, y] = (clamp_u8(v), clamp_u8(v * 0.99), clamp_u8(v * 0.96))
            h[y][x] = c * 0.45 + f * 0.55
    img.save(OUT_DIR / "tex_wall_plaster.png")
    height_to_normal(h, 3.0).save(OUT_DIR / "tex_wall_normal.png")


def make_mangalore_tiles() -> None:
    """Classic South Indian ribbed terracotta Mangalore clay roof tiles."""
    size = 512
    n = fbm_tile(size, [(8, 0.9), (32, 0.5), (64, 0.35)], 123)
    img = Image.new("RGB", (size, size))
    px = img.load()
    h = [[0.0] * size for _ in range(size)]
    cols = 16
    rows = 8
    tw = size / cols
    th = size / rows
    for y in range(size):
        ry = int(y / th)
        ly = (y % th) / th
        for x in range(size):
            cx = int(x / tw)
            lx = (x % tw) / tw
            # Rounded half-pipe tile wave + overlap shadow at row edge
            ridge = math.sin(lx * math.pi)
            step = 1.0 - (0.35 if ly < 0.14 else 0.0)
            tile_var = (hash2(cx, ry, 64, 211) - 0.5) * 0.22
            noise_v = (n[y][x] - 0.5) * 0.24
            moss = max(0.0, (n[y][x] - 0.62) * 1.4)
            shade = (0.58 + ridge * 0.42) * step + tile_var * 0.35
            r = (146 + tile_var * 60 + noise_v * 40) * shade
            g = (68 + tile_var * 30 + noise_v * 28) * shade
            b = (42 + tile_var * 18 + noise_v * 20) * shade
            # Subtle weathered dark soot/moss in grooves
            r = r * (1.0 - moss * 0.5) + 52 * (moss * 0.5)
            g = g * (1.0 - moss * 0.5) + 58 * (moss * 0.5)
            b = b * (1.0 - moss * 0.5) + 38 * (moss * 0.5)
            px[x, y] = (clamp_u8(r), clamp_u8(g), clamp_u8(b))
            h[y][x] = ridge * 0.72 + (1.0 - ly) * 0.22 + n[y][x] * 0.06
    img.save(OUT_DIR / "tex_mangalore_tile.png")
    height_to_normal(h, 8.0).save(OUT_DIR / "tex_mangalore_normal.png")


def make_temple_stone() -> None:
    """Weathered carved South Indian granite ashlar blocks."""
    size = 512
    n = fbm_tile(size, [(4, 0.9), (16, 0.6), (64, 0.4)], 303)
    img = Image.new("RGB", (size, size))
    px = img.load()
    h = [[0.0] * size for _ in range(size)]
    row_h = 64
    col_w = 128
    for y in range(size):
        row = y // row_h
        ly = y % row_h
        offset = (col_w // 2) if (row % 2 == 1) else 0
        for x in range(size):
            sx = (x + offset) % size
            col = sx // col_w
            lx = sx % col_w
            mortar = ly < 4 or lx < 4
            bv = (hash2(col, row, 32, 401) - 0.5) * 28.0
            f = n[y][x]
            if mortar:
                px[x, y] = (clamp_u8(78 + f * 18), clamp_u8(72 + f * 16), clamp_u8(62 + f * 14))
                h[y][x] = 0.15
            else:
                r = 140 + bv + (f - 0.5) * 32
                g = 126 + bv * 0.9 + (f - 0.5) * 28
                b = 104 + bv * 0.8 + (f - 0.5) * 24
                px[x, y] = (clamp_u8(r), clamp_u8(g), clamp_u8(b))
                h[y][x] = 0.65 + f * 0.35
    img.save(OUT_DIR / "tex_temple_stone.png")
    height_to_normal(h, 6.0).save(OUT_DIR / "tex_temple_normal.png")


def make_corrugated_awning() -> None:
    """Ribbed corrugated metal shop awning."""
    size = 256
    n = fbm_tile(size, [(8, 0.6), (32, 0.4)], 501)
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            wave = math.sin((x / size) * math.pi * 24.0) * 0.5 + 0.5
            f = n[y][x]
            r = 46 + wave * 34 + (f - 0.5) * 18
            g = 96 + wave * 42 + (f - 0.5) * 18
            b = 144 + wave * 46 + (f - 0.5) * 20
            px[x, y] = (clamp_u8(r), clamp_u8(g), clamp_u8(b))
    img.save(OUT_DIR / "tex_shop_corrugated.png")


def make_sky_panorama() -> None:
    """Natural 1024x512 equirectangular Tamil Nadu partly-cloudy tropical daylight sky."""
    w, h = 1024, 512
    clouds = fbm_tile(512, [(4, 1.0), (8, 0.6), (16, 0.35), (32, 0.18)], 707)
    img = Image.new("RGB", (w, h))
    px = img.load()

    # Soft sun disc roughly matching SunLight direction
    sun_u, sun_v = 0.62, 0.31
    for y in range(h):
        v = y / (h - 1)
        # Upper hemisphere: v in [0.0, 0.5]
        elev = max(0.0, 1.0 - v * 2.0)  # 1 at zenith, 0 at horizon
        for x in range(w):
            u = x / w
            if v <= 0.5:
                # Sky gradient: warm hazy horizon -> soft tropical cerulean zenith
                t = elev ** 0.62
                sr = 188 + (78 - 188) * t
                sg = 198 + (136 - 198) * t
                sb = 204 + (196 - 204) * t

                # Soft wispy cumulus clouds concentrated in mid-sky
                cu = int((u * 512) % 512)
                cv = int((v * 2.0 * 512) % 512)
                cn = clouds[cv][cu]
                cloud_mask = max(0.0, min(1.0, (cn - 0.44) * 2.6))
                # Fade clouds smoothly at horizon & zenith
                band = math.sin(max(0.0, min(1.0, elev)) * math.pi) ** 0.55
                cm = cloud_mask * band * 0.72
                cr = 232 - (1.0 - cn) * 22
                cg = 232 - (1.0 - cn) * 22
                cb = 230 - (1.0 - cn) * 18
                sr = sr + (cr - sr) * cm
                sg = sg + (cg - sg) * cm
                sb = sb + (cb - sb) * cm

                # Subtle warm sun halo
                du = min(abs(u - sun_u), 1.0 - abs(u - sun_u)) * 2.0
                dv = (v - sun_v) * 2.0
                d2 = du * du + dv * dv
                halo = math.exp(-d2 * 18.0) * 0.32
                core = math.exp(-d2 * 900.0) * 0.55
                sr = sr + (255 - sr) * (halo + core)
                sg = sg + (242 - sg) * (halo + core)
                sb = sb + (214 - sb) * (halo + core)
                px[x, y] = (clamp_u8(sr), clamp_u8(sg), clamp_u8(sb))
            else:
                # Warm muted delta horizon ground bounce below horizon
                gt = min(1.0, (v - 0.5) * 2.0)
                px[x, y] = (
                    clamp_u8(168 + (86 - 168) * gt),
                    clamp_u8(166 + (96 - 166) * gt),
                    clamp_u8(150 + (72 - 150) * gt),
                )
    img.filter(ImageFilter.GaussianBlur(radius=0.8)).save(OUT_DIR / "tex_sky_kmk.png")


def make_shop_sign(filename: str, title: str, subtitle: str, bg: tuple[int, int, int], fg: tuple[int, int, int], border: tuple[int, int, int]) -> None:
    w, h = 512, 128
    img = Image.new("RGB", (w, h), bg)
    draw = ImageDraw.Draw(img)
    draw.rectangle([4, 4, w - 5, h - 5], outline=border, width=6)
    font_size = 40
    try:
        font_lg = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", font_size)
        while font_size > 20 and draw.textbbox((0, 0), title, font=font_lg)[2] > w - 48:
            font_size -= 2
            font_lg = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", font_size)
        font_sm = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 22)
    except OSError:
        font_lg = ImageFont.load_default()
        font_sm = ImageFont.load_default()
    tb = draw.textbbox((0, 0), title, font=font_lg)
    tw = tb[2] - tb[0]
    draw.text(((w - tw) / 2, 22), title, fill=fg, font=font_lg)
    sb = draw.textbbox((0, 0), subtitle, font=font_sm)
    sw = sb[2] - sb[0]
    draw.text(((w - sw) / 2, 78), subtitle, fill=fg, font=font_sm)
    img.save(OUT_DIR / filename)


def main() -> None:
    make_road()
    make_ground()
    make_sidewalk()
    make_plaster()
    make_mangalore_tiles()
    make_temple_stone()
    make_corrugated_awning()
    make_sky_panorama()
    make_shop_sign("sign_kaveri.png", "KAVERI TEA STALL", "HOT COFFEE & SNACKS", (24, 62, 118), (248, 224, 130), (225, 185, 70))
    make_shop_sign("sign_ponni.png", "PONNI SILKS", "SAREES & TEXTILES", (118, 28, 38), (248, 236, 200), (220, 178, 72))
    make_shop_sign("sign_cholan.png", "CHOLAN BAKERY", "BREAD & SWEETS", (176, 86, 26), (252, 248, 238), (242, 206, 120))
    make_shop_sign("sign_delta.png", "DELTA MOTORS", "BIKE SERVICE & SPARES", (26, 46, 86), (246, 214, 72), (210, 168, 42))
    make_shop_sign("sign_vannam.png", "VANNAM MEDICALS", "24 HRS PHARMACY", (22, 108, 104), (245, 250, 248), (186, 228, 220))
    make_shop_sign("sign_bus_stand.png", "MARUDHAM BUS STAND", "CENTRAL TOWN TERMINUS", (24, 92, 54), (248, 242, 200), (235, 205, 92))
    make_shop_sign("sign_lodge.png", "MARUDHAM LODGE", "ROOMS & STAY", (166, 38, 92), (252, 246, 248), (242, 198, 214))
    make_shop_sign("sign_diner.png", "DELTA DINER", "SOUTH INDIAN MEALS", (184, 92, 22), (255, 248, 228), (248, 216, 128))
    print("Generated textures in:", OUT_DIR)
    for p in sorted(OUT_DIR.glob("*.png")):
        im = Image.open(p)
        print(f"  {p.name}: {im.size[0]}x{im.size[1]} ({p.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
