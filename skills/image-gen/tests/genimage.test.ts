import { afterAll, beforeAll, beforeEach, expect, setDefaultTimeout, test } from "bun:test";
import { chmod, mkdir, mkdtemp, readdir, rm, symlink } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";

const SCRIPT = join(import.meta.dir, "..", "genimage.ts");
const API = "https://generativelanguage.googleapis.com/v1beta";
// Every case starts a process, which is slow on a loaded machine.
setDefaultTimeout(90_000);

let dir: string;
let work: string;

// Preloaded into the CLI process: records each request and answers like the Gemini API.
const FAKE_API = `
import { appendFileSync } from "node:fs";
let calls = 0;
globalThis.fetch = async (url, init) => {
  const headers = Object.fromEntries(new Headers(init.headers));
  const body = init.body ? JSON.parse(init.body) : null;
  appendFileSync(process.env.LOG, JSON.stringify({ url, method: init.method, headers, body }) + "\\n");
  if (process.env.FAIL_CALL === String(++calls))
    return Response.json({ error: { message: "boom " + headers["x-goog-api-key"] } }, { status: 500 });
  if (process.env.REPLY) return new Response(process.env.REPLY);
  if (!body) return Response.json({ models: [{ name: "models/gemini-4-neon" }, { name: "models/gemini-3-pro-image" }] });
  const image = (mime_type) => ({ type: "image", mime_type, data: Buffer.from(mime_type).toString("base64") });
  const svg = body.generation_config?.image_config?.task === "svg_layering";
  const types = svg ? ["image/png", "image/svg+xml"] : [body.response_format.mime_type];
  return Response.json({ status: "completed", steps: [{ type: "thought" }, { type: "model_output", content: types.map(image) }] });
};`;

beforeAll(async () => {
  dir = await mkdtemp(join(tmpdir(), "genimage-test-"));
  await Bun.write(join(dir, "fake.ts"), FAKE_API);
});
beforeEach(async () => {
  work = await mkdtemp(join(dir, "case-"));
});
afterAll(() => rm(dir, { recursive: true, force: true }));

async function run(args: string[], env: Record<string, string> = {}) {
  const log = `${work}.${crypto.randomUUID()}.log`;
  const proc = Bun.spawn([process.execPath, "--preload", join(dir, "fake.ts"), SCRIPT, ...args], {
    cwd: work,
    env: { PATH: process.env.PATH ?? "", GEMINI_API_KEY: "secret-key", LOG: log, ...env },
    stdout: "pipe",
    stderr: "pipe",
  });
  const [status, stdout, stderr] = await Promise.all([
    proc.exited,
    new Response(proc.stdout).text(),
    new Response(proc.stderr).text(),
  ]);
  const requests = (await Bun.file(log).exists())
    ? (await Bun.file(log).text()).trim().split("\n").map((line) => JSON.parse(line))
    : [];
  return { status, stdout, stderr, requests, files: (await readdir(work)).sort() };
}
const read = (name: string) => Bun.file(join(work, name)).text();

test("generate sends one unstored request to the fast model and writes the image", async () => {
  const { status, requests } = await run(["generate", "a boat"]);
  expect(status).toBe(0);
  expect(await read("image.png")).toBe("image/png");
  expect(requests).toHaveLength(1);
  expect(requests[0]).toMatchObject({
    url: `${API}/interactions`,
    method: "POST",
    headers: { "x-goog-api-key": "secret-key", "api-revision": "2026-05-20" },
  });
  expect(requests[0].body).toEqual({
    model: "gemini-nano-banana-3",
    store: false,
    input: [{ type: "text", text: "a boat" }],
    response_format: { type: "image", mime_type: "image/png" },
  });
});

test("size, aspect, and pro alias reach the request; WxH maps to the nearest pair", async () => {
  const [named, pixels] = await Promise.all([
    run(["generate", "x", "a.jpg", "--model", "pro", "--size", "2k", "--aspect", "16:9"]),
    run(["generate", "x", "b.png", "--size", "1536x1024"]),
  ]);
  expect([named.status, pixels.status]).toEqual([0, 0]);
  expect(await read("a.jpg")).toBe("image/jpeg");
  expect(named.requests[0].body.model).toBe("gemini-3-pro-image");
  expect(named.requests[0].body.response_format).toEqual({
    type: "image", mime_type: "image/jpeg", aspect_ratio: "16:9", image_size: "2K",
  });
  expect(pixels.requests[0].body.response_format).toMatchObject({ aspect_ratio: "3:2", image_size: "1K" });
});

test("transparent asks for a native transparent background", async () => {
  const { status, requests } = await run(["generate", "x", "a.png", "--transparent"]);
  expect(status).toBe(0);
  expect(requests[0].body.response_format).toEqual({ type: "image", mime_type: "image/png", background: "transparent" });
});

test("svg output writes the vector, not the PNG preview", async () => {
  const { status, requests } = await run(["generate", "x", "a.svg"]);
  expect(status).toBe(0);
  expect(await read("a.svg")).toBe("image/svg+xml");
  expect(requests[0].body).toMatchObject({
    response_modalities: ["text", "image"],
    generation_config: { image_config: { task: "svg_layering" } },
  });
  expect(requests[0].body.response_format).toEqual({ type: "image" });
});

test("edit sends every input image before the prompt", async () => {
  await Bun.write(join(work, "in.png"), "one");
  await Bun.write(join(work, "ref.webp"), "two");
  const { status, requests } = await run(["edit", "in.png", "ref.webp", "--", "match ref.webp", "out.png"]);
  expect(status).toBe(0);
  expect(await read("out.png")).toBe("image/png");
  expect(requests[0].body.input).toEqual([
    { type: "image", mime_type: "image/png", data: btoa("one") },
    { type: "image", mime_type: "image/webp", data: btoa("two") },
    { type: "text", text: "match ref.webp" },
  ]);
});

test("a failed image does not discard the ones that succeeded, and errors hide the key", async () => {
  const { status, stdout, stderr, files } = await run(["generate", "x", "a.png", "--n", "3"], { FAIL_CALL: "2" });
  expect(status).toBe(1);
  expect(files).toEqual(["a-1.png", "a-3.png"]);
  expect(stdout.trim().split("\n")).toHaveLength(2);
  expect(stderr).toContain("1 of 3 image(s) failed");
  expect(stderr).toContain("boom");
  expect(stderr).not.toContain("secret-key");
});

test("a reply without image bytes fails with the API's reason and writes nothing", async () => {
  const empty = { status: "completed", steps: [{ type: "model_output", content: [{ type: "image", mime_type: "image/png", data: " " }] }] };
  const [blank, failed] = await Promise.all([
    run(["generate", "x"], { REPLY: JSON.stringify(empty) }),
    run(["generate", "x"], { REPLY: JSON.stringify({ status: "failed", error: { message: "blocked" }, steps: [] }) }),
  ]);
  expect([blank.status, failed.status]).toEqual([1, 1]);
  expect(failed.stderr).toContain("blocked");
  expect(await readdir(work)).toEqual([]);
});

test("models lists image models and rejects an unexpected reply", async () => {
  const [listed, odd] = await Promise.all([run(["models"]), run(["models"], { REPLY: "{}" })]);
  expect(listed.status).toBe(0);
  expect(listed.requests[0]).toMatchObject({ url: `${API}/models?pageSize=1000`, method: "GET" });
  expect(listed.stdout).toBe("gemini-3-pro-image\n");
  expect(odd.status).toBe(1);
});

test("the Proton Pass fallback reads the key from the named item", async () => {
  const key = `AIza${"k".repeat(35)}`;
  const bin = await mkdtemp(join(dir, "bin-"));
  await Bun.write(join(bin, "pass-cli"), `#!/bin/sh\necho "$*" > "${bin}/args"\necho '{"password":"${key}"}'\n`);
  await Bun.$`chmod +x ${join(bin, "pass-cli")}`;
  const { status, requests } = await run(["models"], {
    GEMINI_API_KEY: "",
    PATH: `${bin}:${process.env.PATH}`,
    GENIMAGE_PASS_VAULT: "My Vault",
    GENIMAGE_PASS_ITEM: "my-item",
  });
  expect(status).toBe(0);
  expect(requests[0].headers["x-goog-api-key"]).toBe(key);
  expect(await Bun.file(join(bin, "args")).text()).toContain("--vault-name My Vault --item-title my-item");
});

test("usage errors exit 2 before the key is read, and never touch an input", async () => {
  await Bun.write(join(work, "in.png"), "one");
  await symlink("in.png", join(work, "link.png"));
  await mkdir(join(work, "folder.png"));
  await Bun.write(join(work, "locked.png"), "keep");
  await chmod(join(work, "locked.png"), 0o444);
  const cases = [
    ["generate", "x", "a.webp"],
    ["generate", "x", "folder.png"],
    ["generate", "x", "locked.png"],
    ["generate", "x", "in.png/sub/out.png"],
    ["generate", "x", "a.jpg", "--transparent"],
    ["generate", "x", "a.png", "--transparent", "--model", "pro"],
    ["generate", "x", "a.svg", "--model", "pro"],
    ["generate", "x", "--model", "pro", "--size", "8K"],
    ["generate", "x", "--model", "pro", "--aspect", "1:8"],
    ["generate", "x", "--quality", "high"],
    ["generate", "x", "--size", "512"],
    ["generate", "x", "--aspect", ""],
    ["edit", "in.png", "change it", "in.png"],
    ["edit", "in.png", "change it", "link.png"],
    ["edit", "missing.png", "change it"],
    ["edit", "in.png", "change it", "out.svg"],
  ];
  // No key at all: reading it first would exit 1.
  const results = await Promise.all(cases.map((args) => run(args, { GEMINI_API_KEY: "" })));
  expect(results.map(({ status }, i) => [...cases[i], status])).toEqual(cases.map((args) => [...args, 2]));
  expect(results.flatMap(({ requests }) => requests)).toEqual([]);
  expect((await readdir(work)).sort()).toEqual(["folder.png", "in.png", "link.png", "locked.png"]);
  expect(await read("in.png")).toBe("one");
});
