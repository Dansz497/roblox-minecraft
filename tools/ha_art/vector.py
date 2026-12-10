"""High-resolution (4x supersampled) anti-aliased vector drawing engine for Happy Adventure."""

from __future__ import annotations

import math
from typing import Iterable, List, Sequence, Tuple

import cv2
import numpy as np
from PIL import Image

from .palette import CREAM, OUTLINE, RGB, RGBA, highlight, shade

Point = Tuple[float, float]


def composite_mask(dst: np.ndarray, mask_u8: np.ndarray, color: RGB, opacity: float = 1.0) -> None:
    """Alpha-composite a solid color through an anti-aliased single-channel mask (no fringe)."""
    if opacity <= 0.0:
        return
    src_a = (mask_u8.astype(np.float32) * (opacity / 255.0))
    nz = src_a > 0.002
    if not np.any(nz):
        return
    sa = src_a[nz]
    da = dst[:, :, 3][nz].astype(np.float32) / 255.0
    out_a = sa + da * (1.0 - sa)
    safe_a = np.maximum(out_a, 1e-5)

    for ch, cval in enumerate(color):
        dc = dst[:, :, ch][nz].astype(np.float32)
        sc = float(cval)
        dst[:, :, ch][nz] = np.clip((sc * sa + dc * da * (1.0 - sa)) / safe_a, 0, 255).astype(np.uint8)
    dst[:, :, 3][nz] = np.clip(out_a * 255.0, 0, 255).astype(np.uint8)


def composite_rgba(dst: np.ndarray, src: np.ndarray) -> None:
    """Straight-alpha Porter-Duff Over composite of src RGBA uint8 onto dst RGBA uint8."""
    sa = src[:, :, 3].astype(np.float32) / 255.0
    nz = sa > 0.002
    if not np.any(nz):
        return
    s_a = sa[nz]
    d_a = dst[:, :, 3][nz].astype(np.float32) / 255.0
    out_a = s_a + d_a * (1.0 - s_a)
    safe_a = np.maximum(out_a, 1e-5)
    for ch in range(3):
        sc = src[:, :, ch][nz].astype(np.float32)
        dc = dst[:, :, ch][nz].astype(np.float32)
        dst[:, :, ch][nz] = np.clip((sc * s_a + dc * d_a * (1.0 - s_a)) / safe_a, 0, 255).astype(np.uint8)
    dst[:, :, 3][nz] = np.clip(out_a * 255.0, 0, 255).astype(np.uint8)


def catmull_rom_points(ctrl: Sequence[Point], closed: bool = True, samples_per_seg: int = 8) -> List[Point]:
    """Evaluate a smooth Catmull-Rom spline passing through control points."""
    n = len(ctrl)
    if n < 3:
        return list(ctrl)
    pts = list(ctrl)
    if closed:
        padded = [pts[-1]] + pts + [pts[0], pts[1]]
        segs = n
    else:
        padded = [pts[0]] + pts + [pts[-1]]
        segs = n - 1
    out: List[Point] = []
    for i in range(1, segs + 1):
        p0, p1, p2, p3 = padded[i - 1], padded[i], padded[i + 1], padded[i + 2]
        for s in range(samples_per_seg):
            t = s / float(samples_per_seg)
            t2 = t * t
            t3 = t2 * t
            x = 0.5 * (
                (2.0 * p1[0])
                + (-p0[0] + p2[0]) * t
                + (2.0 * p0[0] - 5.0 * p1[0] + 4.0 * p2[0] - p3[0]) * t2
                + (-p0[0] + 3.0 * p1[0] - 3.0 * p2[0] + p3[0]) * t3
            )
            y = 0.5 * (
                (2.0 * p1[1])
                + (-p0[1] + p2[1]) * t
                + (2.0 * p0[1] - 5.0 * p1[1] + 4.0 * p2[1] - p3[1]) * t2
                + (-p0[1] + 3.0 * p1[1] - 3.0 * p2[1] + p3[1]) * t3
            )
            out.append((x, y))
    if not closed:
        out.append(pts[-1])
    return out


def rounded_rect_points(x0: float, y0: float, x1: float, y1: float, r: float, steps: int = 6) -> List[Point]:
    """Generate smooth polygon vertices for a rounded rectangle."""
    w, h = x1 - x0, y1 - y0
    r = max(0.0, min(r, w * 0.49, h * 0.49))
    corners = [
        (x1 - r, y0 + r, -math.pi / 2, 0.0),
        (x1 - r, y1 - r, 0.0, math.pi / 2),
        (x0 + r, y1 - r, math.pi / 2, math.pi),
        (x0 + r, y0 + r, math.pi, 3 * math.pi / 2),
    ]
    pts: List[Point] = []
    for cx, cy, a0, a1 in corners:
        for i in range(steps + 1):
            a = a0 + (a1 - a0) * (i / float(steps))
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def fillet_polygon(pts: Sequence[Point], ratio: float = 0.25, steps: int = 5) -> List[Point]:
    """Round every corner of a closed polygon smoothly with quadratic Bezier fillets."""
    n = len(pts)
    if n < 3:
        return list(pts)
    ratio = max(0.02, min(0.45, ratio))
    out: List[Point] = []
    for i in range(n):
        p_prev = pts[(i - 1) % n]
        p_curr = pts[i]
        p_next = pts[(i + 1) % n]
        a = (p_curr[0] + (p_prev[0] - p_curr[0]) * ratio, p_curr[1] + (p_prev[1] - p_curr[1]) * ratio)
        b = (p_curr[0] + (p_next[0] - p_curr[0]) * ratio, p_curr[1] + (p_next[1] - p_curr[1]) * ratio)
        for s in range(steps + 1):
            t = s / float(steps)
            mt = 1.0 - t
            x = mt * mt * a[0] + 2 * mt * t * p_curr[0] + t * t * b[0]
            y = mt * mt * a[1] + 2 * mt * t * p_curr[1] + t * t * b[1]
            out.append((x, y))
    return out


class VectorCanvas:
    """High-res anti-aliased RGBA canvas (default 256x256 -> 64x64)."""

    def __init__(self, width: int = 256, height: int = 256, bg: RGBA = (0, 0, 0, 0)) -> None:
        self.w = width
        self.h = height
        self.buf = np.zeros((height, width, 4), dtype=np.uint8)
        if bg[3] > 0:
            self.buf[:, :] = bg

    def _mask(self) -> np.ndarray:
        return np.zeros((self.h, self.w), dtype=np.uint8)

    def poly(
        self,
        pts: Sequence[Point],
        fill: RGB | None = None,
        outline: RGB | None = OUTLINE,
        stroke: int = 6,
        opacity: float = 1.0,
        fillet: float = 0.0,
    ) -> None:
        """Draw an anti-aliased filled and/or stroked polygon."""
        if len(pts) < 2:
            return
        use_pts = fillet_polygon(pts, fillet) if fillet > 0.0 and len(pts) >= 3 else list(pts)
        arr = np.round(np.array(use_pts, dtype=np.float32)).astype(np.int32).reshape((-1, 1, 2))
        if fill is not None and len(use_pts) >= 3:
            m = self._mask()
            cv2.fillPoly(m, [arr], 255, lineType=cv2.LINE_AA)
            composite_mask(self.buf, m, fill, opacity)
        if outline is not None and stroke > 0:
            m = self._mask()
            cv2.polylines(m, [arr], len(use_pts) >= 3, 255, thickness=stroke, lineType=cv2.LINE_AA)
            composite_mask(self.buf, m, outline, opacity)

    def polyline(
        self,
        pts: Sequence[Point],
        color: RGB = OUTLINE,
        stroke: int = 6,
        opacity: float = 1.0,
        closed: bool = False,
    ) -> None:
        """Draw a smooth anti-aliased polyline with round caps."""
        if len(pts) < 2 or stroke <= 0:
            return
        m = self._mask()
        arr = np.round(np.array(pts, dtype=np.float32)).astype(np.int32).reshape((-1, 1, 2))
        cv2.polylines(m, [arr], closed, 255, thickness=stroke, lineType=cv2.LINE_AA)
        r = max(1, stroke // 2)
        if not closed:
            for p in (pts[0], pts[-1]):
                cv2.circle(m, (int(round(p[0])), int(round(p[1]))), r, 255, -1, lineType=cv2.LINE_AA)
        composite_mask(self.buf, m, color, opacity)

    def spline(
        self,
        ctrl: Sequence[Point],
        closed: bool = True,
        fill: RGB | None = None,
        outline: RGB | None = OUTLINE,
        stroke: int = 6,
        opacity: float = 1.0,
        samples: int = 8,
    ) -> None:
        """Draw a smooth Catmull-Rom closed shape or open curve."""
        pts = catmull_rom_points(ctrl, closed=closed, samples_per_seg=samples)
        if closed:
            self.poly(pts, fill=fill, outline=outline, stroke=stroke, opacity=opacity)
        else:
            if outline is not None and stroke > 0:
                self.polyline(pts, color=outline, stroke=stroke, opacity=opacity, closed=False)

    def capsule(
        self,
        p0: Point,
        p1: Point,
        radius: float,
        fill: RGB = OUTLINE,
        outline: RGB | None = None,
        stroke: int = 5,
        opacity: float = 1.0,
    ) -> None:
        """Draw a smooth pill/capsule segment with semicircular endcaps."""
        m = self._mask()
        q0 = (int(round(p0[0])), int(round(p0[1])))
        q1 = (int(round(p1[0])), int(round(p1[1])))
        dia = max(2, int(round(radius * 2)))
        if outline is not None and stroke > 0:
            mo = self._mask()
            cv2.line(mo, q0, q1, 255, thickness=dia + stroke * 2, lineType=cv2.LINE_AA)
            composite_mask(self.buf, mo, outline, opacity)
        cv2.line(m, q0, q1, 255, thickness=dia, lineType=cv2.LINE_AA)
        composite_mask(self.buf, m, fill, opacity)

    def rounded_rect(
        self,
        x0: float,
        y0: float,
        x1: float,
        y1: float,
        r: float,
        fill: RGB | None = None,
        outline: RGB | None = OUTLINE,
        stroke: int = 5,
        opacity: float = 1.0,
    ) -> None:
        """Draw a rounded rectangle."""
        pts = rounded_rect_points(x0, y0, x1, y1, r)
        self.poly(pts, fill=fill, outline=outline, stroke=stroke, opacity=opacity)

    def ellipse(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        fill: RGB | None = None,
        outline: RGB | None = None,
        stroke: int = 5,
        angle: float = 0.0,
        opacity: float = 1.0,
    ) -> None:
        """Draw a rotated anti-aliased ellipse."""
        center = (int(round(cx)), int(round(cy)))
        axes = (max(1, int(round(rx))), max(1, int(round(ry))))
        if fill is not None:
            m = self._mask()
            cv2.ellipse(m, center, axes, angle, 0, 360, 255, -1, lineType=cv2.LINE_AA)
            composite_mask(self.buf, m, fill, opacity)
        if outline is not None and stroke > 0:
            m = self._mask()
            cv2.ellipse(m, center, axes, angle, 0, 360, 255, stroke, lineType=cv2.LINE_AA)
            composite_mask(self.buf, m, outline, opacity)

    def circle(
        self,
        cx: float,
        cy: float,
        r: float,
        fill: RGB | None = None,
        outline: RGB | None = None,
        stroke: int = 5,
        opacity: float = 1.0,
    ) -> None:
        """Draw an anti-aliased circle."""
        self.ellipse(cx, cy, r, r, fill=fill, outline=outline, stroke=stroke, opacity=opacity)

    def sparkle(self, cx: float, cy: float, radius: float, color: RGB = CREAM, opacity: float = 0.92) -> None:
        """Draw a crisp 4-point cartoon shine sparkle."""
        r = radius
        ri = radius * 0.28
        pts = [
            (cx, cy - r),
            (cx + ri, cy - ri),
            (cx + r, cy),
            (cx + ri, cy + ri),
            (cx, cy + r),
            (cx - ri, cy + ri),
            (cx - r, cy),
            (cx - ri, cy - ri),
        ]
        self.poly(pts, fill=color, outline=None, stroke=0, opacity=opacity)

    def star(
        self,
        cx: float,
        cy: float,
        r_outer: float,
        r_inner: float,
        points: int = 5,
        fill: RGB = (245, 198, 107),
        outline: RGB | None = OUTLINE,
        stroke: int = 4,
        rot_deg: float = -90.0,
    ) -> None:
        """Draw a cozy rounded star icon."""
        pts: List[Point] = []
        base = math.radians(rot_deg)
        for i in range(points * 2):
            ang = base + i * math.pi / points
            rr = r_outer if i % 2 == 0 else r_inner
            pts.append((cx + math.cos(ang) * rr, cy + math.sin(ang) * rr))
        self.poly(pts, fill=fill, outline=outline, stroke=stroke, fillet=0.18)

    def apply_cartoon_outline(self, thickness: int = 9, color: RGB = OUTLINE) -> None:
        """Wrap non-transparent pixels in a smooth, uniform `#514A47` Happy Adventure ink outline."""
        if thickness <= 0:
            return
        alpha = self.buf[:, :, 3]
        solid = (alpha > 24).astype(np.uint8) * 255
        if not np.any(solid):
            return
        k = thickness * 2 + 1
        kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (k, k))
        dilated = cv2.dilate(solid, kernel, iterations=1)
        soft_mask = cv2.GaussianBlur(dilated, (3, 3), 0.75)

        under = np.zeros_like(self.buf)
        under[:, :, 0] = color[0]
        under[:, :, 1] = color[1]
        under[:, :, 2] = color[2]
        under[:, :, 3] = soft_mask
        composite_rgba(under, self.buf)
        self.buf = under

    def add_soft_highlight_gradient(self, strength: float = 0.16) -> None:
        """Apply a subtle top-left warm `#FFF1CF` sheen inside existing opaque regions."""
        a = self.buf[:, :, 3] > 20
        if not np.any(a):
            return
        yy, xx = np.mgrid[0 : self.h, 0 : self.w]
        grad = np.clip(1.0 - (xx / float(self.w) + yy / float(self.h)) * 0.72, 0.0, 1.0)
        t = grad * strength
        for ch, cval in enumerate(CREAM):
            cur = self.buf[:, :, ch].astype(np.float32)
            blended = cur * (1.0 - t) + float(cval) * t
            self.buf[:, :, ch][a] = np.clip(blended[a], 0, 255).astype(np.uint8)

    def add_inner_rim_shadow(self, strength: float = 0.14) -> None:
        """Apply gentle bottom-right shading to enhance vector volume without harsh contrast."""
        a = self.buf[:, :, 3] > 20
        if not np.any(a):
            return
        yy, xx = np.mgrid[0 : self.h, 0 : self.w]
        grad = np.clip((xx / float(self.w) + yy / float(self.h) - 0.65) * 0.85, 0.0, 1.0)
        t = grad * strength
        for ch, cval in enumerate(OUTLINE):
            cur = self.buf[:, :, ch].astype(np.float32)
            blended = cur * (1.0 - t) + float(cval) * t
            self.buf[:, :, ch][a] = np.clip(blended[a], 0, 255).astype(np.uint8)

    def finish(self, target_size: int = 64, outline_thickness: int = 9, shade_volume: bool = True) -> Image.Image:
        """Add shading, uniform `#514A47` cartoon outline, and LANCZOS-downsample to crisp icon."""
        if shade_volume:
            self.add_soft_highlight_gradient(0.15)
            self.add_inner_rim_shadow(0.14)
        self.apply_cartoon_outline(thickness=outline_thickness, color=OUTLINE)
        im = Image.fromarray(self.buf, mode="RGBA")
        if im.size != (target_size, target_size):
            im = im.resize((target_size, target_size), Image.Resampling.LANCZOS)
        return im


class TileCanvas(VectorCanvas):
    """Seamless wrap-around tile canvas for world block textures (renders 256x256 -> 64x64)."""

    def __init__(self, size: int = 256, bg_rgb: RGB = CREAM, alpha: int = 255) -> None:
        super().__init__(size, size, (bg_rgb[0], bg_rgb[1], bg_rgb[2], alpha))
        self.s = size

    def wrap_circle(
        self, cx: float, cy: float, r: float, fill: RGB | None = None, outline: RGB | None = OUTLINE, stroke: int = 4, opacity: float = 1.0
    ) -> None:
        s = self.s
        for ox in (-s, 0, s):
            for oy in (-s, 0, s):
                if -r - s * 0.1 < cx + ox < s + r + s * 0.1 and -r - s * 0.1 < cy + oy < s + r + s * 0.1:
                    self.circle(cx + ox, cy + oy, r, fill=fill, outline=outline, stroke=stroke, opacity=opacity)

    def wrap_rounded_rect(
        self,
        x0: float,
        y0: float,
        x1: float,
        y1: float,
        r: float,
        fill: RGB | None = None,
        outline: RGB | None = OUTLINE,
        stroke: int = 4,
        opacity: float = 1.0,
    ) -> None:
        s = self.s
        for ox in (-s, 0, s):
            for oy in (-s, 0, s):
                if x1 + ox >= 0 and x0 + ox <= s and y1 + oy >= 0 and y0 + oy <= s:
                    self.rounded_rect(x0 + ox, y0 + oy, x1 + ox, y1 + oy, r, fill=fill, outline=outline, stroke=stroke, opacity=opacity)

    def wrap_ellipse(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        fill: RGB | None = None,
        outline: RGB | None = OUTLINE,
        stroke: int = 4,
        angle: float = 0.0,
        opacity: float = 1.0,
    ) -> None:
        s = self.s
        for ox in (-s, 0, s):
            for oy in (-s, 0, s):
                if -max(rx, ry) - 20 < cx + ox < s + max(rx, ry) + 20 and -max(rx, ry) - 20 < cy + oy < s + max(rx, ry) + 20:
                    self.ellipse(cx + ox, cy + oy, rx, ry, fill=fill, outline=outline, stroke=stroke, angle=angle, opacity=opacity)

    def to_tile(self, target_size: int = 64, force_opaque: bool = True) -> Image.Image:
        """Downsample seamless tile cleanly to 64x64 RGBA."""
        im = Image.fromarray(self.buf, mode="RGBA").resize((target_size, target_size), Image.Resampling.LANCZOS)
        if force_opaque:
            arr = np.array(im)
            arr[:, :, 3] = 255
            return Image.fromarray(arr, mode="RGBA")
        return im


def project_rounded_cube(
    top_im: Image.Image,
    left_im: Image.Image,
    right_im: Image.Image,
    size: int = 256,
    scale: float = 0.90,
    y_top: float = 0.08,
    y_bot: float = 0.96,
    roundness: float = 0.14,
) -> VectorCanvas:
    """Warp three square face textures onto a cushioned rounded-corner isometric 3D block."""
    w = size
    cx = w * 0.5
    rad = w * 0.41 * scale
    top_y = w * y_top + (1.0 - scale) * w * 0.35
    bot_y = w * y_bot - (1.0 - scale) * w * 0.15
    h_span = bot_y - top_y
    mid_y = top_y + h_span * 0.50
    top_side = top_y + h_span * 0.25
    bot_side = top_y + h_span * 0.75

    # Isometric 7 vertices
    V_TOP = (cx, top_y)
    V_LEFT_TOP = (cx - rad, top_side)
    V_RIGHT_TOP = (cx + rad, top_side)
    V_CENTER = (cx, mid_y)
    V_LEFT_BOT = (cx - rad, bot_side)
    V_RIGHT_BOT = (cx + rad, bot_side)
    V_BOT = (cx, bot_y)

    canvas = VectorCanvas(w, w)

    def warp_quad(face_im: Image.Image, dst_pts: Sequence[Point], shade_mul: float, tint_warm: float = 0.0) -> np.ndarray:
        src_rgb = np.array(face_im.convert("RGBA").resize((w, w), Image.Resampling.BILINEAR), dtype=np.float32)
        src_rgb[:, :, :3] = np.clip(src_rgb[:, :, :3] * shade_mul, 0, 255)
        if tint_warm > 0.0:
            for ch, cval in enumerate(CREAM):
                src_rgb[:, :, ch] = src_rgb[:, :, ch] * (1.0 - tint_warm) + float(cval) * tint_warm
        src_pts = np.array([[0, 0], [w - 1, 0], [w - 1, w - 1], [0, w - 1]], dtype=np.float32)
        dst_arr = np.array(dst_pts, dtype=np.float32)
        mat = cv2.getPerspectiveTransform(src_pts, dst_arr)
        warped = cv2.warpPerspective(
            src_rgb.astype(np.uint8),
            mat,
            (w, w),
            flags=cv2.INTER_LINEAR,
            borderMode=cv2.BORDER_CONSTANT,
            borderValue=(0, 0, 0, 0),
        )
        return warped

    # Left face (facing front-left), Right face (facing front-right), Top face
    w_left = warp_quad(left_im, [V_LEFT_TOP, V_CENTER, V_BOT, V_LEFT_BOT], 0.94)
    w_right = warp_quad(right_im, [V_CENTER, V_RIGHT_TOP, V_RIGHT_BOT, V_BOT], 0.78)
    w_top = warp_quad(top_im, [V_TOP, V_RIGHT_TOP, V_CENTER, V_LEFT_TOP], 1.04, tint_warm=0.10)

    # Composite into one cube layer first
    cube_buf = np.zeros((w, w, 4), dtype=np.uint8)
    for part in (w_left, w_right, w_top):
        composite_rgba(cube_buf, part)

    # Apply rounded hexagon silhouette mask ("gak cuman kotak kotak semua"!)
    hex_pts = [V_TOP, V_RIGHT_TOP, V_RIGHT_BOT, V_BOT, V_LEFT_BOT, V_LEFT_TOP]
    rounded_hex = fillet_polygon(hex_pts, ratio=roundness, steps=8)
    mask = np.zeros((w, w), dtype=np.uint8)
    arr_hex = np.round(np.array(rounded_hex, dtype=np.float32)).astype(np.int32).reshape((-1, 1, 2))
    cv2.fillPoly(mask, [arr_hex], 255, lineType=cv2.LINE_AA)

    cube_buf[:, :, 3] = np.minimum(cube_buf[:, :, 3], mask)
    canvas.buf = cube_buf

    # Soft interior ridge highlights along top edges (not rigid wireframe, gentle rounded specular)
    canvas.polyline([V_LEFT_TOP, V_CENTER, V_RIGHT_TOP], color=highlight(CREAM, 0.3), stroke=4, opacity=0.45)
    canvas.polyline([V_CENTER, V_BOT], color=OUTLINE, stroke=4, opacity=0.28)
    return canvas
