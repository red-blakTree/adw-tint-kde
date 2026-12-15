#!/usr/bin/env bash
# Export the current Plasma window-decoration button images for the GTK4
# theme. KDE's gtkconfig module only exports them when the GTK theme is
# Breeze, so this temporarily switches the GTK theme and restores it.
# The exported SVGs are then clipped to the icon circle, removing the
# square button background so the GTK buttons have a transparent background.
set -euo pipefail

CONF="$HOME/.config/gtk-4.0"
ASSETS="$CONF/assets"
GTK3_ASSETS="$HOME/.config/gtk-3.0/assets"

gtkconfig() {
    gdbus call --session --dest org.kde.GtkConfig --object-path /GtkConfig --method "org.kde.GtkConfig.$1" "${@:2}"
}

prev=$(gtkconfig gtkTheme | sed -E "s/^\('(.*)',\)$/\1/")
restore() {
    if [ -n "${prev:-}" ]; then
        gtkconfig setGtkTheme "$prev" >/dev/null || true
    fi
}
trap restore EXIT

gtkconfig setGtkTheme Breeze >/dev/null
sleep 2
restore
sleep 0.5
trap - EXIT

mkdir -p "$ASSETS"
copied=0
shopt -s nullglob
for f in "$GTK3_ASSETS"/{close,minimize,maximize,maximized}-*.svg; do
    cp -a "$f" "$ASSETS/"
    copied=$((copied + 1))
done
# Newer KDE versions also write the buttons directly to gtk-4.0/assets.
if [ "$copied" -eq 0 ]; then
    for f in "$ASSETS"/{close,minimize,maximize,maximized}-*.svg; do
        [ -f "$f" ] && copied=$((copied + 1))
    done
fi

if [ "$copied" -eq 0 ]; then
    echo "No Plasma window button images were exported." >&2
    exit 1
fi

python3 - "$ASSETS" <<'PY'
import colorsys, math, pathlib, re, sys, xml.etree.ElementTree as ET

SVG = 'http://www.w3.org/2000/svg'
XLINK = 'http://www.w3.org/1999/xlink'
ET.register_namespace('', SVG)
ET.register_namespace('xlink', XLINK)
S = f'{{{SVG}}}'


def hsv(color):
    if not color or not color.startswith('#'):
        return None
    h = color[1:]
    if len(h) == 3:
        h = ''.join(c * 2 for c in h)
    if len(h) not in (6, 8):
        return None
    try:
        r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    except ValueError:
        return None
    hh, s, v = colorsys.rgb_to_hsv(r, g, b)
    return hh * 360, s, v


def mat_mul(A, B):
    a1, b1, c1, d1, e1, f1 = A
    a2, b2, c2, d2, e2, f2 = B
    return (a1 * a2 + c1 * b2, b1 * a2 + d1 * b2,
            a1 * c2 + c1 * d2, b1 * c2 + d1 * d2,
            a1 * e2 + c1 * f2 + e1, b1 * e2 + d1 * f2 + f1)


def parse_transform(text):
    M = (1, 0, 0, 1, 0, 0)
    for m in re.finditer(r'(\w+)\s*\(([^)]*)\)', text or ''):
        name = m.group(1)
        v = [float(x) for x in re.findall(r'[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?', m.group(2))]
        if name == 'matrix' and len(v) == 6:
            T = tuple(v)
        elif name == 'translate':
            T = (1, 0, 0, 1, v[0] if v else 0, v[1] if len(v) > 1 else 0)
        elif name == 'scale':
            T = (v[0], 0, 0, v[1] if len(v) > 1 else v[0], 0, 0)
        elif name == 'rotate' and v:
            a = math.radians(v[0])
            ca, sa = math.cos(a), math.sin(a)
            if len(v) >= 3:
                cx, cy = v[1], v[2]
                T = mat_mul(mat_mul((1, 0, 0, 1, cx, cy), (ca, sa, -sa, ca, 0, 0)), (1, 0, 0, 1, -cx, -cy))
            else:
                T = (ca, sa, -sa, ca, 0, 0)
        else:
            continue
        M = mat_mul(M, T)
    return M


def effective(el, parents, key):
    cur = el
    while cur is not None:
        v = cur.attrib.get(key)
        if v:
            return v
        cur = parents.get(cur)
    return None


def glyph_circle(path):
    root = ET.parse(path).getroot()
    parents = {c: p for p in root.iter() for c in p}
    for el in root.iter():
        if el.tag != S + 'circle':
            continue
        h = hsv(effective(el, parents, 'fill'))
        if not h or h[1] <= 0.15 or h[2] <= 0.1:
            continue
        chain = []
        cur = el
        while cur is not None:
            chain.append(cur)
            cur = parents.get(cur)
        M = (1, 0, 0, 1, 0, 0)
        for node in reversed(chain):
            if node.attrib.get('transform'):
                M = mat_mul(M, parse_transform(node.attrib['transform']))
        cx, cy = float(el.attrib.get('cx', 0)), float(el.attrib.get('cy', 0))
        r = float(el.attrib.get('r', 0))
        if r <= 0:
            continue
        x = M[0] * cx + M[2] * cy + M[4]
        y = M[1] * cx + M[3] * cy + M[5]
        rx = math.hypot(M[0] * r, M[1] * r)
        ry = math.hypot(M[2] * r, M[3] * r)
        return x, y, max(rx, ry)
    return None


def add_clip(path, cx, cy, r):
    tree = ET.parse(path)
    root = tree.getroot()
    if root.find(f".//{S}clipPath[@id='plasma-button-clip']") is not None:
        return
    defs = root.find(S + 'defs')
    if defs is None:
        defs = ET.Element(S + 'defs')
        root.insert(0, defs)
    clip = ET.SubElement(defs, S + 'clipPath', {'id': 'plasma-button-clip'})
    ET.SubElement(clip, S + 'circle', {'cx': f'{cx:.3f}', 'cy': f'{cy:.3f}', 'r': f'{r:.3f}'})
    wrapper = ET.Element(S + 'g', {'clip-path': 'url(#plasma-button-clip)'})
    for child in list(root):
        if child.tag.split('}')[-1] in ('title', 'desc', 'metadata', 'defs'):
            continue
        root.remove(child)
        wrapper.append(child)
    root.append(wrapper)
    tree.write(path, encoding='utf-8', xml_declaration=True)


assets = pathlib.Path(sys.argv[1])
for kind in ('close', 'minimize', 'maximize', 'maximized'):
    normal = assets / f'{kind}-normal.svg'
    if not normal.exists():
        continue
    g = glyph_circle(normal)
    if not g:
        print(f'No colored icon circle in {normal.name}; left unclipped.', file=sys.stderr)
        continue
    cx, cy, r = g
    clip_r = r + 0.35
    for p in sorted(assets.glob(f'{kind}-*.svg')):
        if 'symbolic' in p.name:
            continue
        # Keep Plasma's own hover/active highlight; only normal and backdrop-normal
        # are clipped to the circular icon so the resting button is transparent.
        if 'hover' in p.name or 'active' in p.name:
            continue
        add_clip(p, cx, cy, clip_r)
PY

# Sync the button size with the active Plasma window decoration (Aurorae).
# KWin scales the theme's ButtonWidth/ButtonHeight by
# 1.0 + (auroraerc ButtonSize - 1) * 0.2.
button_width=20
button_height=20
button_factor=1
decoration_theme=$(kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme 2>/dev/null || true)
case "$decoration_theme" in
    __aurorae__svg__*|__aurorae__qml__*)
        theme_name=${decoration_theme#__aurorae__svg__}
        theme_name=${theme_name#__aurorae__qml__}
        rc=""
        for dir in "$HOME/.local/share/aurorae/themes" /usr/share/aurorae/themes; do
            candidate="$dir/$theme_name/${theme_name}rc"
            if [ -f "$candidate" ]; then
                rc="$candidate"
                break
            fi
        done
        if [ -n "$rc" ]; then
            w=$(kreadconfig6 --file "$rc" --group Layout --key ButtonWidth 2>/dev/null || true)
            h=$(kreadconfig6 --file "$rc" --group Layout --key ButtonHeight 2>/dev/null || true)
            if [[ "$w" =~ ^[0-9]+$ ]] && [ "$w" -gt 0 ]; then button_width=$w; fi
            if [[ "$h" =~ ^[0-9]+$ ]] && [ "$h" -gt 0 ]; then button_height=$h; fi
        fi
        button_size=$(kreadconfig6 --file auroraerc --group "$theme_name" --key ButtonSize 2>/dev/null || true)
        case "$button_size" in
            ''|*[!0-9]*) button_size=1 ;;
        esac
        button_factor=$(awk -v n="$button_size" 'BEGIN { printf "%.1f", 1.0 + (n - 1) * 0.2 }')
        ;;
esac
button_width=$(awk -v v="$button_width" -v f="$button_factor" 'BEGIN { printf "%g", v * f }')
button_height=$(awk -v v="$button_height" -v f="$button_factor" 'BEGIN { printf "%g", v * f }')

cat > "$CONF/plasma_button_size.css" <<EOF
/* Generated by sync-plasma-buttons.sh from the active Plasma window decoration. */
windowcontrols:not(.rewaita-display) > button,
windowcontrols:not(.rewaita-display) > button:hover,
windowcontrols:not(.rewaita-display) > button:active,
windowcontrols:not(.rewaita-display) > button:backdrop,
windowcontrols:not(.rewaita-display) > button:backdrop:hover,
windowcontrols:not(.rewaita-display) > button:backdrop:active {
    padding: 0;
    min-width: ${button_width}px;
    min-height: ${button_height}px;
    background-size: ${button_width}px ${button_height}px;
}
EOF

echo "Exported and processed Plasma window button images in $ASSETS"
echo "Synced button size ${button_width}x${button_height}px"
