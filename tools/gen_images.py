#!/usr/bin/env python3
"""Gera as imagens do MeloPlayer sem dependencia externa (so zlib + struct).

Uso: python3 tools/gen_images.py [diretorio_de_saida]
Padrao: images/

Tudo e desenhado por codigo de proposito: os arquivos saem com poucos KB,
o que mantem o canal leve e o sideload rapido.
"""

import math
import os
import struct
import sys
import zlib

# Mesma paleta dos componentes: preto, grafite, acento turquesa, ambar.
INK = (0x00, 0x00, 0x00)
PANEL = (0x1C, 0x1C, 0x1E)
ACCENT = (0x2D, 0xD4, 0xBF)
# Icones da barra lateral saem brancos: a cena tinge com blendColor (prata
# parado, preto no foco), sem um PNG por estado.
ICON = (0xFF, 0xFF, 0xFF)
GOLD = (0xF5, 0xB3, 0x42)
WHITE = (0xFF, 0xFF, 0xFF)
MUTED = (0x8E, 0x8E, 0x93)

# Fonte 5x7 desenhada a mao, apenas com as letras usadas nas imagens.
GLYPHS = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10001", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
}

GLYPH_W = 5
GLYPH_H = 7


def text_width(label, scale, spacing=1):
    return len(label) * (GLYPH_W + spacing) * scale - spacing * scale


class Canvas:
    def __init__(self, width, height, color):
        self.w = width
        self.h = height
        self.channels = len(color)
        self.px = [[color] * width for _ in range(height)]

    def rect(self, x, y, w, h, color):
        for row in range(max(0, y), min(self.h, y + h)):
            line = self.px[row]
            for col in range(max(0, x), min(self.w, x + w)):
                line[col] = color

    def triangle_right(self, x, y, w, h, color):
        """Triangulo apontando para a direita, inscrito no retangulo dado."""
        cy = y + h / 2.0
        for row in range(max(0, y), min(self.h, y + h)):
            progress = abs(row + 0.5 - cy) / (h / 2.0)
            span = int(round(w * (1.0 - progress)))
            self.rect(x, row, span, 1, color)

    def polygon(self, points, color):
        ys = [p[1] for p in points]
        for row in range(max(0, int(min(ys))), min(self.h, int(max(ys)) + 1)):
            crossings = []
            cy = row + 0.5
            for i in range(len(points)):
                x1, y1 = points[i]
                x2, y2 = points[(i + 1) % len(points)]
                if (y1 <= cy < y2) or (y2 <= cy < y1):
                    crossings.append(x1 + (cy - y1) * (x2 - x1) / (y2 - y1))
            crossings.sort()
            for i in range(0, len(crossings) - 1, 2):
                start = int(round(crossings[i]))
                end = int(round(crossings[i + 1]))
                self.rect(start, row, max(1, end - start), 1, color)

    def disc(self, cx, cy, radius, color):
        for row in range(max(0, int(cy - radius)), min(self.h, int(cy + radius) + 1)):
            dy = row + 0.5 - cy
            if abs(dy) > radius:
                continue
            half = (radius * radius - dy * dy) ** 0.5
            self.rect(int(round(cx - half)), row, int(round(2 * half)), 1, color)

    def ring(self, cx, cy, radius, thickness, color):
        self.disc(cx, cy, radius, color)
        self.disc(cx, cy, radius - thickness, (0, 0, 0, 0) if self.channels == 4 else INK)

    def line(self, x1, y1, x2, y2, thickness, color):
        steps = int(max(abs(x2 - x1), abs(y2 - y1))) + 1
        for i in range(steps):
            t = i / max(1, steps - 1)
            cx = x1 + (x2 - x1) * t
            cy = y1 + (y2 - y1) * t
            self.rect(int(cx - thickness / 2), int(cy - thickness / 2), thickness, thickness, color)

    def text(self, x, y, label, scale, color, spacing=1):
        cursor = x
        for char in label.upper():
            glyph = GLYPHS.get(char)
            if glyph is not None:
                for gy, line in enumerate(glyph):
                    for gx, bit in enumerate(line):
                        if bit == "1":
                            self.rect(cursor + gx * scale, y + gy * scale, scale, scale, color)
            cursor += (GLYPH_W + spacing) * scale

    def write(self, path):
        raw = bytearray()
        for row in self.px:
            raw.append(0)
            for pixel in row:
                raw += bytes(pixel)

        def chunk(kind, data):
            return (
                struct.pack(">I", len(data))
                + kind
                + data
                + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
            )

        color_type = 6 if self.channels == 4 else 2
        header = struct.pack(">IIBBBBB", self.w, self.h, 8, color_type, 0, 0, 0)
        blob = (
            b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", header)
            + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
            + chunk(b"IEND", b"")
        )
        with open(path, "wb") as handle:
            handle.write(blob)


def wordmark(canvas, x, y, scale, top_color=WHITE, bottom_color=GOLD):
    """Desenha LIBRE sobre TV alinhados a esquerda. Devolve a largura usada."""
    small = max(1, int(scale * 0.65))
    canvas.text(x, y, "LIBRE", scale, top_color)
    canvas.text(x, y + GLYPH_H * scale + scale, "TV", small, bottom_color)
    return max(text_width("LIBRE", scale), text_width("TV", small))


def wordmark_height(scale):
    small = max(1, int(scale * 0.65))
    return GLYPH_H * scale + scale + GLYPH_H * small


def focus_icon(width, height):
    c = Canvas(width, height, (0x0A, 0x0A, 0x0D))
    bar = max(4, height // 28)
    c.rect(0, height - bar, width, bar, GOLD)
    scale = max(2, height // 26)
    while True:
        tri_h = min(int(height * 0.44), int(wordmark_height(scale) * 1.25))
        tri_w = int(tri_h * 0.85)
        gap = scale * 4
        block_w = max(text_width("LIBRE", scale), text_width("TV", max(1, int(scale * 0.65))))
        if tri_w + gap + block_w <= width * 0.78 or scale <= 2:
            break
        scale -= 1
    start = max(6, (width - (tri_w + gap + block_w)) // 2)
    c.triangle_right(start, (height - tri_h) // 2, tri_w, tri_h, GOLD)
    wordmark(c, start + tri_w + gap, (height - wordmark_height(scale)) // 2, scale)
    return c


def side_icon(width, height):
    c = Canvas(width, height, (0x0A, 0x0A, 0x0D))
    c.rect(0, height - 3, width, 3, GOLD)
    tri_h = int(height * 0.52)
    tri_w = int(tri_h * 0.85)
    c.triangle_right((width - tri_w) // 2, (height - tri_h) // 2 - 2, tri_w, tri_h, GOLD)
    return c


def splash(width, height):
    c = Canvas(width, height, INK)
    band = height // 3
    c.rect(0, (height - band) // 2, width, band, (0x0E, 0x0E, 0x11))
    scale = max(3, height // 40)
    tri_h = int(wordmark_height(scale) * 0.9)
    tri_w = int(tri_h * 0.85)
    gap = scale * 5
    block_w = max(text_width("LIBRE", scale), text_width("TV", max(1, int(scale * 0.65))))
    total = tri_w + gap + block_w
    start = (width - total) // 2
    top = (height - wordmark_height(scale)) // 2
    c.triangle_right(start, (height - tri_h) // 2, tri_w, tri_h, GOLD)
    wordmark(c, start + tri_w + gap, top, scale)
    c.rect(start, top + wordmark_height(scale) + scale * 2, total, max(2, scale // 3), GOLD)
    return c


def placeholder_logo(width, height):
    """Usado quando o canal da lista nao tem tvg-logo."""
    c = Canvas(width, height, PANEL)
    tri_h = int(height * 0.44)
    tri_w = int(tri_h * 0.85)
    c.triangle_right((width - tri_w) // 2, (height - tri_h) // 2, tri_w, tri_h, MUTED)
    return c


def star(width, height, color=GOLD):
    """Estrela de favorito, com fundo transparente (RGBA)."""
    c = Canvas(width, height, (0, 0, 0, 0))
    cx, cy = width / 2.0, height / 2.0
    outer = min(width, height) / 2.0 - 1
    inner = outer * 0.42
    points = []
    for i in range(10):
        radius = outer if i % 2 == 0 else inner
        angle = -math.pi / 2 + i * math.pi / 5
        points.append((cx + radius * math.cos(angle), cy + radius * math.sin(angle)))
    c.polygon(points, color + (0xFF,))
    return c


CLEAR = (0, 0, 0, 0)


def icon_canais(w, h):
    """Televisor: a secao de canais ao vivo."""
    c = Canvas(w, h, CLEAR)
    c.rect(10, 34, 76, 52, ICON + (0xFF,))
    c.rect(18, 42, 60, 36, CLEAR)
    c.line(48, 34, 26, 12, 5, ICON + (0xFF,))
    c.line(48, 34, 70, 12, 5, ICON + (0xFF,))
    return c


def icon_filmes(w, h):
    """Claquete."""
    c = Canvas(w, h, CLEAR)
    c.rect(10, 34, 76, 52, ICON + (0xFF,))
    c.rect(10, 18, 76, 16, ICON + (0xFF,))
    for i in range(4):
        c.polygon(
            [(16 + i * 19, 34), (26 + i * 19, 18), (34 + i * 19, 18), (24 + i * 19, 34)],
            CLEAR,
        )
    return c


def icon_series(w, h):
    """Camadas empilhadas: temporadas."""
    c = Canvas(w, h, CLEAR)
    c.rect(22, 16, 56, 14, ICON + (0x66,))
    c.rect(16, 34, 68, 16, ICON + (0xAA,))
    c.rect(10, 54, 76, 30, ICON + (0xFF,))
    return c


def icon_guia(w, h):
    """Grade de programacao: tres faixas de canal com blocos de horario."""
    c = Canvas(w, h, CLEAR)
    rows = [[(30, 28), (62, 24)], [(30, 14), (48, 38)], [(30, 40), (74, 12)]]
    for index, blocks in enumerate(rows):
        y = 18 + index * 22
        c.rect(10, y, 14, 16, ICON + (0xFF,))
        for x, width in blocks:
            c.rect(x, y, width, 16, ICON + (0xAA,))
    return c


def icon_lista(w, h):
    """Lista M3U: tres linhas com marcador, um link pronto."""
    c = Canvas(w, h, CLEAR)
    for index in range(3):
        y = 22 + index * 22
        c.disc(18, y + 6, 6, ICON + (0xFF,))
        c.rect(32, y, 54, 12, ICON + (0xFF,))
    return c


def icon_favoritos(w, h):
    # Branca como os outros icones da barra; a estrela ambar fica para marcar
    # o item favoritado.
    return star(w, h, ICON)


def icon_recentes(w, h):
    """Relogio."""
    c = Canvas(w, h, CLEAR)
    c.ring(48, 48, 38, 6, ICON + (0xFF,))
    c.line(48, 48, 48, 24, 5, ICON + (0xFF,))
    c.line(48, 48, 66, 56, 5, ICON + (0xFF,))
    return c


def icon_busca(w, h):
    """Lupa."""
    c = Canvas(w, h, CLEAR)
    c.ring(40, 40, 28, 6, ICON + (0xFF,))
    c.line(60, 60, 84, 84, 8, ICON + (0xFF,))
    return c


def icon_config(w, h):
    """Engrenagem."""
    c = Canvas(w, h, CLEAR)
    import math as _math

    for i in range(8):
        angle = i * _math.pi / 4
        cx = 48 + 34 * _math.cos(angle)
        cy = 48 + 34 * _math.sin(angle)
        c.rect(int(cx) - 7, int(cy) - 7, 14, 14, ICON + (0xFF,))
    c.disc(48, 48, 30, ICON + (0xFF,))
    c.disc(48, 48, 13, CLEAR)
    return c



def icon_servidores(w, h):
    """Tres gavetas de servidor empilhadas, com o led de cada uma."""
    c = Canvas(w, h, CLEAR)
    for i in range(3):
        y = 14 + i * 26
        c.rect(12, y, 72, 20, ICON + (0xFF,))
        c.rect(18, y + 7, 26, 6, CLEAR)
        c.disc(72, y + 10, 4, CLEAR)
    return c


# Poster de filme/serie na grade: 144x216 (2:3). Brilho e sombra do foco sao
# desenhados em volta desse retangulo; as margens abaixo tem que bater com as
# translations do ChannelItem.
POSTER_W, POSTER_H = 144, 216
GLOW_MARGIN = 12
SHADOW_MARGIN = 24


def rect_distance(x, y, rx, ry, rw, rh):
    """Distancia do pixel ate o retangulo; 0 dentro dele."""
    dx = max(rx - x, 0, x - (rx + rw - 1))
    dy = max(ry - y, 0, y - (ry + rh - 1))
    return math.hypot(dx, dy)


def poster_glow(w, h):
    """Borda branca nitida de 3 px que se espalha num halo suave. O miolo e
    transparente: o poster fica por cima."""
    c = Canvas(w, h, CLEAR)
    m = GLOW_MARGIN
    for y in range(h):
        for x in range(w):
            d = rect_distance(x, y, m, m, POSTER_W, POSTER_H)
            if d == 0:
                continue
            if d <= 3:
                alpha = 255
            else:
                alpha = int(150 * math.exp(-(((d - 3) / 4.0) ** 2)))
            if alpha > 0:
                c.px[y][x] = WHITE + (alpha,)
    return c


def poster_shadow(w, h):
    """Sombra preta difusa, para o poster em foco descolar do fundo."""
    c = Canvas(w, h, CLEAR)
    m = SHADOW_MARGIN
    for y in range(h):
        for x in range(w):
            d = rect_distance(x, y, m, m, POSTER_W, POSTER_H)
            alpha = int(200 * math.exp(-((d / 11.0) ** 2)))
            if alpha > 0:
                c.px[y][x] = (0, 0, 0, alpha)
    return c


# Pele de vidro dos cartoes e do foco, no estilo tvOS. Sao 9-patch (.9.png):
# a borda de 1 px marca em preto o que estica, entao um PNG de 50x50 serve
# para cartao de qualquer tamanho sem deformar os cantos arredondados.
SKIN = 48
SKIN_RADIUS = 12


def rounded_coverage(x, y, w, h, r):
    """Quanto do pixel (x, y) cai dentro do retangulo arredondado w x h."""
    px, py = x + 0.5, y + 0.5
    cx = min(max(px, r), w - r)
    cy = min(max(py, r), h - r)
    d = math.hypot(px - cx, py - cy)
    return max(0.0, min(1.0, r + 0.5 - d))


def ninepatch(paint, w=SKIN, h=SKIN, r=SKIN_RADIUS):
    """paint(x, y, cobertura, borda) -> RGBA. borda: 0..1, quanto o pixel
    pertence ao contorno de 1 px."""
    c = Canvas(w + 2, h + 2, CLEAR)
    for y in range(h):
        for x in range(w):
            outer = rounded_coverage(x, y, w, h, r)
            if outer <= 0:
                continue
            inner = rounded_coverage(x - 1, y - 1, w - 2, h - 2, r - 1)
            c.px[y + 1][x + 1] = paint(x, y, outer, max(0.0, outer - inner))
    marker = (0, 0, 0, 255)
    for x in range(r + 1, w - r + 1):
        c.px[0][x] = marker
    for y in range(r + 1, h - r + 1):
        c.px[y][0] = marker
    return c


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(len(a)))


def skin_pill(w, h):
    """Foco: acrilico claro, branco no topo descendo para cinza, com filete
    especular de 1 px logo abaixo da borda de cima."""
    def paint(x, y, cover, edge):
        t = y / (SKIN - 1)
        color = mix((0xFA, 0xFA, 0xFC), (0xD4, 0xD4, 0xD9), t)
        if y == 1:
            color = (0xFF, 0xFF, 0xFF)
        return color + (int(255 * cover),)
    return ninepatch(paint)


def glass(border_rgb, border_top, border_rest, fill_top, fill_bottom):
    def paint(x, y, cover, edge):
        t = y / (SKIN - 1)
        alpha = fill_top + (fill_bottom - fill_top) * t
        color = (0x2C, 0x2C, 0x2E)
        if edge > 0:
            strength = border_top if y <= 2 else border_rest
            color = mix(color, border_rgb, edge)
            alpha = alpha + (strength - alpha) * edge
        return color + (int(255 * alpha * cover),)
    return ninepatch(paint)


def skin_glass(w, h):
    """Cartao normal: grafite translucido e contorno branco fino (12-18%),
    um pouco mais vivo no topo, onde a luz bate."""
    return glass((0xFF, 0xFF, 0xFF), 0.18, 0.12, 0.60, 0.42)


def skin_glass_on(w, h):
    """Aberto ou corrente sem foco: vidro mais claro e contorno branco mais
    forte. Sem cor: cor viva fica para capa, logo e estado (favorito, ao vivo)."""
    return glass((0xFF, 0xFF, 0xFF), 0.45, 0.28, 0.82, 0.68)


def hero_shade(w, h):
    """Sombra da pagina de serie: preto vindo da esquerda (onde fica o texto)
    e de baixo (onde ficam os episodios), sobre o fundo da serie. Pequena:
    a cena estica para 1280x720 e o degrade continua liso."""
    c = Canvas(w, h, CLEAR)
    for y in range(h):
        for x in range(w):
            left = max(0.0, min(1.0, 1.0 - x / (w * 0.75)))
            bottom = max(0.0, min(1.0, (y / h - 0.30) / 0.45))
            alpha = 1.0 - (1.0 - 0.88 * left) * (1.0 - 0.92 * bottom)
            c.px[y][x] = (0, 0, 0, int(255 * alpha))
    return c


def photo_shade(w, h):
    """Sombra do modo Fotos: faixa de baixo (legenda) e canto de cima a
    direita (relogio), para o texto ler em foto clara. Pequena, esticada."""
    c = Canvas(w, h, CLEAR)
    for y in range(h):
        for x in range(w):
            bottom = max(0.0, min(1.0, (y / h - 0.70) / 0.30))
            corner = max(0.0, 1.0 - math.hypot((w - x) / (w * 0.35), y / (h * 0.30)))
            alpha = 1.0 - (1.0 - 0.75 * bottom) * (1.0 - 0.55 * corner)
            c.px[y][x] = (0, 0, 0, int(255 * alpha))
    return c


def icon_fotos(w, h):
    """Moldura com montanha e sol: o modo Fotos."""
    c = Canvas(w, h, CLEAR)
    ink = ICON + (0xFF,)
    c.rect(10, 18, 76, 60, ink)
    c.rect(16, 24, 64, 48, CLEAR)
    c.polygon([(20, 70), (42, 40), (58, 70)], ink)
    c.polygon([(46, 70), (62, 50), (76, 70)], ink)
    c.disc(66, 36, 6, ink)
    return c


def scrim(corner):
    """Degrade diagonal do modo Ambiente: 90% de preto no canto do texto, 45%
    no meio e nada no canto oposto, para a foto continuar inteira onde
    interessa. Um arquivo por canto; a cena estica para 1280x720."""
    def build(w, h):
        c = Canvas(w, h, CLEAR)
        for y in range(h):
            for x in range(w):
                fx = x / (w - 1) if "l" in corner else 1 - x / (w - 1)
                fy = y / (h - 1) if "t" in corner else 1 - y / (h - 1)
                t = (fx + fy) / 2
                c.px[y][x] = (0, 0, 0, int(255 * 0.90 * (1 - t)))
        return c
    return build


def ambient_fallback(w, h):
    """Fundo do modo Ambiente sem rede e sem cache: grafite com um azul fundo
    no canto, para a tela nunca ficar preta nem mostrar erro."""
    c = Canvas(w, h, (0, 0, 0))
    for y in range(h):
        for x in range(w):
            t = ((x / (w - 1)) + (y / (h - 1))) / 2
            c.px[y][x] = mix((0x1C, 0x1C, 0x1E), (0x0B, 0x24, 0x3A), t)
    return c


def icon_ambiente(w, h):
    """Sol nascendo sobre a linha do horizonte: o modo Ambiente."""
    c = Canvas(w, h, CLEAR)
    ink = ICON + (0xFF,)
    c.disc(48, 58, 22, ink)
    c.rect(0, 58, w, 40, CLEAR)
    c.rect(10, 62, 76, 6, ink)
    c.rect(22, 74, 52, 5, ink)
    return c


def icon_duastelas(w, h):
    """Duas telas lado a lado."""
    c = Canvas(w, h, CLEAR)
    for x in (8, 52):
        c.rect(x, 26, 36, 44, ICON + (0xFF,))
        c.rect(x + 5, 31, 26, 34, CLEAR)
    return c


def logo_box(w, h):
    """Fundo preto, de cantos arredondados, atras do logo do canal."""
    return ninepatch(lambda x, y, cover, edge: (0, 0, 0, int(255 * cover)), r=8)


# nome do arquivo -> (largura, altura, construtor)
TARGETS = {
    "hero_shade.png": (320, 180, hero_shade),
    "photo_shade.png": (320, 180, photo_shade),
    "scrim_tl.png": (320, 180, scrim("tl")),
    "scrim_tr.png": (320, 180, scrim("tr")),
    "scrim_bl.png": (320, 180, scrim("bl")),
    "scrim_br.png": (320, 180, scrim("br")),
    "ambient_fallback.png": (320, 180, ambient_fallback),
    "icon_ambiente.png": (96, 96, icon_ambiente),
    "icon_fotos.png": (96, 96, icon_fotos),
    "pill.9.png": (SKIN + 2, SKIN + 2, skin_pill),
    "glass.9.png": (SKIN + 2, SKIN + 2, skin_glass),
    "glass_on.9.png": (SKIN + 2, SKIN + 2, skin_glass_on),
    "logo_box.9.png": (SKIN + 2, SKIN + 2, logo_box),
    "poster_glow.png": (POSTER_W + 2 * GLOW_MARGIN, POSTER_H + 2 * GLOW_MARGIN, poster_glow),
    "poster_shadow.png": (POSTER_W + 2 * SHADOW_MARGIN, POSTER_H + 2 * SHADOW_MARGIN, poster_shadow),
    "icon_servidores.png": (96, 96, icon_servidores),
    "icon_canais.png": (96, 96, icon_canais),
    "icon_guia.png": (96, 96, icon_guia),
    "icon_lista.png": (96, 96, icon_lista),
    "icon_filmes.png": (96, 96, icon_filmes),
    "icon_series.png": (96, 96, icon_series),
    "icon_favoritos.png": (96, 96, icon_favoritos),
    "icon_recentes.png": (96, 96, icon_recentes),
    "icon_busca.png": (96, 96, icon_busca),
    "icon_config.png": (96, 96, icon_config),
    # Tamanhos atuais da Roku (FHD 540x405, HD 290x218, SD 214x144). Os de
    # antes (336x210, 248x140) eram da tela inicial antiga; na de 2026 o
    # bloco do canal de desenvolvedor sumia.
    "mm_icon_focus_fhd.png": (540, 405, focus_icon),
    "mm_icon_focus_hd.png": (290, 218, focus_icon),
    "mm_icon_focus_sd.png": (214, 144, focus_icon),
    "mm_icon_side_hd.png": (108, 69, side_icon),
    "mm_icon_side_sd.png": (80, 46, side_icon),
    "splash_fhd.png": (1920, 1080, splash),
    "splash_hd.png": (1280, 720, splash),
    "splash_sd.png": (720, 480, splash),
    "placeholder_logo.png": (174, 66, placeholder_logo),
    "star.png": (28, 28, star),
}


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "images"
    os.makedirs(out_dir, exist_ok=True)
    brand_files = {
        "mm_icon_focus_fhd.png", "mm_icon_focus_hd.png", "mm_icon_focus_sd.png",
        "mm_icon_side_hd.png", "mm_icon_side_sd.png",
        "splash_fhd.png", "splash_hd.png", "splash_sd.png",
    }
    for name, (w, h, build) in TARGETS.items():
        path = os.path.join(out_dir, name)
        # Preserve high-craft brand icons/splashes rendered by render_brand.swift or Nano Banana.
        if name in brand_files and os.path.exists(path) and os.path.getsize(path) > 4000:
            continue
        build(w, h).write(path)
        print(f"{path} {w}x{h} {os.path.getsize(path)}B")


if __name__ == "__main__":
    main()
