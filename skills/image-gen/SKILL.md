---
name: image-gen
description: Generate or edit images (illustrations, logos, app icons, infographics, social cards, textures, sprites, mockup imagery, photo edits, transparent cut-outs, SVG vectors) with the Google Gemini API. Use when the user asks for an image to be created or changed ("make a hero image", "edit this photo", "remove the background"), or when a task needs a visual asset. Do not use when hand-written SVG, HTML/CSS, or Mermaid fits better, as for precise technical diagrams.
---

# Image generation

Use the Bun CLI `genimage.ts` in this skill's directory. Every image bills the user's Gemini API account, so confirm the scope before a large batch.

## Run

```bash
G=<this skill's directory>/genimage.ts

# Text to image
bun $G generate "prompt" out.png [--model fast|pro] [--size 1K|2K|4K|8K] [--aspect 16:9] [--n 3]

# Transparent PNG (fast model only)
bun $G generate "a red paper boat, isolated object" boat.png --transparent

# Layered, editable SVG (fast model only)
bun $G generate "flat two-colour snowflake icon" flake.svg

# Edit: one or more input images (up to 14), then the prompt
bun $G edit input.png [reference.png ...] "make the background dusk" out.png

# Image models this key can use
bun $G models
```

The output extension picks the format: `.png`, `.jpg`, or `.svg`. Pass `--aspect` whenever the shape matters: without it an edit keeps the input's ratio, but a generation may come out in any ratio. `--help` lists every option.

## Choose the model

| | `fast` (default) | `pro` |
|---|---|---|
| Model | `gemini-nano-banana-3` | `gemini-3-pro-image` |
| Use for | drafts, variants, most finished work, anything transparent, SVG, or 8K | dense or exact text, complex layouts, a final asset where `fast` fell short |
| Approximate price per image | 1K $0.034, 2K $0.05, 4K $0.11, 8K $0.34 | 1K and 2K $0.13, 4K $0.24 |

Explore on `fast` at 1K. If a result misses on text or fidelity after one sharper prompt, move to `pro` instead of repeating `fast`. `pro` refuses `--transparent` and SVG.

## Look at every result

Read the output image and compare it with the request: composition, text, dimensions, requested details. Then use `edit` for a targeted fix that keeps the composition, or generate again when the concept itself is wrong.

The image viewer can ignore alpha and show noisy colour where a transparent PNG is empty. That is not a failed cut-out. Confirm the alpha channel with `sips -g hasAlpha out.png` (macOS) and check the edges by placing the image on a solid colour.

Give the user the final path and name any requested property you could not verify.

## macOS app icons

macOS 26 shrinks a legacy `.icns` icon and boxes it in a grey rounded tile. For an icon that gets the system shape and Liquid Glass:

1. Generate two layers at `--size 1K --aspect 1:1`: a full-bleed background ("edge to edge, no border, no rounded corners, calm centre"), and the symbol with `--transparent` ("single isolated object, crisp edges, no drop shadow or glow, nothing else").
2. Put them in an Icon Composer bundle: `AppIcon.icon/Assets/{bg,fg}.png` plus `AppIcon.icon/icon.json` with two groups (foreground first, `"glass": true`, and `"position": {"scale": 0.78, "translation-in-points": [0, 0]}` to size the symbol; the background with `"glass": false`) and `"supported-platforms": {"squares": ["macOS"]}`.
3. Compile with `xcrun actool <abs>/AppIcon.icon --compile <abs>/X.app/Contents/Resources --platform macosx --minimum-deployment-target 13.0 --app-icon AppIcon --output-partial-info-plist <abs>/partial.plist`. Use absolute paths; actool can resolve relative ones against the wrong directory. Set `CFBundleIconFile` and `CFBundleIconName` to `AppIcon` in `Info.plist`.
4. Check the result with `NSWorkspace.shared.icon(forFile:)` on the built bundle. A tinted icon style in the user's settings recolours that render; the generated `AppIcon.icns` shows the default colours.

## Authentication

The script reads `$GEMINI_API_KEY`, then `$GOOGLE_API_KEY`, then Proton Pass through `pass-cli` when configured (README.md). If `pass-cli` reports no session, ask the user to run `pass-cli login`. Never print a key.
