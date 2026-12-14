import { afterAll, setDefaultTimeout, test } from "bun:test";
import { dirname, resolve } from "node:path";
import { changedRegion, expect, inset, launch, packagedExe, readPng } from "@skathi-native/test";
import { compileScript, compileStyle, parse } from "vue/compiler-sfc";

await Bun.plugin({
  name: "vue-scripts",
  setup(build) {
    build.onResolve({ filter: /\.vue$/ }, ({ importer, path }) => ({
      path: resolve(dirname(importer), path), namespace: "vue-script",
    }));
    build.onLoad({ filter: /.*/, namespace: "vue-script" }, async ({ path }) => {
      const { descriptor } = parse(await Bun.file(path).text(), { filename: path });
      return { contents: compileScript(descriptor, { id: path }).content, loader: "ts" };
    });
  },
});
const { gallery } = await import("../src/gallery");

setDefaultTimeout(30_000);

// Test the real bundle, including the compiled CSS effects and Slang assets.
const build = await packagedExe({ app: ".", label: "gallery" });
const app = await launch({ app: ".", exe: build.exe, packaged: build.name, window: [1240, 800] });
afterAll(() => app.close());

const preview = app.locator(".preview");
const playback = app.locator(".playback");
const frame = async () => readPng(await app.screenshot());
const shading = () => app.eval(
  '(document.querySelector(".preview .sample-surface") ?? document.querySelector(".preview")).style.getPropertyValue("--shading")'
);

async function openShader(index) {
  if (!(await app.locator(".gallery-grid").count())) await app.locator(".gallery-link").click();
  await app.locator(".gallery-grid").waitFor();
  await app.eval(`document.querySelectorAll(".gallery-grid .art")[${index}].scrollIntoView({block:"center"})`);
  await app.locator(".gallery-grid .art").nth(index).click();
  await expect(app.locator("h1")).toHaveText(gallery[index].name);
  await preview.unhover();
}

async function selectChoice(label, index) {
  await app.eval(`(() => {
    const field = document.querySelector('select[aria-label="${label}"]');
    field.selectedIndex = ${index};
    field.dispatchEvent(new Event("change", { bubbles: true }));
  })()`);
}

async function editRange(label, value) {
  const field = app.locator(`.inspector input[aria-label="${label}"]`);
  await field.press("Ctrl+A");
  await field.type(String(value));
  await field.press("Enter");
}

test("the gallery animates, freezes and resumes", async () => {
  const cards = app.locator(".gallery-grid .tile");
  await expect(cards).toHaveCount(gallery.length);
  if ((await playback.textContent()).includes("Play")) await playback.click();
  await cards.first().unhover();
  const before = await frame();
  await Bun.sleep(200);
  const after = await frame();
  await playback.click();
  await expect(playback).toHaveText("Play all");
  const frozen = await frame();
  await Bun.sleep(200);
  const still = await frame();
  await playback.click();
  const box = inset(await cards.first().boundingBox(), 12);
  expect(changedRegion(before, after, 24, box)).not.toBeNull();
  expect(changedRegion(frozen, still, 12, box)).toBeNull();
  await Bun.sleep(200);
  expect(changedRegion(still, await frame(), 24, box)).not.toBeNull();
});

for (const [index, shader] of gallery.entries()) {
  if (shader.webgpu) continue;
  test(`${shader.name} renders its presets and exports the matching CSS and source`, async () => {
    await openShader(index);
    const region = inset(await preview.boundingBox(), 14);
    const start = await frame();
    await Bun.sleep(190);
    expect(changedRegion(start, await frame(), 18, region), shader.name).not.toBeNull();
    await playback.click();
    const paused = await frame();
    await Bun.sleep(130);
    expect(changedRegion(paused, await frame(), 12, region), shader.name).toBeNull();
    await playback.click();
    const strip = app.locator(".strip .art");
    await expect(strip).toHaveCount(shader.presets.length);
    for (const [i, preset] of shader.presets.entries()) {
      await strip.nth(i).click();
      if (preset.settings.gauge) await expect(app.locator('.preview .gauge-dial[aria-busy="true"]')).toHaveCount(0);
      expect(await shading()).toBe(shader.shading(preset.settings, false));
    }

    // Keep the user's clipboard intact.
    await app.eval('navigator.clipboard.writeText = async value => { globalThis.copied = value }');
    await app.locator(".primary").click();
    await expect(app.locator(".primary")).toContainText("Copied");
    expect(await app.eval("globalThis.copied")).toContain(`--shading: ${await shading()};`);
    await app.locator(".file-copy").click();
    await expect(app.locator(".file-copy")).toContainText("Copied");
    expect(await app.eval("globalThis.copied")).toBe(await Bun.file(`shaders/${shader.id}.slang`).text());

    if (shader.interaction === "wave") {
      await preview.click({ real: true });
      expect(await shading()).not.toEndWith(", -10)");
    }
    if (shader.interaction === "drag") {
      const x = Math.round(region.x + region.w / 2);
      const y = Math.round(region.y + region.h / 2);
      await app.send("mouse", { kind: "down", x, y });
      await app.send("mouse", { kind: "move", x: x + 80, y, held: true });
      expect(await shading()).toEndWith(", -1)");
      await app.send("mouse", { kind: "up", x: x + 80, y });
      expect(await shading()).not.toEndWith(", -1)");
    }
    if (shader.presets[0].settings.text !== undefined) {
      const input = app.locator(".logo-input");
      await input.press("Ctrl+A");
      await input.type("Logo");
      await expect(app.locator(".preview .logo-text")).toHaveText("Logo");
    }
    await app.expectNoErrors({ advisories: true });
  });
}

async function checkPlayerExport(shader, preset) {
  const { id, name } = shader;
  await app.locator(".source-row button").click();
  await expect(app.locator(".source-row button")).toContainText("Copied");
  const script = await app.eval("globalThis.copied");
  expect(script).toStartWith((await Bun.file("src/shaders/gpu-player.ts").text()).trimEnd());
  expect(script).not.toContain('from "./gpu-player"');
  expect(script).toContain('from "skathi:gpu"');
  expect(script).toContain(`source.structs.${name}.writer()`);
  expect(script).toContain(`import source from "./${id}.slang"`);
  expect(script).toContain(`export async function mount${name}`);
  expect(script).toContain(`${id}.update(${JSON.stringify(shader.webgpu(preset.settings))},`);
  new Bun.Transpiler({ loader: "ts" }).transformSync(script);
}

test("WebGPU Star runs in Skathi, rotates while paused and exports typed Slang bindings for all spectra", async () => {
  const index = gallery.findIndex(s => s.id === "star");
  const star = gallery[index];
  await openShader(index);
  await expect(app.locator(".preview canvas")).toBeVisible();
  const viewport = await preview.boundingBox();
  const region = inset(viewport, 12);
  const x = Math.round(region.x + region.w / 2);
  const y = Math.round(region.y + region.h / 2);
  const centre = { x: x - 48, y: y - 48, w: 96, h: 96 };
  // The first preview waits for the shared device and its compiled pipelines.
  let start = await frame();
  for (let i = 0; i < 30 && start.luma(x, y) < 40; ++i) {
    await Bun.sleep(80);
    start = await frame();
  }
  if (await app.locator('.playback[aria-label="Play"]').count()) await playback.click();
  await Bun.sleep(220);
  expect(changedRegion(start, await frame(), 18, region)).not.toBeNull();
  await playback.click();
  await Bun.sleep(100);
  const paused = await frame();
  await Bun.sleep(150);
  expect(changedRegion(paused, await frame(), 3, region)).toBeNull();
  // Both control rates affect the next time step, never a frozen frame.
  await editRange("Rotation value", 4);
  await editRange("Speed value", 0.3);
  await Bun.sleep(100);
  expect(changedRegion(paused, await frame(), 3, region)).toBeNull();
  await app.send("mouse", { kind: "down", x, y });
  await app.send("mouse", { kind: "move", x: x + 110, y: y + 44, held: true });
  await app.send("mouse", { kind: "up", x: x + 110, y: y + 44 });
  await Bun.sleep(100);
  expect(changedRegion(paused, await frame(), 30, centre)).not.toBeNull();

  await app.eval('navigator.clipboard.writeText = async value => { globalThis.copied = value }');
  await app.locator(".primary").click();
  expect(await app.eval("globalThis.copied")).toBe(await Bun.file("src/shaders/star.slang").text());
  const strip = app.locator(".strip .art");
  await expect(strip).toHaveCount(star.presets.length);
  const warm = (_, [r, g, b]) => r > g && g > b;
  const colors = {
    "Sun · G2": warm,
    "Class A": (_, [r, g, b]) => b > r + 10 && g > r,
    "Class K": warm,
    "Green WD": (_, [r, g, b]) => g > r + 12 && g > b,
    "White light": (_, [r, g, b]) => b > 140 && Math.abs(r - b) < 40,
    "Flare": warm,
    "CME": warm,
  };
  for (const [i, preset] of star.presets.entries()) {
    await strip.nth(i).click();
    await Bun.sleep(110);
    const { offsetX, zoom } = preset.settings.values;
    const radius = zoom * Math.min(viewport.w, viewport.h) / 2;
    const sample = { ...centre, x: centre.x + Math.round(offsetX * radius) };
    expect((await frame()).count(sample, colors[preset.name]), preset.name).toBeGreaterThan(sample.w * sample.h / 2);
  }
  await checkPlayerExport(star, star.presets.at(-1));

  await strip.nth(star.presets.findIndex(p => p.name === "Flare")).click();
  await Bun.sleep(110);
  const flare = await frame();
  const offLimb = { ...region, h: Math.floor(region.h * 0.25) };
  await editRange("Loop height value", 0.35);
  await Bun.sleep(110);
  expect(changedRegion(flare, await frame(), 30, offLimb)).not.toBeNull();
  await app.locator(".inspector-heading button").click();
  await Bun.sleep(110);
  expect(changedRegion(flare, await frame(), 4, region)).toBeNull();
  await editRange("Streamers value", 0);
  await Bun.sleep(110);
  const stillAir = await frame();
  expect(changedRegion(flare, stillAir, 15, offLimb)).not.toBeNull();

  // With the background and bloom disabled, only the plasma can light
  // these pixels above the limb. Switching passes must leave no stale glow.
  await editRange("Bloom value", 0);
  await editRange("Star field value", 0);
  await editRange("Corona value", 0);
  await editRange("Ejections value", 0);
  await Bun.sleep(110);
  const loops = await frame();
  const bright = (_, [r]) => r > 100;
  expect(loops.count(offLimb, bright)).toBeGreaterThan(100);
  await editRange("Coronal rain value", 0);
  await Bun.sleep(110);
  expect(changedRegion(loops, await frame(), 12, offLimb)).not.toBeNull();
  await editRange("Prominences value", 0);
  await Bun.sleep(110);
  const bare = await frame();
  expect(bare.count(offLimb, bright)).toBe(0);
  await editRange("Corona value", 1);
  await Bun.sleep(110);
  const corona = await frame();
  expect(changedRegion(bare, corona, 8, offLimb)).not.toBeNull();
  await editRange("Spicules value", 0);
  await Bun.sleep(110);
  expect(changedRegion(corona, await frame(), 25, region)).not.toBeNull();
  await app.locator(".inspector-heading button").click();
  await Bun.sleep(110);
  expect(changedRegion(flare, await frame(), 4, region)).toBeNull();

  // A quiet disk at unit exposure isolates the actual spectral conversion.
  await strip.nth(star.presets.findIndex(p => p.name === "Green WD")).click();
  for (const label of ["Granulation", "Activity", "Corona", "Bloom", "Color boost"]) await editRange(label + " value", 0);
  await Bun.sleep(100);
  const dz = (await frame()).at(x, y);
  for (const [i, channel] of [208, 255, 180].entries()) expect(Math.abs(dz[i] - channel)).toBeLessThan(3);
  await selectChoice("Spectrum", 0);
  await Bun.sleep(100);
  const continuum = (await frame()).at(x, y);
  for (const [i, channel] of [255, 217, 177].entries()) expect(Math.abs(continuum[i] - channel)).toBeLessThan(3);
  await playback.click();
  await app.expectNoErrors({ advisories: true });
});

test("WebGPU CME expands beyond the limb, rotates behind the disk and clears independently", async () => {
  const index = gallery.findIndex(s => s.id === "star");
  const presets = gallery[index].presets;
  const cme = presets.findIndex(p => p.name === "CME");
  const { offsetX, offset, zoom, reach, ejections } = presets[cme].settings.values;
  await openShader(index);
  if (await app.locator('.playback[aria-label="Pause"]').count()) await playback.click();
  await app.locator(".strip .art").nth(cme).click();
  // Isolate ejected material in the open space to the right of the disk.
  for (const label of ["Corona", "Prominences", "Bloom", "Star field"]) await editRange(label + " value", 0);
  const view = await preview.boundingBox();
  const outer = {
    x: Math.round(view.x + view.w * 0.76), y: Math.round(view.y + view.h * 0.1),
    w: Math.floor(view.w * 0.21), h: Math.floor(view.h * 0.8),
  };
  const bright = (_, [r]) => r > 68;
  const sample = async (control, value) => {
    await editRange(control + " value", value);
    await Bun.sleep(110);
    return frame();
  };
  expect((await sample("CME phase", 0.18)).count(outer, bright)).toBe(0);
  const expanded = await sample("CME phase", 0.44);
  expect(expanded.count(outer, bright)).toBeGreaterThan(200);
  await Bun.sleep(150);
  expect(changedRegion(expanded, await frame(), 3, outer)).toBeNull();
  expect((await sample("CME reach", 0.3)).count(outer, bright)).toBe(0);
  expect(changedRegion(expanded, await sample("CME reach", reach), 3, outer)).toBeNull();
  expect((await sample("Ejections", 0)).count(outer, bright)).toBe(0);

  // The same material can obscure the near side but must not shine through
  // the disk from the far side. Exclude the limb, where it remains visible.
  const radius = zoom * Math.min(view.w, view.h) / 2;
  const disk = {
    x: Math.round(view.x + view.w / 2 + (offsetX - 0.5) * radius),
    y: Math.round(view.y + view.h / 2 + (offset - 0.5) * radius),
    w: Math.floor(radius), h: Math.floor(radius),
  };
  const far = await sample("Longitude", -92);
  expect(changedRegion(far, await sample("Ejections", ejections), 3, disk)).toBeNull();
  const near = await sample("Longitude", 90);
  expect(changedRegion(near, await sample("Ejections", 0), 30, disk)).not.toBeNull();
  await playback.click();
  await app.expectNoErrors({ advisories: true });
});

test("WebGPU Pulsar animates, supports inspection while paused and exports a standalone player", async () => {
  const index = gallery.findIndex(s => s.id === "pulsar");
  const pulsar = gallery[index];
  await openShader(index);
  const canvas = app.locator(".preview canvas");
  await expect(canvas).toBeVisible();
  const region = inset(await canvas.boundingBox(), 12);
  const x = Math.round(region.x + region.w / 2);
  const y = Math.round(region.y + region.h / 2);
  if (await app.locator('.playback[aria-label="Play"]').count()) await playback.click();
  for (let i = 0; i < 30 && (await frame()).luma(x, y) < 30; i++) await Bun.sleep(80);
  const start = await frame();
  await Bun.sleep(230);
  expect(changedRegion(start, await frame(), 30, region)).not.toBeNull();
  await playback.click();
  await Bun.sleep(110);
  const paused = await frame();
  await editRange("Period (s) value", 4);
  await Bun.sleep(140);
  expect(changedRegion(paused, await frame(), 3, region)).toBeNull();
  await app.send("mouse", { kind: "down", x, y });
  await app.send("mouse", { kind: "move", x: x + 120, y: y - 38, held: true });
  await app.send("mouse", { kind: "up", x: x + 120, y: y - 38 });
  await Bun.sleep(110);
  expect(changedRegion(paused, await frame(), 30, region)).not.toBeNull();

  const strip = app.locator(".strip .art");
  await expect(strip).toHaveCount(pulsar.presets.length);
  let prev = paused;
  for (const [i, preset] of pulsar.presets.entries()) {
    await strip.nth(i).click();
    await Bun.sleep(110);
    const image = await frame();
    expect(image.count(region, luma => luma > 105), preset.name).toBeGreaterThan(500);
    const disk = { x: x - 12, y: y - 12, w: 24, h: 24 };
    expect(image.count(disk, (_, [r, g, b]) => g > r + 12 && g > b + 6), preset.name).toBe(0);
    expect(changedRegion(prev, image, 30, region), preset.name).not.toBeNull();
    prev = image;
  }
  await app.eval('navigator.clipboard.writeText = async value => { globalThis.copied = value }');
  await app.locator(".primary").click();
  expect(await app.eval("globalThis.copied")).toBe(await Bun.file("src/shaders/pulsar.slang").text());
  await checkPlayerExport(pulsar, pulsar.presets.at(-1));
  await playback.click();
  await app.expectNoErrors({ advisories: true });
});

test("WebGPU Pulsar limits false color to the surrounding gas", async () => {
  const index = gallery.findIndex(s => s.id === "pulsar");
  await openShader(index);
  if (await app.locator('.playback[aria-label="Pause"]').count()) await playback.click();
  await app.locator(".strip .art").first().click();
  const view = inset(await preview.boundingBox(), 8);
  const disk = { x: view.x + view.w / 2 - 20, y: view.y + view.h / 2 - 20, w: 40, h: 40 };
  await editRange("Bloom value", 0);
  await Bun.sleep(110);
  const indigo = await frame();
  await selectChoice("Gas color", 1);
  await Bun.sleep(110);
  const copper = await frame();
  expect(changedRegion(indigo, copper, 8, view)).not.toBeNull();
  expect(changedRegion(indigo, copper, 2, disk)).toBeNull();

  // With both gas passes off, the palette must also leave the beams and sheet alone.
  await editRange("Nebula value", 0);
  await Bun.sleep(110);
  const isolated = await frame();
  await selectChoice("Gas color", 3);
  await Bun.sleep(110);
  expect(changedRegion(isolated, await frame(), 2, view)).toBeNull();
  await playback.click();
  await app.expectNoErrors({ advisories: true });
});

test("WebGPU Pulsar opens polar lines and scales the closed region with the light cylinder", async () => {
  const index = gallery.findIndex(s => s.id === "pulsar");
  await openShader(index);
  if (await app.locator('.playback[aria-label="Pause"]').count()) await playback.click();
  const i = gallery[index].presets.findIndex(p => p.name === "Dipole");
  await app.locator(".strip .art").nth(i).click();
  // View the aligned rotator from its equator at the formerly edge-on phase.
  for (const key of ["Obliquity", "Tilt", "Phase", "Plasma", "Star field", "Bloom"]) {
    await editRange(key + " value", 0);
  }
  const view = await preview.boundingBox();
  const x = view.x + view.w / 2, y = view.y + view.h / 2;
  const radius = Math.min(view.w, view.h) * gallery[index].presets[i].settings.values.zoom / 2;
  const equator = { x: x + 1.5 * radius, y: y - 3, w: 4 * radius, h: 6 };
  const polar = { x: x - 5 * radius, y: y - 5.3 * radius, w: 10 * radius, h: 0.4 * radius };
  const closed = (_, [r, g, b]) => b - r > 30 && b > 89;
  const open = (_, [r, g, b]) => r - b > 30 && r > 89;
  for (const cylinder of [5.2, 3.6]) {
    await editRange("Light cyl. (R*) value", cylinder);
    await Bun.sleep(110);
    const image = await frame();
    const loops = image.bounds(equator, closed);
    expect(loops).not.toBeNull();
    expect(Math.abs(loops.x + loops.w - x - 0.9 * cylinder * radius)).toBeLessThan(4);
    expect(image.count(equator, open)).toBe(0);
    expect(image.count(polar, open)).toBeGreaterThan(40);
    expect(image.count(polar, closed)).toBe(0);
  }
  await editRange("Field lines value", 0);
  await Bun.sleep(110);
  const bare = await frame();
  expect(bare.count(equator, closed)).toBe(0);
  expect(bare.count(polar, open)).toBe(0);
  await playback.click();
  await app.expectNoErrors({ advisories: true });
});

test("WebGPU Pulsar brightens at both pole crossings and misses an off-axis observer", async () => {
  const index = gallery.findIndex(s => s.id === "pulsar");
  await openShader(index);
  if (await app.locator('.playback[aria-label="Pause"]').count()) await playback.click();
  const preset = gallery[index].presets.findIndex(p => p.name === "Interpulse");
  await app.locator(".strip .art").nth(preset).click();
  await Bun.sleep(150);
  const view = await preview.boundingBox();
  const original = await frame();
  // Compare identical paused scenes with the observer pulse enabled and disabled.
  const pulseChanges = async phase => {
    await editRange("Phase value", phase);
    await editRange("Pulse value", 0);
    await Bun.sleep(110);
    const quiet = await frame();
    await editRange("Pulse value", 1);
    await Bun.sleep(110);
    return changedRegion(quiet, await frame(), 24, inset(view, 8));
  };
  expect(await pulseChanges(0)).not.toBeNull();
  expect(await pulseChanges(90)).toBeNull();
  expect(await pulseChanges(180)).not.toBeNull();
  await editRange("Inclination value", 30);
  expect(await pulseChanges(0)).toBeNull();
  expect(await pulseChanges(180)).toBeNull();
  await app.locator(".inspector-heading button").click();
  await Bun.sleep(120);
  expect(changedRegion(original, await frame(), 3, inset(view, 8))).toBeNull();
  await playback.click();
  await app.expectNoErrors({ advisories: true });
});

test("Progress Gauge starts at half scale, springs across zones and exports standalone Vue", async () => {
  await openShader(gallery.findIndex(s => s.id === "progress-gauge"));
  const dial = app.locator(".preview [role=meter]");
  const number = app.locator(".preview .gauge-number");
  const busy = app.locator('.preview .gauge-dial[aria-busy="true"]');
  const box = await dial.boundingBox();
  expect(box.w).toBe(260);
  expect(box.h).toBeGreaterThan(210);
  expect(await app.eval(`["label", "valuemin", "valuemax", "valuenow"].map(k =>
    document.querySelector(".preview [role=meter]").getAttribute("aria-" + k))`))
    .toEqual(["Health score", "44", "100", "72"]);
  await expect(number).toHaveText("72");
  expect(await shading()).toStartWith("progress-gauge(50, 35, 0,");
  await app.eval('navigator.clipboard.writeText = async s => { globalThis.copied = s }');
  const copy = app.locator(".vue-copy");
  await expect(copy).toHaveCount(1);
  await expect(copy).toContainText("Copy Vue");

  await app.locator('.gauge-controls [aria-label="Zones"]').click();
  await expect(app.locator('.preview [data-zone="mid"]')).toHaveCount(1);
  await app.eval(`(() => {
    const el = document.querySelector(".preview .gauge-number");
    const start = performance.now();
    globalThis.readings = [];
    function sample() {
      readings.push(Number(el.textContent));
      if (performance.now() - start < 1800) requestAnimationFrame(sample);
    }
    sample();
  })()`);
  await editRange("Current value", 88);
  await expect(busy).toHaveCount(0);
  await expect(number).toHaveText("88");
  await expect(app.locator('.preview [data-zone="good"]')).toHaveCount(1);
  if (!await app.eval('matchMedia("(prefers-reduced-motion: reduce)").matches')) {
    const samples = await app.eval("globalThis.readings");
    expect(samples.some(n => n > 72 && n < 88)).toBe(true);
    expect(Math.max(...samples)).toBeGreaterThan(88);
  }
  await editRange("Ticks value", 0);
  await editRange("Current value", 5);
  await expect(busy).toHaveCount(0);
  await expect(number).toHaveText("44");
  expect(await shading()).toStartWith("progress-gauge(0, 0, 1,");
  await app.locator(".inspector-heading button").click();
  await expect(busy).toHaveCount(0);
  expect(await shading()).toStartWith("progress-gauge(50, 35, 0,");
  await app.locator('.gauge-controls [aria-label="Demo"]').click();
  await editRange("Current value", 85);
  await expect(app.locator('.gauge-controls [aria-label="Demo"][aria-checked="true"]')).toHaveCount(0);
  await editRange("Label", "Gain $& </script>");
  await selectChoice("Theme", 1);
  await copy.click();
  await expect(copy).toContainText("Copied");
  const source = await app.eval("globalThis.copied");
  expect(source).toContain('"value":85');
  expect(source).toContain('"min":44');
  expect(source).toContain('"ticks":35');
  expect(source).toContain('"theme":"light"');
  expect(source).toContain('"demo":false');
  expect(source).toContain('"label":"Gain $& \\u003c/script>"');
  expect(source).not.toContain('from "./');
  const filename = "ProgressGauge.vue";
  const { descriptor, errors } = parse(source, { filename });
  expect(errors).toHaveLength(0);
  const compiled = compileScript(descriptor, { id: "gauge", inlineTemplate: true });
  expect(compiled.content).toContain("zonechange");
  const style = compileStyle({ filename, source: descriptor.styles[0].content, id: "gauge" });
  expect(style.errors).toHaveLength(0);
  await app.expectNoErrors({ advisories: true });
});

test("Progress Gauge applies automatic zones and fixed tones in both themes", async () => {
  await openShader(gallery.findIndex(s => s.id === "progress-gauge"));
  await app.locator('.gauge-controls [aria-label="Zones"]').click();
  for (const [theme, value, zone, paper] of [[0, 95, "good", "#16161b"], [1, 50, "bad", "#fafafd"]]) {
    await selectChoice("Theme", theme);
    await selectChoice("Tone", 0);
    await editRange("Current value", value);
    await expect(app.locator('.preview .gauge-dial[aria-busy="true"]')).toHaveCount(0);
    await expect(app.locator(`.preview [data-zone="${zone}"]`)).toHaveCount(1);
    await expect(app.locator(".preview .gauge-number")).toHaveText(String(value));
    expect(await shading()).toEndWith(`, ${paper})`);
    await selectChoice("Tone", 2);
    await expect(app.locator('.preview [data-zone=""]')).toHaveCount(1);
    expect(await shading()).toContain(", 35, 2, #f5a623,");
  }
  await app.expectNoErrors({ advisories: true });
});

test("palette changes, numeric edits, expanded mode and reset preserve the preset", async () => {
  await openShader(0);
  for (let i = 0; i < 3; i++) await app.locator(".stepper button").nth(1).click();
  await expect(app.locator(".stepper span")).toHaveText("7");
  const hex = app.locator(".hex").nth(6);
  await hex.press("Ctrl+A");
  await hex.type("#ffffff");
  await hex.press("Enter");
  expect(await shading()).toEndWith(", 16777215)");
  const speed = app.locator(".value").first();
  await speed.press("Ctrl+A");
  await speed.type("2.5");
  await speed.press("Enter");
  await expect(speed).toHaveText("2.50");
  const custom = await shading();
  await app.locator(".expand").click();
  await expect(app.locator(".inspector")).toBeHidden();
  await app.press("Escape");
  await expect(app.locator(".inspector")).toBeVisible();
  expect(await shading()).toBe(custom);
  await app.locator(".inspector-heading button").click();
  expect(await shading()).toBe(gallery[0].shading(gallery[0].presets[0].settings, false));
  await app.expectNoErrors({ advisories: true });
});

test("Liquid Glass shades the controls independently of the scene and exports Frame Player's signature", async () => {
  if (!(await app.locator(".gallery-grid").count())) await app.locator(".gallery-link").click();
  await app.locator(".collection").click();
  await expect(app.locator(".gallery-grid .art")).toHaveCount(gallery.filter(item => item.surface).length);
  await app.locator(".gallery-grid .art").first().click();
  await expect(app.locator("h1")).toHaveText("Liquid Glass");
  await expect(app.locator(".credit")).toContainText("GPL-3.0-or-later");
  const original = "liquid-plus(40px, 14px, 0.08, 3px, 0.6, 2px, 0.6, 24px, 1.25, 0.25, 1, 0, 3, 1, 0.75, 1, -100000px, -100000px, 100000px, 100000px, 2)";
  expect(await shading()).toBe(original);
  const buttons = app.locator(".transport button");
  await buttons.nth(2).click();
  await expect(app.locator(".scene-name")).toHaveText("Ribbons");
  await buttons.first().click();
  await expect(app.locator(".scene-name")).toHaveText("Aurora");
  await app.locator(".scene-play").click();
  await app.eval('navigator.clipboard.writeText = async value => { globalThis.copied = value }');
  await app.locator(".primary").click();
  const css = await app.eval("globalThis.copied");
  expect(css).toContain(`--shading: ${original};`);
  expect(css).toContain("background-color: rgba(255, 255, 255, 0.04);");
  expect(css).toContain("border: 1px solid rgba(255, 255, 255, 0.18);");
  expect(css).toContain("border-radius: 18px;");
  expect(css).toContain("effect-quality: auto;");
  expect(css).not.toContain("grain-gradient");

  // Changing the depth on a still frame should alter only the refracted rim.
  const box = await app.locator(".preview .sample-surface").boundingBox();
  const before = await frame();
  const depth = app.locator(".value").first();
  await depth.press("Ctrl+A");
  await depth.type("0");
  await depth.press("Enter");
  expect(await shading()).toStartWith("liquid-plus(0px, 14px,");
  const after = await frame();
  expect(changedRegion(before, after, 12, box)).not.toBeNull();
  expect(changedRegion(before, after, 12, inset(box, 18))).toBeNull();
  await app.locator(".inspector-heading button").click();
  expect(await shading()).toBe(original);
  const tint = app.locator(".hex").first();
  await tint.press("Ctrl+A");
  await tint.type("#1234ab");
  await tint.press("Enter");
  await app.locator(".primary").click();
  expect(await app.eval("globalThis.copied")).toContain("rgba(18, 52, 171, 0.04)");
  await app.locator(".inspector-heading button").click();

  for (const layout of ["Button", "Card", "Player"]) {
    await app.eval(`(() => {
      const field = document.querySelector('select[aria-label="Component"]');
      field.value = "${layout}";
      field.dispatchEvent(new Event("change", { bubbles: true }));
    })()`);
    await expect(app.locator(".preview .scene-" + layout.toLowerCase())).toBeVisible();
    expect(await shading()).toBe(original);
    if (layout === "Button") {
      await app.locator(".scene-button").click();
      await expect(app.locator(".scene-button")).toContainText("Pause animation");
    }
  }
  await app.locator(".gallery-link").click();
  await app.locator(".collection").click();
  await expect(app.locator(".gallery-grid .tile")).toHaveCount(gallery.length);
  await app.expectNoErrors({ advisories: true });
});

test("Glass Slider keeps drag, keyboard, ARIA and inspector values in sync", async () => {
  await openShader(gallery.findIndex(s => s.id === "glass-slider"));
  const slider = app.locator(".preview .glass-slider");
  const read = async value => {
    await expect(app.locator(".preview .gs-number")).toHaveText(String(value));
    await expect(app.locator(".value").first()).toHaveText(String(value));
    expect(await app.eval('document.querySelector(".preview [role=slider]").getAttribute("aria-valuenow")')).toBe(String(value));
  };
  await read(65);
  await expect(app.locator(".preview .gs-pips span")).toHaveCount(11);
  const box = await slider.boundingBox();
  const x = pct => Math.round(box.x + box.w * pct / 100);
  const y = Math.round(box.y + box.h / 2);
  await app.send("mouse", { kind: "down", x: x(25), y });
  await read(25);
  await expect(app.locator(".preview .gs-handle")).toHaveCount(0);
  await app.send("mouse", { kind: "move", x: x(55), y, held: true });
  await read(55);
  await expect(app.locator(".preview .gs-handle")).toHaveCount(1);
  await app.send("mouse", { kind: "move", x: x(110), y, held: true });
  await read(100);
  await app.send("mouse", { kind: "up", x: x(110), y });
  await expect(app.locator(".preview .dragging")).toHaveCount(0);
  for (const [key, expected] of [["Home", 0], ["ArrowLeft", 0], ["ArrowUp", 1], ["PageUp", 11],
    ["End", 100], ["ArrowRight", 100], ["PageDown", 90], ["ArrowDown", 89]]) {
    await app.press(key);
    await read(expected);
  }
  await app.locator(".disabled-option button").click();
  await slider.click({ real: true });
  await read(89);
  await app.locator(".disabled-option button").click();
  await slider.click({ real: true });
  await read(50);
  const label = app.locator(".slider-caption");
  await label.press("Ctrl+A");
  await label.type("Output volume");
  await expect(app.locator(".preview .gs-caption")).toHaveText("Output volume");
  await app.locator(".inspector-heading button").click();
  await read(65);
  await app.expectNoErrors({ advisories: true });
});

test("Glass Slider springs toward the value and stretches from the opposite edge", async () => {
  await openShader(gallery.findIndex(s => s.id === "glass-slider"));
  const reduced = await app.eval('matchMedia("(prefers-reduced-motion: reduce)").matches');
  const track = 'document.querySelector(".preview .glass-slider")';
  const { x, y, w, h } = await app.locator(".preview .glass-slider").boundingBox();
  const send = (kind, px) => app.send("mouse", { kind, x: Math.round(px), y: Math.round(y + h / 2), held: kind === "move" });

  // Sample the painted component on its own frame clock, independent of IPC latency.
  await app.eval(`(() => {
    const el = ${track};
    globalThis.fillWidths = [];
    function sample() {
      fillWidths.push(parseFloat(el.querySelector(".gs-fill")?.style.width ?? "0"));
      if (el.classList.contains("dragging") && fillWidths.length < 150) requestAnimationFrame(sample);
    }
    el.addEventListener("pointerdown", () => requestAnimationFrame(sample), { once: true });
  })()`);
  await send("down", x + w * 0.25);
  await expect(app.locator(".preview .gs-number")).toHaveText("25");
  await Bun.sleep(620);
  const widths = await app.eval("globalThis.fillWidths");
  expect(widths.at(-1)).toBe(25);
  if (!reduced) {
    expect(widths.some(n => n > 25 && n < 65)).toBe(true);
    expect(Math.min(...widths)).toBeLessThan(25);
  }
  for (const direction of [-1, 1]) {
    const end = direction < 0 ? x : x + w;
    await send("move", end + direction * 150);
    const [left, right, width, height] = await app.eval(`(() => {
      const box = ${track}.getBoundingClientRect();
      return [box.left, box.right, box.width, box.height];
    })()`);
    expect(direction < 0 ? right : left).toBeCloseTo(direction < 0 ? x + w : x, 2);
    if (reduced) expect(width).toBe(w);
    else {
      expect(width).toBeCloseTo(w + 44 * Math.tanh(150 / 88), 2);
      expect(height).toBeLessThan(h);
    }
  }
  await send("up", x + w + 150);
  await Bun.sleep(850);
  expect(await app.eval(track + ".style.transform")).toBe("none");
  await expect(app.locator(".preview .gs-number")).toHaveText("100");
  await app.expectNoErrors({ advisories: true });
});

test("Glass Slider snaps fractional ranges and adapts pips, labels and keyboard input", async () => {
  await openShader(gallery.findIndex(s => s.id === "glass-slider"));
  const slider = app.locator(".preview .glass-slider");
  const number = app.locator(".preview .gs-number");
  const pips = app.locator(".preview .gs-pips span");
  await editRange("Min", -1);
  await editRange("Max", 1);
  await expect(number).toHaveText("1.00");
  await editRange("Steps", 8);
  await app.locator(".stepped-option button").click();
  await editRange("Current value", "-0,44");
  await expect(number).toHaveText("-0.50");
  await expect(pips).toHaveCount(9);
  await slider.press("ArrowRight");
  await expect(number).toHaveText("-0.25");
  await slider.press("Home");
  await expect(number).toHaveText("-1.00");
  await slider.press("End");
  await expect(number).toHaveText("1.00");
  await selectChoice("Decimals", 4);
  await slider.click({ real: true });
  await expect(number).toHaveText("0.000");
  await editRange("Steps", 40);
  await slider.press("ArrowDown");
  await expect(number).toHaveText("-0.050");
  const attrs = await app.eval(`["min", "max", "now", "text"].map(k =>
    document.querySelector(".preview [role=slider]").getAttribute("aria-value" + k))`);
  expect(attrs).toEqual(["-1", "1", "-0.05", "-0.050"]);
  await expect(pips).toHaveCount(11);
  await app.locator(".block-option button").click();
  await expect(pips).toHaveCount(41);
  await app.locator(".showValue-option button").click();
  await expect(number).toBeHidden();
  await editRange("Min", 1);
  await slider.press("ArrowLeft");
  await expect(app.locator(".slider-controls .value").first()).toHaveText("1.000");
  await app.locator(".inspector-heading button").click();
  await expect(number).toHaveText("65");
  expect((await slider.boundingBox()).w).toBe(260);
  await expect(pips).toHaveCount(11);
  await app.expectNoErrors({ advisories: true });
});

test("Glass Slider exports two materials and a standalone Vue component", async () => {
  await openShader(gallery.findIndex(s => s.id === "glass-slider"));
  await editRange("Max", 1);
  await editRange("Steps", 4);
  await app.locator(".stepped-option button").click();
  await editRange("Current value", 0.73);
  await app.locator(".slider-caption").press("Ctrl+A");
  await app.locator(".slider-caption").type("Gain $& </script>");
  await selectChoice("Size", 2);
  await selectChoice("Theme", 1);
  await selectChoice("Corners", 4);
  const box = await app.locator(".preview .glass-slider").boundingBox();
  expect(box.w).toBe(320);
  expect(box.h).toBe(58);
  await app.eval('navigator.clipboard.writeText = async value => { globalThis.copied = value }');
  await app.locator(".primary").click();
  const css = await app.eval("globalThis.copied");
  expect(css).toContain("corner-shape: squircle");
  expect(css).toContain("--shading: glass-slider(22px, 22px, 1.7,");
  expect(css).toContain(".glass-slider .gs-fill");
  expect(css).not.toContain("grain-gradient");
  await app.locator(".vue-copy").click();
  await expect(app.locator(".vue-copy")).toContainText("Copied");
  const source = await app.eval("globalThis.copied");
  expect(source).toContain(css);
  expect(source).toContain('"defaultValue":0.75');
  expect(source).toContain('"stepped":true');
  expect(source).toContain('"label":"Gain $& \\u003c/script>"');
  const filename = "GlassSlider.vue";
  const { descriptor, errors } = parse(source, { filename });
  expect(errors).toHaveLength(0);
  const compiled = compileScript(descriptor, { id: "slider", inlineTemplate: true });
  expect(compiled.content).toContain("modelValue");
  const style = compileStyle({ filename, source: descriptor.styles[0].content, scoped: true, id: "slider" });
  expect(style.errors).toHaveLength(0);
  await app.expectNoErrors({ advisories: true });
});
