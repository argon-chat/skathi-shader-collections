<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, shallowRef } from "vue";
import { gallery, settingsFor, exportCss, type Preset, type GalleryItem } from "./gallery";
import starSource from "./shaders/star.slang?raw";
import pulsarSource from "./shaders/pulsar.slang?raw";
import type { GpuTimes } from "skathi:gpu";
import { layouts, scenes } from "./scenes";
import { useGesture } from "./useGesture";
import ShaderView from "./ShaderView.vue";
import Icon from "./Icon.vue";
import CopyButton from "./CopyButton.vue";
import Inspector from "./Inspector.vue";

const shader = shallowRef(gallery[0]);
const selected = shallowRef(shader.value.presets[0]);
const settings = ref(settingsFor(selected.value));
const paused = ref(matchMedia("(prefers-reduced-motion: reduce)").matches);
const expanded = ref(false);
const browsing = ref(true);
const components = gallery.filter(effect => effect.surface);
const componentsOnly = ref(false);
const demo = ref({ layout: layouts[0], scene: scenes[0].name });
const hasSelection = ref(false);
const hovered = shallowRef<Preset>();
const timing = shallowRef<GpuTimes>();
const { gesture, wave, grab, release, clearGesture } = useGesture();
const removedColors: string[] = [];

const gpuSources = { star: starSource, pulsar: pulsarSource };
const source = computed(() => shader.value.webgpu
  ? gpuSources[shader.value.id]
  : exportCss(shader.value, settings.value, paused.value));
const playing = computed(() => !paused.value && (settings.value.values.speed ?? 1) > 0);

function choose(effect: GalleryItem, preset: Preset) {
  if (shader.value !== effect) timing.value = undefined;
  shader.value = effect;
  selected.value = preset;
  settings.value = settingsFor(preset);
  clearGesture();
  hovered.value = undefined;
  removedColors.length = 0;
  hasSelection.value = true;
  browsing.value = false;
}

function resizePalette(delta: number) {
  const colors = settings.value.colors;
  if (delta < 0 && colors.length > 1) {
    const color = colors.pop();
    if (color) removedColors.push(color);
  } else if (delta > 0 && colors.length < shader.value.maxColors) {
    const palette = selected.value.settings.colors;
    colors.push(removedColors.pop() ?? palette[colors.length % palette.length]);
  }
}

function togglePlayback() {
  paused.value = playing.value;
  if (settings.value.values.speed === 0) settings.value.values.speed = 1;
}

function onKey(event: KeyboardEvent) {
  if (event.key === "Escape") {
    expanded.value = false;
    if (hasSelection.value) browsing.value = false;
  }
}

onMounted(() => window.addEventListener("keydown", onKey));
onUnmounted(() => window.removeEventListener("keydown", onKey));
</script>

<template>
  <div class="app">
    <header class="titlebar">
      <div class="titlebar-content">
        <svg class="brand-mark" viewBox="0 0 32 32" aria-hidden="true">
          <path fill="#9271fa" d="M1 22.5 16 15l15 7.5L16 30z" />
          <path fill="#111114" d="M1 18 16 10.5 31 18l-15 7.5z" />
          <path fill="#bb9eff" d="M1 16 16 8.5 31 16l-15 7.5z" />
          <path fill="#111114" d="M1 11.5 16 4l15 7.5L16 19z" />
          <path fill="#e1d5ff" d="M1 9.5 16 2l15 7.5L16 17z" />
        </svg>
        <span class="brand">Skathi</span>
        <div class="rule"></div>
        <button class="gallery-link" @click="browsing = true; expanded = false">
          <Icon name="grid" />Shader Gallery
        </button>
        <a class="docs" href="https://skathi.land/shaders/">
          <Icon name="book" />Shader docs<Icon class="arrow" name="external" />
        </a>
        <div class="rule docs-rule"></div>
      </div>
    </header>

    <main v-if="browsing" class="gallery">
      <div class="toolbar">
        <h1>{{ componentsOnly ? "Components" : "All shaders" }}
          <span class="count">{{ componentsOnly ? components.length : gallery.length }}</span>
        </h1>
        <button class="collection" :aria-pressed="componentsOnly" @click="componentsOnly = !componentsOnly">
          <Icon :name="componentsOnly ? 'grid' : 'components'" />
          {{ componentsOnly ? "All shaders" : "Components" }}
        </button>
        <div class="tools">
          <button v-if="hasSelection" class="quiet return" @click="browsing = false">
            <Icon name="back" />Back to editor
          </button>
          <button class="secondary playback" @click="paused = !paused">
            <Icon :name="paused ? 'play' : 'pause'" />{{ paused ? "Play all" : "Pause all" }}
          </button>
        </div>
      </div>
      <div class="gallery-grid">
        <button
          v-for="effect in componentsOnly ? components : gallery" :key="effect.id" class="art"
          :class="{ selected: hasSelection && effect === shader }" @click="choose(effect, effect.presets[0])"
        >
          <div class="tile">
            <ShaderView :shader="effect" :settings="effect.presets[0].settings" :paused="paused" />
          </div>
          <div class="caption">
            <h2>{{ effect.name }}</h2>
            <span>{{ effect.webgpu ? 'Skathi GPU · ' : '' }}{{ effect.presets.length }} presets</span>
          </div>
        </button>
      </div>
    </main>

    <main v-else class="workspace" :class="{ expanded }">
      <div class="studio">
        <div class="toolbar">
          <h1>{{ shader.name }}</h1>
          <a v-if="shader.reference" class="reference" :href="shader.reference" title="Open reference" aria-label="Open reference">
            <Icon name="external" />
          </a>
          <div class="tools">
            <span v-if="shader.webgpu && timing && playing" class="gpu-time"
              :title="timing.passes.map(p => p.label + ' ' + p.ms.toFixed(2) + ' ms').join('\n')"
            >GPU {{ timing.total.toFixed(2) }} ms</span>
            <button
              class="secondary square playback" :title="playing ? 'Pause' : 'Play'"
              :aria-label="playing ? 'Pause' : 'Play'" @click="togglePlayback"
            ><Icon :name="playing ? 'pause' : 'play'" /></button>
            <button
              class="secondary square expand" :title="expanded ? 'Exit preview (Esc)' : 'Expand preview'"
              :aria-label="expanded ? 'Exit preview' : 'Expand preview'" @click="expanded = !expanded"
            ><Icon :name="expanded ? 'collapse' : 'expand'" /></button>
            <CopyButton :text="source" :caption="shader.webgpu ? 'Copy Slang' : undefined" />
          </div>
        </div>
        <ShaderView
          :key="shader.id" class="preview" :class="shader.interaction"
          :shader="shader" :settings="settings" :paused="paused" :gesture="gesture"
          :demo="demo" @toggle="togglePlayback" @timing="timing = $event"
          @click="shader.interaction === 'wave' && wave($event)"
          @pointerdown="shader.interaction === 'drag' && grab($event, settings.values.scale)"
          @pointerup="release" @pointercancel="clearGesture"
        />
        <section v-if="!expanded" class="presets">
          <div class="presets-heading">
            <h2>Presets</h2>
            <button class="quiet browse" @click="browsing = true"><Icon name="grid" />View gallery</button>
          </div>
          <div class="strip">
            <button
              v-for="preset in shader.presets" :key="preset.name" class="art"
              :class="{ selected: preset === selected }" :aria-pressed="preset === selected"
              @mouseenter="hovered = preset" @mouseleave="hovered = undefined"
              @click="choose(shader, preset)"
            >
              <div class="tile">
                <ShaderView :shader="shader" :settings="preset.settings" :paused="paused || hovered !== preset" />
              </div>
              <span>{{ preset.name }}</span>
            </button>
          </div>
        </section>
      </div>
      <Inspector
        v-if="!expanded" :key="shader.id" :shader="shader" :settings="settings" :demo="demo" :paused="paused"
        @reset="choose(shader, selected)" @resize-palette="resizePalette"
      />
    </main>
  </div>
</template>

<style>
html {
  line-metrics: snapped;
  font-dilation: luminance;
  --line: #2b2b30;
  --accent: #c4afff;
  --mono: "Cascadia Mono", Consolas, monospace;
}
.app {
  display: flex;
  flex-direction: column;
  height: 100%;
  background: #0e0e11;
  color: #f5f4f8;
  font-family: "Segoe UI", system-ui, sans-serif;
}
h1, h2 {
  margin: 0;
  color: #f5f4f8;
  font-weight: 600;
}
h1 {
  font-size: 28px;
  line-height: 36px;
  letter-spacing: -0.75px;
}
h2 {
  font-size: 16px;
  line-height: 22px;
  letter-spacing: -0.2px;
}
button, a {
  display: flex;
  user-select: none;
  align-items: center;
  justify-content: center;
  padding: 0;
  border: none;
  background: transparent;
  color: #f1f0f5;
  font-size: 13px;
  font-weight: 500;
  cursor: pointer;
  transition: color 120ms ease, background-color 120ms ease;
}
button:focus-visible, a:focus-visible {
  outline: 2px solid var(--accent);
  outline-offset: 2px;
}
.titlebar {
  background: #111114;
  border-bottom: 1px solid var(--line);
  flex-shrink: 0;
}
.titlebar-content {
  app-region: drag;
  display: flex;
  align-items: center;
  height: env(titlebar-area-height, 54px);
  width: env(titlebar-area-width, 100%);
  padding-left: 26px;
}
.brand-mark {
  width: 28px;
  height: 28px;
  margin-right: 10px;
}
.brand {
  font-size: 19px;
  font-weight: 600;
  letter-spacing: -0.6px;
}
.rule {
  width: 1px;
  height: 18px;
  background: #35353a;
  margin: 0 17px;
}
.gallery-link, .docs {
  app-region: no-drag;
  color: #b6b5c1;
}
.gallery-link {
  font-size: 14px;
  gap: 8px;
}
.docs {
  margin-left: auto;
  gap: 8px;
}
.docs .arrow {
  width: 12px;
  height: 12px;
}
.docs-rule { margin-right: 6px; }
.workspace {
  flex: 1;
  min-height: 0;
  display: flex;
}
.studio, .gallery {
  display: flex;
  flex-direction: column;
  flex: 1;
  min-width: 0;
  padding: 0 28px 26px;
}
.toolbar, .tools, .presets-heading, .strip {
  display: flex;
  align-items: center;
}
.toolbar {
  flex-shrink: 0;
  height: 86px;
}
.reference {
  width: 29px;
  height: 32px;
  margin: 3px 0 0 5px;
  color: #9c9ba9;
}
.reference .icon {
  width: 18px;
  height: 18px;
}
.tools {
  margin-left: auto;
  gap: 9px;
}
.gpu-time { font: 12px var(--mono); color: #9999a6; margin-right: 5px; }
@media (max-width: 860px) { .gpu-time { display: none; } }
.secondary, .primary {
  gap: 9px;
  height: 36px;
  border-radius: 8px;
  padding: 0 15px;
}
.secondary {
  background: #1c1c21;
  border: 1px solid #323238;
  color: #dedde5;
}
.secondary:hover {
  background: #2b2b31;
  color: #ffffff;
}
.square {
  width: 36px;
  padding: 0;
}
.expand .icon {
  width: 19px;
  height: 19px;
}
.primary {
  min-width: 113px;
  margin-left: 3px;
  background: var(--accent);
  color: #211535;
  font-weight: 600;
}
.primary:hover { background: #d7c6ff; }
.primary:active { background: #af91f8; }
.preview {
  flex: 1;
  min-height: 0;
  user-select: none;
  background: #000000;
  border-radius: 14px;
}
.preview.wave { cursor: crosshair; }
.preview.drag { cursor: grab; }
.preview.drag:active { cursor: grabbing; }
.presets {
  flex-shrink: 0;
  padding-top: 21px;
}
.presets-heading {
  justify-content: space-between;
  margin-bottom: 14px;
}
.quiet {
  gap: 7px;
  color: #acabb7;
  height: 25px;
}
.quiet .icon {
  width: 15px;
  height: 15px;
}
.quiet:hover, .docs:hover, .reference:hover, .gallery-link:hover {
  color: #ffffff;
}
.strip {
  gap: 14px;
}
.art {
  flex: 1;
  min-width: 0;
  flex-direction: column;
  gap: 10px;
  color: #aaa9b6;
  border-radius: 9px;
}
.art:hover { color: white; }
.tile {
  width: 100%;
  aspect-ratio: 1.65;
  background: #000000;
  border-radius: 8px;
  outline: 1px solid #ffffff0f;
  outline-offset: 1px;
}
.tile > div {
  width: 100%;
  height: 100%;
  border-radius: inherit;
}
.art:hover .tile { outline-color: #918ca3; }
.art.selected .tile {
  outline: 2px solid var(--accent);
  outline-offset: 3px;
}
.art.selected { color: var(--accent); }
.strip .tile { max-height: 106px; }
.gallery {
  min-height: 0;
  overflow-y: auto;
  scrollbar-width: thin;
}
.gallery .toolbar {
  position: sticky;
  top: 0;
  z-index: 1;
  margin: 0 -6px;
  padding: 0 6px;
  background-color: #0e0e11;
}
.collection {
  margin-left: 18px;
  height: 32px;
  padding: 0 12px;
  gap: 7px;
  border-radius: 16px;
  color: #cebcff;
  background-color: #241e35;
}
.collection:hover { background-color: #352c4d; }
.return { margin-right: 12px; }
.count { color: #898795; font-weight: 400; }
.gallery-grid {
  display: grid;
  flex-shrink: 0;
  padding-top: 6px;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 28px 22px;
}
.gallery-grid .art {
  gap: 14px;
  min-height: 0;
}
.gallery-grid .tile {
  aspect-ratio: 1.78;
  border-radius: 12px;
}
.caption {
  display: flex;
  align-items: center;
  justify-content: space-between;
  width: 100%;
}
@media (max-width: 1100px) {
  .studio, .gallery { padding: 0 20px 20px; }
  .strip { gap: 11px; }
  .gallery-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
@media (max-height: 700px) {
  .toolbar { height: 64px; }
  .presets { padding-top: 13px; }
  .strip .tile { max-height: 64px; }
  .studio { padding-bottom: 16px; }
}
@media (max-width: 840px) {
  .workspace {
    flex-direction: column;
    overflow-y: auto;
    scrollbar-width: thin;
  }
  .studio { flex: 0 0 auto; }
  .preview { flex: 0 0 auto; aspect-ratio: 1.7; }
  .expanded .studio, .expanded .preview { flex: 1; }
  .toolbar { height: 72px; }
  h1 { font-size: 22px; }
  .titlebar-content { padding-left: 18px; }
}
@media (max-width: 630px) {
  .docs, .docs-rule { display: none; }
  .gallery .toolbar { height: auto; min-height: 72px; flex-wrap: wrap; padding: 10px 6px; row-gap: 8px; }
  .collection { margin-left: 10px; padding: 0 9px; }
  .gallery-grid { grid-template-columns: 1fr; }
  .strip { flex-wrap: wrap; gap: 14px 12px; }
  .strip .art { flex: 0 0 22%; }
  .tools { gap: 5px; }
  .primary { min-width: 98px; padding: 0 10px; }
  .reference { margin-left: 0; width: 22px; }
}
</style>
