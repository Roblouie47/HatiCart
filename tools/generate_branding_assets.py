from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parents[1]

BRAND_ORANGE = "#F29A4A"
BRAND_ORANGE_SOFT = "#F6B26A"
BRAND_ORANGE_DEEP = "#D97828"
BRAND_BG = "#0D0F12"
BRAND_SURFACE = "#15181C"
BRAND_OUTLINE = "#2E343C"

ANDROID_MIPMAPS = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}

IOS_APP_ICONS = {
    "Icon-App-20x20@1x.png": 20,
    "Icon-App-20x20@2x.png": 40,
    "Icon-App-20x20@3x.png": 60,
    "Icon-App-29x29@1x.png": 29,
    "Icon-App-29x29@2x.png": 58,
    "Icon-App-29x29@3x.png": 87,
    "Icon-App-40x40@1x.png": 40,
    "Icon-App-40x40@2x.png": 80,
    "Icon-App-40x40@3x.png": 120,
    "Icon-App-60x60@2x.png": 120,
    "Icon-App-60x60@3x.png": 180,
    "Icon-App-76x76@1x.png": 76,
    "Icon-App-76x76@2x.png": 152,
    "Icon-App-83.5x83.5@2x.png": 167,
    "Icon-App-1024x1024@1x.png": 1024,
}


def hex_rgba(value: str, alpha: int = 255):
    value = value.lstrip("#")
    return tuple(int(value[i : i + 2], 16) for i in (0, 2, 4)) + (alpha,)


def rounded_mask(size: int, radius: int) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle((0, 0, size - 1, size - 1), radius=radius, fill=255)
    return mask


def orange_gradient(size: int) -> Image.Image:
    top = hex_rgba(BRAND_ORANGE_SOFT)
    bottom = hex_rgba(BRAND_ORANGE_DEEP)
    image = Image.new("RGBA", (size, size))
    pixels = image.load()
    for y in range(size):
        for x in range(size):
            mix = ((x * 0.42) + (y * 0.58)) / max(1, (size - 1))
            r = int(top[0] + (bottom[0] - top[0]) * mix)
            g = int(top[1] + (bottom[1] - top[1]) * mix)
            b = int(top[2] + (bottom[2] - top[2]) * mix)
            pixels[x, y] = (r, g, b, 255)
    return image


def draw_mark(
    image: Image.Image,
    color: tuple[int, int, int, int],
    tile_mode: bool,
):
    draw = ImageDraw.Draw(image)
    size = image.size[0]
    stroke = max(18, size // 18)
    body_left = int(size * 0.23)
    body_top = int(size * 0.33)
    body_right = int(size * 0.77)
    body_bottom = int(size * 0.79)
    body_radius = int(size * 0.12)

    handle_left = int(size * 0.33)
    handle_top = int(size * 0.21)
    handle_right = int(size * 0.67)
    handle_bottom = int(size * 0.51)

    draw.rounded_rectangle(
        (body_left, body_top, body_right, body_bottom),
        radius=body_radius,
        outline=color,
        width=stroke,
    )
    draw.arc(
        (handle_left, handle_top, handle_right, handle_bottom),
        start=198,
        end=342,
        fill=color,
        width=stroke,
    )

    divider_width = max(16, stroke // 2)
    divider_top = int(size * 0.44)
    divider_bottom = int(size * 0.68)
    divider_left = (size - divider_width) // 2
    draw.rounded_rectangle(
        (divider_left, divider_top, divider_left + divider_width, divider_bottom),
        radius=divider_width // 2,
        fill=color,
    )

    cross_height = divider_width
    cross_left = int(size * 0.36)
    cross_top = int(size * 0.51)
    cross_right = int(size * 0.64)
    draw.rounded_rectangle(
        (cross_left, cross_top, cross_right, cross_top + cross_height),
        radius=cross_height // 2,
        fill=color,
    )

    if tile_mode:
        glow = Image.new("RGBA", image.size, (0, 0, 0, 0))
        glow_draw = ImageDraw.Draw(glow)
        glow_draw.rounded_rectangle(
            (
                body_left - stroke // 2,
                body_top - stroke // 2,
                body_right + stroke // 2,
                body_bottom + stroke // 2,
            ),
            radius=body_radius + stroke // 2,
            outline=hex_rgba(BRAND_ORANGE, 74),
            width=max(14, stroke),
        )
        glow = glow.filter(ImageFilter.GaussianBlur(radius=max(8, size // 36)))
        image.alpha_composite(glow)


def generate_icon_tile(size: int) -> Image.Image:
    image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    mask = rounded_mask(size, int(size * 0.22))
    base = Image.new("RGBA", (size, size), hex_rgba(BRAND_SURFACE))
    image.paste(base, (0, 0), mask)

    top_glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    top_glow_draw = ImageDraw.Draw(top_glow)
    top_glow_draw.ellipse(
        (
            int(size * -0.05),
            int(size * -0.1),
            int(size * 0.82),
            int(size * 0.58),
        ),
        fill=hex_rgba(BRAND_ORANGE_SOFT, 50),
    )
    top_glow = top_glow.filter(ImageFilter.GaussianBlur(radius=max(16, size // 18)))
    image.alpha_composite(top_glow)

    bottom_glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bottom_glow_draw = ImageDraw.Draw(bottom_glow)
    bottom_glow_draw.ellipse(
        (
            int(size * 0.35),
            int(size * 0.48),
            int(size * 1.02),
            int(size * 1.08),
        ),
        fill=hex_rgba(BRAND_ORANGE_DEEP, 34),
    )
    bottom_glow = bottom_glow.filter(ImageFilter.GaussianBlur(radius=max(20, size // 14)))
    image.alpha_composite(bottom_glow)

    overlay = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    overlay_draw = ImageDraw.Draw(overlay)
    overlay_draw.rounded_rectangle(
        (int(size * 0.06), int(size * 0.06), int(size * 0.94), int(size * 0.94)),
        radius=int(size * 0.19),
        outline=hex_rgba(BRAND_ORANGE_SOFT, 54),
        width=max(2, size // 70),
    )
    overlay_draw.rounded_rectangle(
        (1, 1, size - 2, size - 2),
        radius=int(size * 0.22),
        outline=hex_rgba(BRAND_OUTLINE, 220),
        width=max(2, size // 120),
    )
    image.alpha_composite(overlay)
    draw_mark(image, hex_rgba(BRAND_ORANGE), tile_mode=True)
    return image


def generate_transparent_mark(size: int) -> Image.Image:
    image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw_mark(image, hex_rgba(BRAND_ORANGE), tile_mode=False)
    return image


def generate_preview():
    width, height = 1280, 820
    image = Image.new("RGBA", (width, height), hex_rgba(BRAND_BG))
    draw = ImageDraw.Draw(image)

    card = (90, 120, 1190, 720)
    draw.rounded_rectangle(card, radius=42, fill=hex_rgba(BRAND_SURFACE), outline=hex_rgba(BRAND_OUTLINE))

    tile = generate_icon_tile(360)
    image.alpha_composite(tile, (140, 240))

    mark = generate_transparent_mark(200)
    image.alpha_composite(mark, (910, 170))

    font_bold_path = Path("C:/Windows/Fonts/seguiemj.ttf")
    if not font_bold_path.exists():
        font_bold_path = Path("C:/Windows/Fonts/segoeuib.ttf")
    font_regular_path = Path("C:/Windows/Fonts/segoeui.ttf")

    title_font = ImageFont.truetype(str(font_bold_path), 96)
    subtitle_font = ImageFont.truetype(str(font_regular_path), 34)
    body_font = ImageFont.truetype(str(font_regular_path), 30)

    draw.text((560, 290), "HatiCart", fill=hex_rgba("#F6F3EE"), font=title_font)
    draw.text((560, 395), "Classic mark, orange theme", fill=hex_rgba(BRAND_ORANGE), font=subtitle_font)
    draw.text(
        (560, 460),
        "Restores the familiar HatiCart bag silhouette\n"
        "and shifts it into the dark orange brand system.",
        fill=hex_rgba("#B3B8C1"),
        font=body_font,
        spacing=8,
    )

    image.save(ROOT / "assets/branding/haticart_logo_preview.png")


def save_png(image: Image.Image, path: Path):
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="PNG")


def generate_launch_logo(size: int) -> Image.Image:
    logo = generate_transparent_mark(size)
    return logo.filter(ImageFilter.GaussianBlur(radius=max(0, size // 120)))


def main():
    branding_dir = ROOT / "assets/branding"
    branding_dir.mkdir(parents=True, exist_ok=True)

    app_icon = generate_icon_tile(1024)
    transparent_mark = generate_transparent_mark(1024)

    save_png(app_icon, branding_dir / "haticart_app_icon_1024.png")
    save_png(app_icon.resize((512, 512), Image.Resampling.LANCZOS), branding_dir / "haticart_store_icon_512.png")
    save_png(transparent_mark.resize((420, 420), Image.Resampling.LANCZOS), branding_dir / "haticart_mark_orange.png")

    for folder, size in ANDROID_MIPMAPS.items():
        save_png(app_icon.resize((size, size), Image.Resampling.LANCZOS), ROOT / "android/app/src/main/res" / folder / "ic_launcher.png")

    splash_logo = generate_transparent_mark(320)
    save_png(splash_logo, ROOT / "android/app/src/main/res/drawable/splash_logo.png")

    ios_icon_dir = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for filename, size in IOS_APP_ICONS.items():
        save_png(
            app_icon.resize((size, size), Image.Resampling.LANCZOS),
            ios_icon_dir / filename,
        )

    ios_launch_dir = ROOT / "ios/Runner/Assets.xcassets/LaunchImage.imageset"
    for filename, size in (
        ("LaunchImage.png", 160),
        ("LaunchImage@2x.png", 320),
        ("LaunchImage@3x.png", 480),
    ):
        save_png(generate_launch_logo(size), ios_launch_dir / filename)

    generate_preview()

    print("Branding assets generated.")


if __name__ == "__main__":
    main()
