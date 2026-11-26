"""Dibuja las texturas de los procs del druida.

- leaf_glow.tga y leaf_core.tga: 16 fotogramas (4x4 de 64x256) de hojas que suben girando y
  meciéndose, para una animación FlipBook que se repite sin corte: en una vuelta cada hoja sube una o
  dos alturas enteras y su giro y su vaivén dependen de la altura. Clearcasting (Omen of Clarity). El
  brillo y el núcleo van aparte para teñir el brillo con tu color y dejar el núcleo casi blanco.
- moon_glow.tga y moon_core.tga: una luna creciente (128x128), quieta: la animan el juego con la
  transparencia y la escala. Eclipse.
- sun_glow.tga y sun_core.tga: 16 fotogramas (4x4 de 256x128) de un anillo de rayos visto en el
  suelo, girando un doceavo de vuelta: con doce rayos iguales, la vuelta empalma. Nature's Grace.
- claw_glow.tga y claw_core.tga: tres zarpazos en el suelo (256x128), quietos. Poised.
- swirl_glow.tga y swirl_core.tga: 16 fotogramas (4x4 de 256x128) de un remolino de tres estelas
  alrededor de la cintura, girando un tercio de vuelta: con tres estelas iguales, la vuelta empalma.
  Nature's Swiftness.
- mote_glow.tga y mote_core.tga: 16 fotogramas (4x4 de 128x256) de chispas que suben, como las hojas.
  Innervate.
- proc_aura.tga: un brillo alargado detrás de cada columna de hojas.
- proc_spot.tga: un brillo redondo para los destellos.

Todo en blanco: el color lo pone el juego (SetVertexColor) y la transparencia es la intensidad.
Uso: python -I make_procs.py <carpeta media del addon>
Necesita: pip install pillow
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SS = 4  # se dibuja grande y se reduce para suavizar bordes
COLS, ROWS = 4, 4
FRAMES = COLS * ROWS

LFW, LFH = 64, 256  # un fotograma de las hojas: estrecho, las hojas juntas
SFW, SFH = 256, 128  # un fotograma del anillo de rayos
SQUASH = 0.38  # un círculo en el suelo, visto desde la cámara: más ancho que alto
RX = 106  # radio del anillo en píxeles finales, a lo ancho
MOON = 128


def stretch(img, gain):
    """Sube la intensidad sin pasar de 255"""
    return img.point(lambda v: min(255, int(v * gain)))


def white(alpha):
    img = Image.new("RGBA", alpha.size, (255, 255, 255, 0))
    img.putalpha(alpha)
    return img


def sheet(frames, fw, fh):
    out = Image.new("L", (fw * COLS, fh * ROWS), 0)
    for n, frame in enumerate(frames):
        out.paste(frame, ((n % COLS) * fw, (n // COLS) * fh))
    return out


# ---------------------------------------------------------------- Hojas

def leaves(seed):
    """Las hojas de una columna: dónde, lo grandes, lo rápidas y cómo giran"""
    rng = random.Random(seed)
    out = []
    for i in range(5):
        out.append(dict(
            x=rng.uniform(-7, 7),
            size=rng.uniform(15, 21),
            laps=1 if i % 3 else 2,  # alturas enteras por vuelta: la animación empalma
            phase=rng.uniform(0, 1),
            sway=rng.uniform(3.0, 5.5),
            wobble=rng.uniform(0, math.tau),
            spin=rng.choice((-1, 1)) * rng.choice((1, 2)),  # vueltas enteras por altura
            power=rng.uniform(0.6, 1.0),
        ))
    return out


def leaf_shape(cx, cy, size, angle, scale):
    """Una hoja: dos arcos que se juntan en las puntas, girada angle"""
    pts = []
    n = 18
    length, width = size * scale * SS, size * 0.42 * scale * SS
    for side in (1, -1):
        rng = range(n + 1) if side == 1 else range(n, -1, -1)
        for k in rng:
            t = k / n
            x = length * (t - 0.5)
            y = side * width * math.sin(math.pi * t) ** 0.9 * (1 - 0.25 * t)
            pts.append((cx + x * math.cos(angle) - y * math.sin(angle), cy + x * math.sin(angle) + y * math.cos(angle)))
    return pts


def leaf_layer(ls, t, scale, power=1.0, rib=False):
    w, h = LFW * SS, LFH * SS
    img = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(img)
    for lf in ls:
        y0 = ((lf["phase"] - lf["laps"] * t) % 1.0) * h  # sube: la y baja con el tiempo
        for shift in (-h, 0, h):  # la que sale por arriba entra por abajo
            y = y0 + shift
            if y < -40 * SS or y > h + 40 * SS:
                continue
            x = w / 2 + lf["x"] * SS + lf["sway"] * SS * math.sin(math.tau * 1.5 * y / h + lf["wobble"])
            angle = lf["wobble"] + lf["spin"] * math.tau * y / h
            fill = int(255 * lf["power"] * power)
            d.polygon(leaf_shape(x, y, lf["size"], angle, scale), fill=fill)
            if rib:
                # El nervio: una línea oscura por el medio
                half = lf["size"] * scale * SS * 0.42
                d.line((x - half * math.cos(angle), y - half * math.sin(angle),
                        x + half * math.cos(angle), y + half * math.sin(angle)), fill=int(fill * 0.45), width=SS)
    return img


def fade_ends(img, edge=0.2):
    """Se apaga suave arriba y abajo, para que las hojas aparezcan y se vayan sin corte"""
    mask = Image.new("L", (1, img.size[1]))
    for y in range(img.size[1]):
        t = y / (img.size[1] - 1)
        e = min(t, 1 - t) / edge
        mask.putpixel((0, y), int(255 * min(1.0, e) ** 1.6))
    return ImageChops.multiply(img, mask.resize(img.size))


def leaf_sheets():
    ls = leaves(7070)
    glows, cores = [], []
    for n in range(FRAMES):
        t = n / FRAMES
        glow = ImageChops.add(stretch(leaf_layer(ls, t, 1.6).filter(ImageFilter.GaussianBlur(3.5 * SS)), 1.5),
                              stretch(leaf_layer(ls, t, 1.3).filter(ImageFilter.GaussianBlur(1.6 * SS)), 1.3))
        core = leaf_layer(ls, t, 1.0, rib=True).filter(ImageFilter.GaussianBlur(0.3 * SS))
        glows.append(fade_ends(glow).resize((LFW, LFH), Image.LANCZOS))
        cores.append(fade_ends(core).resize((LFW, LFH), Image.LANCZOS))
    return white(sheet(glows, LFW, LFH)), white(sheet(cores, LFW, LFH))


# ---------------------------------------------------------------- Luna

def crescent(scale_r, power=1.0):
    """Una luna creciente: un círculo menos otro desplazado hacia arriba a la derecha"""
    s = MOON * SS
    img = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(img)
    r = s * 0.34 * scale_r
    cx, cy = s / 2, s / 2
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=int(255 * power))
    cut = Image.new("L", (s, s), 0)
    dc = ImageDraw.Draw(cut)
    ox, oy, rc = r * 0.42, -r * 0.3, r * 0.92
    dc.ellipse((cx + ox - rc, cy + oy - rc, cx + ox + rc, cy + oy + rc), fill=255)
    return ImageChops.subtract(img, cut)


def moon_images():
    core = crescent(1.0).filter(ImageFilter.GaussianBlur(0.5 * SS))
    glow = ImageChops.add(stretch(crescent(1.15).filter(ImageFilter.GaussianBlur(7 * SS)), 1.8),
                          stretch(crescent(1.05).filter(ImageFilter.GaussianBlur(2.5 * SS)), 1.1))
    return [white(layer.resize((MOON, MOON), Image.LANCZOS)) for layer in (glow, core)]


# ---------------------------------------------------------------- Anillo de rayos

def ground(angle, radius):
    """Un punto del círculo del suelo, visto desde la cámara (y hacia abajo)"""
    return (SFW / 2 + RX * radius * math.cos(angle)) * SS, (SFH / 2 + RX * SQUASH * radius * math.sin(angle)) * SS


def rays_layer(turn, scale, power=1.0):
    """Doce rayos de punta, del anillo de dentro hacia fuera, girados turn (0 a 1 de un doceavo)"""
    img = Image.new("L", (SFW * SS, SFH * SS), 0)
    d = ImageDraw.Draw(img)
    step = math.tau / 12
    for i in range(12):
        a = i * step + turn * step
        half = step * 0.13 * scale
        inner, outer = 0.5, 0.98 if i % 2 == 0 else 0.84
        base_l, base_r = ground(a - half, inner), ground(a + half, inner)
        tip = ground(a, outer)
        depth = 0.75 + 0.25 * (1 + math.sin(a)) / 2  # lo de delante un poco más fuerte
        d.polygon((base_l, tip, base_r), fill=int(255 * power * depth))
    # Un círculo fino por dentro
    pts = [ground(k / 120 * math.tau, 0.46) for k in range(121)]
    d.line(pts, fill=int(200 * power), width=max(1, round(1.2 * scale * SS)))
    return img


def sun_sheets():
    glows, cores = [], []
    for n in range(FRAMES):
        t = n / FRAMES
        glow = ImageChops.add(stretch(rays_layer(t, 2.2).filter(ImageFilter.GaussianBlur(4 * SS)), 2.0),
                              stretch(rays_layer(t, 1.5).filter(ImageFilter.GaussianBlur(1.4 * SS)), 1.2))
        core = rays_layer(t, 1.0).filter(ImageFilter.GaussianBlur(0.3 * SS))
        glows.append(glow.resize((SFW, SFH), Image.LANCZOS))
        cores.append(core.resize((SFW, SFH), Image.LANCZOS))
    return white(sheet(glows, SFW, SFH)), white(sheet(cores, SFW, SFH))


# ---------------------------------------------------------------- Zarpazos

def taper(d, pts, width, power):
    """Un trazo que engorda hacia el medio y se afila en las puntas"""
    n = len(pts) - 1
    for k in range(n):
        s = (k + 0.5) / n
        w = width * math.sin(math.pi * s) ** 0.8
        (ax, ay), (bx, by) = pts[k], pts[k + 1]
        if w > 0.2:
            d.line((ax, ay, bx, by), fill=int(255 * power), width=max(1, round(w)))
            r = w / 2
            d.ellipse((bx - r, by - r, bx + r, by + r), fill=int(255 * power))


def claws_layer(scale, power=1.0):
    """Tres zarpazos curvos, uno al lado del otro, tumbados en el suelo"""
    img = Image.new("L", (SFW * SS, SFH * SS), 0)
    d = ImageDraw.Draw(img)
    for i, off in enumerate((-34, 0, 34)):
        pts = []
        for k in range(25):
            t = k / 24
            x = SFW / 2 + off + (t - 0.5) * 64 + 10 * math.sin(math.pi * t)
            y = SFH / 2 + (t - 0.5) * 70 * SQUASH * 2.2 - 4 * math.sin(math.pi * t)
            pts.append((x * SS, y * SS))
        taper(d, pts, (7 if i == 1 else 6) * scale * SS, power)
    return img


def claw_images():
    core = claws_layer(1.0).filter(ImageFilter.GaussianBlur(0.4 * SS))
    glow = ImageChops.add(stretch(claws_layer(2.4).filter(ImageFilter.GaussianBlur(4 * SS)), 1.7),
                          stretch(claws_layer(1.5).filter(ImageFilter.GaussianBlur(1.5 * SS)), 1.1))
    return [white(layer.resize((SFW, SFH), Image.LANCZOS)) for layer in (glow, core)]


# ---------------------------------------------------------------- Remolino

def swirl_layer(turn, scale, power=1.0):
    """Tres estelas alrededor de la cintura, giradas turn (0 a 1 de un tercio de vuelta)"""
    img = Image.new("L", (SFW * SS, SFH * SS), 0)
    d = ImageDraw.Draw(img)
    step = math.tau / 3
    for i in range(3):
        head = i * step + turn * step
        n = 30
        for k in range(n):
            # De la cola (fina, tenue) a la cabeza (gruesa, fuerte)
            s0, s1 = k / n, (k + 1) / n
            a0, a1 = head - step * 0.7 * (1 - s0), head - step * 0.7 * (1 - s1)
            (ax, ay), (bx, by) = ground(a0, 0.82), ground(a1, 0.82)
            w = 4.2 * scale * SS * s1 ** 1.5 * (0.75 + 0.25 * (1 + math.sin(a1)) / 2)
            fill = int(255 * power * (0.25 + 0.75 * s1))
            if w > 0.2:
                d.line((ax, ay, bx, by), fill=fill, width=max(1, round(w)))
                r = w / 2
                d.ellipse((bx - r, by - r, bx + r, by + r), fill=fill)
    return img


def swirl_sheets():
    glows, cores = [], []
    for n in range(FRAMES):
        t = n / FRAMES
        glow = ImageChops.add(stretch(swirl_layer(t, 2.4).filter(ImageFilter.GaussianBlur(4 * SS)), 1.8),
                              stretch(swirl_layer(t, 1.5).filter(ImageFilter.GaussianBlur(1.4 * SS)), 1.2))
        core = swirl_layer(t, 1.0).filter(ImageFilter.GaussianBlur(0.3 * SS))
        glows.append(glow.resize((SFW, SFH), Image.LANCZOS))
        cores.append(core.resize((SFW, SFH), Image.LANCZOS))
    return white(sheet(glows, SFW, SFH)), white(sheet(cores, SFW, SFH))


# ---------------------------------------------------------------- Chispas

MFW, MFH = 128, 256  # un fotograma de las chispas


def motes(seed):
    rng = random.Random(seed)
    return [dict(x=rng.uniform(-40, 40), size=rng.uniform(2.2, 4.0), laps=1 if i % 3 else 2,
                 phase=rng.uniform(0, 1), sway=rng.uniform(2, 6), wobble=rng.uniform(0, math.tau),
                 power=rng.uniform(0.5, 1.0)) for i in range(12)]


def motes_layer(ms, t, scale, glint=False):
    w, h = MFW * SS, MFH * SS
    img = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(img)
    for m in ms:
        y0 = ((m["phase"] - m["laps"] * t) % 1.0) * h
        for shift in (-h, 0, h):
            y = y0 + shift
            if y < -20 * SS or y > h + 20 * SS:
                continue
            x = w / 2 + m["x"] * SS + m["sway"] * SS * math.sin(math.tau * 2 * y / h + m["wobble"])
            r = m["size"] * scale * SS
            fill = int(255 * m["power"])
            d.ellipse((x - r, y - r, x + r, y + r), fill=fill)
            if glint:
                # Una crucecita de luz en cada chispa
                g = r * 2.6
                d.line((x - g, y, x + g, y), fill=int(fill * 0.7), width=max(1, SS // 2))
                d.line((x, y - g, x, y + g), fill=int(fill * 0.7), width=max(1, SS // 2))
    return img


def mote_sheets():
    ms = motes(2929)
    glows, cores = [], []
    for n in range(FRAMES):
        t = n / FRAMES
        glow = stretch(motes_layer(ms, t, 2.6).filter(ImageFilter.GaussianBlur(3.5 * SS)), 2.0)
        core = motes_layer(ms, t, 1.0, glint=True).filter(ImageFilter.GaussianBlur(0.3 * SS))
        glows.append(fade_ends(glow).resize((MFW, MFH), Image.LANCZOS))
        cores.append(fade_ends(core).resize((MFW, MFH), Image.LANCZOS))
    return white(sheet(glows, MFW, MFH)), white(sheet(cores, MFW, MFH))


# ---------------------------------------------------------------- Brillos

def soft(w, h, sx, sy):
    """Una campana suave que llega a cero en los bordes"""
    alpha = Image.new("L", (w, h))
    for y in range(h):
        for x in range(w):
            dx, dy = (x + 0.5) / w * 2 - 1, (y + 0.5) / h * 2 - 1
            bell = math.exp(-(dx * dx) / sx - (dy * dy) / sy)
            edge = max(0.0, 1 - dx * dx) * max(0.0, 1 - dy * dy)
            alpha.putpixel((x, y), int(255 * bell * edge))
    return white(alpha)


if __name__ == "__main__":
    media = Path(sys.argv[1])
    glow, core = leaf_sheets()
    glow.save(media / "leaf_glow.tga")
    core.save(media / "leaf_core.tga")
    glow, core = moon_images()
    glow.save(media / "moon_glow.tga")
    core.save(media / "moon_core.tga")
    glow, core = sun_sheets()
    glow.save(media / "sun_glow.tga")
    core.save(media / "sun_core.tga")
    glow, core = claw_images()
    glow.save(media / "claw_glow.tga")
    core.save(media / "claw_core.tga")
    glow, core = swirl_sheets()
    glow.save(media / "swirl_glow.tga")
    core.save(media / "swirl_core.tga")
    glow, core = mote_sheets()
    glow.save(media / "mote_glow.tga")
    core.save(media / "mote_core.tga")
    soft(64, 256, 0.16, 0.3).save(media / "proc_aura.tga")
    soft(128, 128, 0.22, 0.22).save(media / "proc_spot.tga")
    print("leaf, moon, sun, claw, swirl, mote (glow y core), proc_aura, proc_spot")
