#!/usr/bin/env python3
"""Optional helper to regenerate LibreTV icon + splash with Gemini Nano Banana 3.

Requires a billed Gemini API key in GEMINI_API_KEY env var.
Saves master PNGs to assets/brand/ and resizes into images/ for Roku Store.
"""

import base64
import json
import os
import subprocess
import sys
import urllib.request

KEY = os.environ.get("GEMINI_API_KEY", "").strip()
MODEL = os.environ.get("NANO_BANANA_MODEL", "gemini-nano-banana-3")
if not KEY:
    print("Set GEMINI_API_KEY in your environment first.", file=sys.stderr)
    sys.exit(1)

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
BRAND_DIR = os.path.join(REPO, "assets", "brand")
IMG_DIR = os.path.join(REPO, "images")
os.makedirs(BRAND_DIR, exist_ok=True)

PROMPTS = [
    (
        "icon_master.png",
        "4:3",
        [
            ("mm_icon_focus_fhd.png", 540, 405),
            ("mm_icon_focus_hd.png", 290, 218),
            ("mm_icon_focus_sd.png", 214, 144),
        ],
        (
            "Flagship Apple TV / macOS Liquid Glass app icon tile for 'LibreTV'. "
            "4:3 ratio, deep obsidian graphite gradient background, centered sculptural dark smoked glass squircle "
            "with brushed silver rim and glowing warm amber-gold (#F5B342) play prism inside, clean crisp white SF-Pro "
            "wordmark 'LibreTV' centered underneath, generous safe margins, minimalist luxury, zero watermarks."
        ),
    ),
    (
        "splash_master.png",
        "16:9",
        [
            ("splash_fhd.png", 1920, 1080),
            ("splash_hd.png", 1280, 720),
            ("splash_sd.png", 720, 480),
        ],
        (
            "Cinematic Apple TV+ style 16:9 opening splash screen for 'LibreTV'. Pure cinema black outer edges "
            "with a soft obsidian-amber center light bloom, centered sculptural dark glass squircle emblem with "
            "glowing warm amber play prism and crisp white 'LibreTV' wordmark below, generous negative space, ultra clean."
        ),
    ),
]

endpoint = f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:generateContent?key={KEY}"

for master_name, aspect, targets, prompt in PROMPTS:
    body = json.dumps({
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": {"responseModalities": ["IMAGE"], "imageConfig": {"aspectRatio": aspect}},
    }).encode("utf-8")
    req = urllib.request.Request(endpoint, data=body, headers={"Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(req, timeout=90) as r:
        resp = json.loads(r.read().decode("utf-8"))
    raw = None
    for cand in resp.get("candidates", []):
        for part in cand.get("content", {}).get("parts", []):
            inline = part.get("inlineData") or part.get("inline_data")
            if inline and inline.get("data"):
                raw = base64.b64decode(inline["data"])
                break
        if raw:
            break
    if not raw:
        raise SystemExit(f"No image returned for {master_name}")
    master_path = os.path.join(BRAND_DIR, master_name)
    with open(master_path, "wb") as f:
        f.write(raw)
    print(f"Saved {master_path} ({len(raw)} bytes)")
    for out_name, w, h in targets:
        dest = os.path.join(IMG_DIR, out_name)
        subprocess.check_call(["sips", "-s", "format", "png", "-z", str(h), str(w), master_path, "--out", dest], stdout=subprocess.DEVNULL)
        print(f"Resized -> {dest} ({w}x{h})")
