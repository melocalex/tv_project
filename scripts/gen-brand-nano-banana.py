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
            "Flagship Apple TV style app icon tile for a free open-source TV app called 'LibreTV'. "
            "4:3 ratio, deep electric midnight-blue to violet-black background. Centered: a joyful smiling stylized Tux penguin mascot "
            "inside a glowing neon cyan-to-violet rounded squircle glass frame, with a luminous electric cyan-to-purple orbital broadcast ring "
            "wrapping dynamically around the penguin and a glowing cyan-to-magenta rounded play triangle on its white belly. "
            "Clean crisp white & cyan SF-Pro typography 'LibreTV' below with generous safe margins, vivid OLED colors, ultra sharp, zero watermarks."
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
            "Cinematic Apple TV+ style 16:9 widescreen opening splash screen for 'LibreTV'. "
            "Deep midnight black outer edges exploding into vivid electric cyan, royal blue, and neon violet-magenta aurora light ribbons in the center. "
            "Centered: the joyful smiling Tux penguin mascot inside a glowing cyan-to-purple glass squircle with a luminous orbital broadcast ring "
            "and cyan-to-violet play button on his belly, with crisp glowing 'LibreTV' wordmark and 'FREE · OPEN SOURCE · TV' cleanly below, ultra vivid."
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
