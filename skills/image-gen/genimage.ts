#!/usr/bin/env bun
/**
 * Generate or edit images with the Google Gemini API (Interactions endpoint).
 * Run with --help for usage. No dependencies beyond Bun.
 */

import { access, constants, mkdir, stat } from "node:fs/promises";
import { dirname, extname, join, resolve } from "node:path";

const API_BASE = "https://generativelanguage.googleapis.com/v1beta";
const API_REVISION = "2026-05-20";
const REQUEST_TIMEOUT_MS = 300_000;
const LOCAL_CONFIG = join(import.meta.dir, "references", "local.json");

const FAST_MODEL = "gemini-nano-banana-3";
const PRO_MODEL = "gemini-3-pro-image";
const MODEL_ALIASES: Record<string, string> = { fast: FAST_MODEL, pro: PRO_MODEL };

const IMAGE_SIZES = ["1K", "2K", "4K", "8K"];
// The last four are extreme ratios that the pro model does not accept.
const ASPECT_RATIOS = [
  "1:1", "2:3", "3:2", "3:4", "4:3", "4:5", "5:4", "9:16", "16:9", "21:9", "1:4", "4:1", "1:8", "8:1",
];
const OUTPUT_MIME: Record<string, string> = {
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".svg": "image/svg+xml",
};
const INPUT_MIME: Record<string, string> = {
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".webp": "image/webp",
};
const MAX_INPUTS = 14;
const MAX_INPUT_BYTES = 50 * 1024 * 1024;

const USAGE = `Usage:
  bun genimage.ts generate "prompt" [outfile] [options]
  bun genimage.ts edit input.png [input2.png ...] "prompt" [outfile] [options]
  bun genimage.ts models

The outfile extension picks the format: .png (default), .jpg/.jpeg, or .svg
(generate only). Prints the absolute path of every file written.

Options:
  --model MODEL    fast (${FAST_MODEL}, default), pro (${PRO_MODEL}),
                   or an exact model id. Overrides $GENIMAGE_MODEL
  --size SIZE      ${IMAGE_SIZES.join(", ")}, or WIDTHxHEIGHT, which maps to the
                   nearest size and aspect ratio. API default: 1K. 8K: fast only
  --aspect RATIO   ${ASPECT_RATIOS.slice(0, 10).join(", ")}; fast also takes
                   ${ASPECT_RATIOS.slice(10).join(", ")}. Default: the input's ratio, or the model's choice
  --transparent    Transparent background (PNG, fast only)
  --n COUNT        Integer 1-8 (default: 1); files get -1, -2, ... suffixes
  -h, --help       Show this help

Use -- before a prompt that begins with a hyphen or, in edit, ends in an image extension.`;

class UsageError extends Error {}

type Flags = {
  model: string;
  size?: string;
  aspect?: string;
  n: number;
  transparent: boolean;
};
type ParsedArgs = { positional: string[]; flags: Flags; literalStart: number | null };
type InputImage = { type: "image"; mime_type: string; data: string };

function resolveModel(raw: string): string {
  const value = raw.trim();
  return MODEL_ALIASES[value.toLowerCase()] ?? value;
}

function parseSize(raw: string): { size: string; aspect?: string } {
  const named = raw.trim().toUpperCase();
  if (IMAGE_SIZES.includes(named)) return { size: named };
  const match = named.match(/^([1-9]\d*)X([1-9]\d*)$/);
  if (!match) throw new UsageError(`--size must be ${IMAGE_SIZES.join(", ")}, or WIDTHxHEIGHT (got "${raw}").`);
  const [width, height] = [Number(match[1]), Number(match[2])];
  const distance = (ratio: string) => {
    const [w, h] = ratio.split(":").map(Number);
    return Math.abs(Math.log(width / height / (w / h)));
  };
  const longest = Math.max(width, height);
  return {
    size: longest <= 1536 ? "1K" : longest <= 3072 ? "2K" : longest <= 6144 ? "4K" : "8K",
    aspect: ASPECT_RATIOS.reduce((best, ratio) => (distance(ratio) < distance(best) ? ratio : best)),
  };
}

function parseFlags(args: string[]): ParsedArgs {
  const flags: Flags = {
    model: resolveModel(process.env.GENIMAGE_MODEL?.trim() || FAST_MODEL),
    n: 1,
    transparent: false,
  };
  let explicitAspect: string | undefined;
  const positional: string[] = [];
  const seen = new Set<string>();
  let literalStart: number | null = null;

  for (let i = 0; i < args.length; i++) {
    const arg = args[i];
    if (arg === "--") {
      literalStart = positional.length;
      positional.push(...args.slice(i + 1));
      break;
    }
    if (!arg.startsWith("-")) {
      positional.push(arg);
      continue;
    }
    if (!["--model", "--size", "--aspect", "--n", "--transparent"].includes(arg))
      throw new UsageError(`Unknown option: ${arg}`);
    if (seen.has(arg)) throw new UsageError(`Option may only be specified once: ${arg}`);
    seen.add(arg);

    if (arg === "--transparent") {
      flags.transparent = true;
      continue;
    }
    const value = args[++i];
    if (value === undefined || value.startsWith("--")) throw new UsageError(`${arg} requires a value.`);
    if (arg === "--model") flags.model = resolveModel(value);
    else if (arg === "--size") Object.assign(flags, parseSize(value));
    else if (arg === "--aspect") explicitAspect = value;
    else if (arg === "--n") flags.n = Number(value);
  }

  if (explicitAspect !== undefined) flags.aspect = explicitAspect;
  if (!flags.model) throw new UsageError("--model cannot be empty.");
  if (flags.aspect !== undefined && !ASPECT_RATIOS.includes(flags.aspect))
    throw new UsageError(`--aspect must be one of ${ASPECT_RATIOS.join(", ")} (got "${flags.aspect}").`);
  if (!Number.isSafeInteger(flags.n) || flags.n < 1 || flags.n > 8)
    throw new UsageError("--n must be an integer from 1 to 8.");
  if (flags.model === PRO_MODEL && (flags.size === "8K" || ASPECT_RATIOS.indexOf(flags.aspect ?? "") >= 10))
    throw new UsageError(`${PRO_MODEL} has no 8K size and no ${ASPECT_RATIOS.slice(10).join(", ")} ratio. Use --model fast.`);
  return { positional, flags, literalStart };
}

function outputMime(outfile: string, flags: Flags): string {
  const mime = OUTPUT_MIME[extname(outfile).toLowerCase()];
  if (!mime) throw new UsageError(`Output path must end in .png, .jpg, .jpeg, or .svg: ${outfile}`);
  if (flags.transparent && mime !== "image/png") throw new UsageError("--transparent needs a .png output path.");
  if (flags.model === PRO_MODEL && (flags.transparent || mime === "image/svg+xml"))
    throw new UsageError(`${PRO_MODEL} has no transparent or SVG output. Use --model fast.`);
  return mime;
}

function outputPath(outfile: string, index: number, total: number): string {
  if (total === 1) return resolve(outfile);
  const extension = extname(outfile);
  return resolve(`${outfile.slice(0, -extension.length)}-${index + 1}${extension}`);
}

async function passCoordinates(): Promise<{ vault: string; item: string } | null> {
  let local: { passVault?: unknown; passItem?: unknown } = {};
  const file = Bun.file(LOCAL_CONFIG);
  if (await file.exists()) {
    try {
      local = (await file.json()) ?? {};
    } catch {
      throw new Error(`${LOCAL_CONFIG} is not valid JSON.`);
    }
  }
  const pick = (env: string | undefined, fallback: unknown) =>
    env?.trim() || (typeof fallback === "string" ? fallback.trim() : "");
  const vault = pick(process.env.GENIMAGE_PASS_VAULT, local.passVault);
  const item = pick(process.env.GENIMAGE_PASS_ITEM, local.passItem);
  if (!vault && !item) return null;
  if (!vault || !item)
    throw new Error("Proton Pass fallback is incomplete: configure both the vault and the item (see README.md).");
  return { vault, item };
}

async function getApiKey(): Promise<string> {
  const environmentKey = process.env.GEMINI_API_KEY?.trim() || process.env.GOOGLE_API_KEY?.trim();
  if (environmentKey) return environmentKey;

  const pass = await passCoordinates();
  if (!pass)
    throw new Error("No Gemini API key configured. Set $GEMINI_API_KEY, or configure Proton Pass (see README.md).");

  let proc;
  try {
    proc = Bun.spawn(
      ["pass-cli", "item", "view", "--vault-name", pass.vault, "--item-title", pass.item, "--output", "json"],
      { stdout: "pipe", stderr: "pipe" },
    );
  } catch (error) {
    throw new Error(`Could not start pass-cli: ${message(error)}. Install it or set $GEMINI_API_KEY.`);
  }
  const [status, stdout, stderr] = await Promise.all([
    proc.exited,
    new Response(proc.stdout).text(),
    new Response(proc.stderr).text(),
  ]);
  if (status !== 0)
    throw new Error(
      `pass-cli could not read the configured item: ${stderr.trim() || `exit code ${status}`}. Log in with "pass-cli login" and try again.`,
    );
  const match = stdout.match(/AIza[0-9A-Za-z_-]{30,}|AQ\.[0-9A-Za-z._-]{30,}/);
  if (!match) throw new Error("The configured Proton Pass item holds no recognizable Gemini API key (AIza... or AQ....).");
  return match[0];
}

function message(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}

async function request(path: string, key: string, body?: unknown): Promise<any> {
  let response: Response;
  try {
    response = await fetch(`${API_BASE}${path}`, {
      method: body ? "POST" : "GET",
      headers: {
        "x-goog-api-key": key,
        "Api-Revision": API_REVISION,
        ...(body ? { "Content-Type": "application/json" } : {}),
      },
      body: body ? JSON.stringify(body) : undefined,
      signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
    });
  } catch (error) {
    throw new Error(`Could not reach the Gemini API: ${message(error)}`);
  }
  const raw = await response.text();
  let data: any;
  try {
    data = JSON.parse(raw);
  } catch {
    // Not JSON; the raw text is still useful in the error below.
  }
  if (response.ok && data) return data;

  const detail = String(data?.error?.message || raw.trim()).replaceAll(key, "[API key]").slice(0, 800);
  const recovery =
    response.status === 401 || response.status === 403
      ? " Check the API key."
      : response.status === 404
        ? ' Check --model and $GENIMAGE_MODEL; "genimage.ts models" lists the ids this key can use.'
        : response.status === 429
          ? " Check quota and rate limits, then retry."
          : response.status >= 500
            ? " This is usually transient; retry."
            : "";
  throw new Error(`Gemini API HTTP ${response.status}: ${detail}${recovery}`);
}

async function createImage(
  key: string,
  flags: Flags,
  mimeType: string,
  prompt: string,
  inputs: InputImage[],
): Promise<Buffer> {
  const svg = mimeType === "image/svg+xml";
  const data = await request("/interactions", key, {
    model: flags.model,
    store: false,
    input: [...inputs, { type: "text", text: prompt }],
    ...(svg
      ? { response_modalities: ["text", "image"], generation_config: { image_config: { task: "svg_layering" } } }
      : {}),
    response_format: {
      type: "image",
      ...(svg ? {} : { mime_type: mimeType }),
      ...(flags.aspect ? { aspect_ratio: flags.aspect } : {}),
      ...(flags.size ? { image_size: flags.size } : {}),
      ...(flags.transparent ? { background: "transparent" } : {}),
    },
  });

  const content = (Array.isArray(data.steps) ? data.steps : [])
    .filter((step: any) => step?.type === "model_output")
    .flatMap((step: any) => step.content ?? []);
  // An SVG response also carries a flattened PNG preview, so match the type asked for.
  const image = content.find((part: any) => part?.type === "image" && part.mime_type === mimeType && part.data);
  const bytes = Buffer.from(typeof image?.data === "string" ? image.data : "", "base64");
  if (bytes.length === 0) {
    const text = String(data.error?.message || content.map((part: any) => part?.text ?? "").join(" ").trim()).slice(0, 400);
    throw new Error(`Gemini returned no ${mimeType} (status: ${data.status ?? "unknown"})${text ? `: ${text}` : "."}`);
  }
  return bytes;
}

/** Runs before any billed request. Compares file identity, since a link or another letter case can name an input. */
async function checkOutputs(outfile: string, count: number, inputs: string[]): Promise<void> {
  const identity = (info: { dev: number; ino: number }) => `${info.dev}:${info.ino}`;
  const protectedFiles = new Set(await Promise.all(inputs.map(async (path) => identity(await stat(path)))));
  for (let i = 0; i < count; i++) {
    const path = outputPath(outfile, i, count);
    const existing = await stat(path).catch(() => null);
    if (existing && !existing.isFile()) throw new UsageError(`Output path is not a regular file: ${path}`);
    if (existing && protectedFiles.has(identity(existing)))
      throw new UsageError(`Output path must differ from every input image: ${path}`);
    try {
      await mkdir(dirname(path), { recursive: true });
      await access(existing ? path : dirname(path), constants.W_OK);
    } catch (error) {
      throw new UsageError(`Cannot write to ${path}: ${message(error)}`);
    }
  }
}

/** Requests run in parallel; every image that succeeds is written even when another fails, since each is billed. */
async function createAndWrite(
  flags: Flags,
  mimeType: string,
  prompt: string,
  inputs: InputImage[],
  outfile: string,
): Promise<void> {
  const key = await getApiKey();
  const results = await Promise.allSettled(
    Array.from({ length: flags.n }, async (_, index) => {
      const bytes = await createImage(key, flags, mimeType, prompt, inputs);
      const path = outputPath(outfile, index, flags.n);
      await Bun.write(path, bytes);
      return path;
    }),
  );
  for (const result of results) if (result.status === "fulfilled") console.log(result.value);
  const failures = results.flatMap((result) => (result.status === "rejected" ? [message(result.reason)] : []));
  if (failures.length > 0)
    throw new Error(`${failures.length} of ${flags.n} image(s) failed: ${[...new Set(failures)].join("; ")}`);
}

async function runGenerate(args: string[]): Promise<void> {
  const { positional, flags } = parseFlags(args);
  if (positional.length < 1 || positional.length > 2)
    throw new UsageError("generate requires a prompt and accepts one optional output path.");
  const [prompt, outfile = "image.png"] = positional;
  if (!prompt.trim()) throw new UsageError("generate requires a non-empty prompt.");
  const mimeType = outputMime(outfile, flags);
  await checkOutputs(outfile, flags.n, []);
  await createAndWrite(flags, mimeType, prompt, [], outfile);
}

async function readInput(path: string): Promise<InputImage> {
  const info = await stat(path).catch(() => null);
  if (!info?.isFile()) throw new UsageError(`Input image is not a readable file: ${path}`);
  if (info.size === 0) throw new UsageError(`Input image is empty: ${path}`);
  if (info.size >= MAX_INPUT_BYTES) throw new UsageError(`Input image must be smaller than 50 MB: ${path}`);
  const data = Buffer.from(await Bun.file(path).arrayBuffer()).toString("base64");
  return { type: "image", mime_type: INPUT_MIME[extname(path).toLowerCase()], data };
}

async function runEdit(args: string[]): Promise<void> {
  const { positional, flags, literalStart } = parseFlags(args);
  const inputLimit = literalStart ?? positional.length;
  let index = 0;
  while (index < inputLimit && INPUT_MIME[extname(positional[index]).toLowerCase()]) index++;
  const paths = positional.slice(0, index);
  const remaining = positional.slice(index);
  if (paths.length === 0) throw new UsageError("edit requires at least one PNG, JPEG, or WebP input before the prompt.");
  if (paths.length > MAX_INPUTS) throw new UsageError(`edit accepts at most ${MAX_INPUTS} input images.`);
  if (remaining.length < 1 || remaining.length > 2)
    throw new UsageError('edit requires a prompt and accepts one optional output path after it. Put -- before a prompt that ends in an image extension.');
  const [prompt, outfile = "edited.png"] = remaining;
  if (!prompt.trim()) throw new UsageError("edit requires a non-empty prompt after the input image(s).");
  const mimeType = outputMime(outfile, flags);
  if (mimeType === "image/svg+xml") throw new UsageError("SVG output is only available from generate.");

  const inputs = await Promise.all(paths.map(readInput));
  await checkOutputs(outfile, flags.n, paths);
  await createAndWrite(flags, mimeType, prompt, inputs, outfile);
}

async function runModels(args: string[]): Promise<void> {
  if (args.length > 0) throw new UsageError("models does not accept arguments.");
  const data = await request("/models?pageSize=1000", await getApiKey());
  if (!Array.isArray(data.models)) throw new Error("The model list response holds no models array.");
  const ids = data.models
    .map((model: any) => String(model?.name ?? "").replace(/^models\//, ""))
    .filter((id: string) => /image|banana/i.test(id))
    .sort();
  console.log(ids.join("\n") || "(no image models visible to this key)");
}

async function main(): Promise<void> {
  const [command, ...args] = process.argv.slice(2);
  const options = args.includes("--") ? args.slice(0, args.indexOf("--")) : args;
  if (["-h", "--help"].includes(command) || options.some((arg) => arg === "-h" || arg === "--help")) {
    console.log(USAGE);
    return;
  }
  if (command === "generate") return runGenerate(args);
  if (command === "edit") return runEdit(args);
  if (command === "models") return runModels(args);
  throw new UsageError(command ? `Unknown command: ${command}` : "A command is required.");
}

main().catch((error: unknown) => {
  if (error instanceof UsageError) {
    console.error(`${error.message}\nRun with --help for usage.`);
    process.exitCode = 2;
    return;
  }
  console.error(`genimage: ${message(error)}`);
  process.exitCode = 1;
});
