# image-gen: maintainer notes

A small command-line bridge to the Google Gemini image models: text-to-image, edits with one or more input images, native transparent PNG, and layered SVG.

## Setup

Symlink or copy this directory into the host agent's skills directory. It needs:

- [Bun](https://bun.sh/)
- a Gemini API key in `GEMINI_API_KEY` or `GOOGLE_API_KEY`
- network access to `generativelanguage.googleapis.com`

To read the key from Proton Pass instead, install `pass-cli`, log in, and name the vault and item in one of two ways:

- copy `references/local.template.json` to `references/local.json` (gitignored) and fill it in, or
- set `GENIMAGE_PASS_VAULT` and `GENIMAGE_PASS_ITEM`, which win over the file.

`GENIMAGE_MODEL` changes the default model.

## Checks

```bash
bun test skills/image-gen     # from the repo root; no network, no key, no cost
```

A change to the request shape also needs one real `generate`, because the tests use a fake API.

## Design rationale

- One Bun script with no packages keeps installation to a symlink.
- It uses the Interactions endpoint, not `generateContent`. That is where Google documents transparent backgrounds and layered SVG, so neither needs local image processing.
- Requests send `store: false`, so prompts and images are not kept as retrievable interactions.
- Arguments are checked before the key is read or a request is made. Usage errors exit with status 2, everything else with status 1.
- With `--n`, each image is its own request. Images that succeed are written even when another fails, because each one is billed.
- WebP output is absent because the API rejects it.

Models, prices, and limits were last checked on 2026-12-27 against the [image generation](https://ai.google.dev/gemini-api/docs/image-generation) and [pricing](https://ai.google.dev/gemini-api/docs/pricing) docs. Check them again before changing a default.

Keep account-specific details in `references/local.json`, never in a tracked file.
