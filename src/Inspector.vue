<script setup lang="ts">
import { exportCss, type Settings, type GalleryItem, type Slider } from "./gallery";
import gpuPlayer from "./shaders/gpu-player.ts?raw";
import starPlayer from "./shaders/star-player.ts?raw";
import pulsarPlayer from "./shaders/pulsar-player.ts?raw";
import { layouts, scenes, type Demo } from "./scenes";
import Icon from "./Icon.vue";
import ColorField from "./ColorField.vue";
import CopyButton from "./CopyButton.vue";
import SliderControls from "./SliderControls.vue";
import GaugeControls from "./GaugeControls.vue";
import { gaugeProps } from "./shaders/progress-gauge";
import gaugeSource from "./components/ProgressGauge.vue?raw";
import { sliderProps } from "./shaders/glass-slider";
import sliderSource from "./components/GlassSlider.vue?raw";

const props = defineProps<{ shader: GalleryItem; settings: Settings; demo: Demo; paused: boolean }>();
defineEmits<{ reset: []; resizePalette: [delta: number] }>();

function exportSlider() {
  if (props.shader.webgpu) return "";
  const defaults = { ...sliderProps(props.settings), defaultValue: props.settings.values.value };
  // Keep the rest width and enabled material available when a parent toggles the props.
  const base = { ...props.settings, disabled: false, block: false };
  const css = exportCss(props.shader, base, false);
  const unlit = props.shader.shading({ ...base, disabled: true }, false);
  // Keep labels containing closing tags or replacement patterns literal in the SFC.
  const json = JSON.stringify(defaults).replaceAll("<", "\\u003c");
  return sliderSource
    .replace(/\/\* slider defaults \*\/\s*\{[^}]*\}/, () => json)
    .replace("</style>", () => `\n${css}\n.glass-slider.no-glow { --shading: ${unlit}; }\n</style>`);
}

function exportGauge() {
  const values = JSON.stringify(gaugeProps(props.settings)).replaceAll("<", "\\u003c");
  return gaugeSource.replace(/export const gaugeDefaults = \{[^}]+\} as const;/,
    () => `export const gaugeDefaults = ${values} as const;`);
}

const players = { star: starPlayer, pulsar: pulsarPlayer };
function exportPlayer() {
  if (!props.shader.webgpu) return "";
  const { id, name } = props.shader;
  // Inline the shared renderer so the export still needs just the two copied files.
  const source = players[id].replace(/^import .* from "\.\/gpu-player";$/m, () => gpuPlayer.trimEnd());
  const parameters = props.shader.webgpu(props.settings);
  const rate = props.paused ? 0 : props.settings.values.speed;
  return `${source}
export async function mount${name}(canvas: HTMLCanvasElement) {
  const ${id} = await ${id}Player(canvas);
  ${id}.update(${JSON.stringify(parameters)}, matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : ${rate});
  return ${id};
}`;
}

function formatted(value: number, slider: Slider) {
  return value.toFixed(slider.step === 1 ? 0 : 2);
}

function commit(event: Event, slider: Slider, settings: Settings) {
  const field = event.target;
  if (!(field instanceof HTMLInputElement)) return;
  const value = Number(field.value.trim().replace(",", "."));
  if (field.value.trim() && Number.isFinite(value)) {
    const clamped = Math.max(slider.min, Math.min(slider.max, value));
    settings.values[slider.key] = Number(formatted(clamped, slider));
  }
  field.value = formatted(settings.values[slider.key], slider);
}
</script>

<template>
  <aside class="inspector">
    <div class="inspector-heading">
      <h2><Icon name="sliders" />Parameters</h2>
      <button class="quiet" title="Reset to the selected preset" @click="$emit('reset')">
        <Icon name="reset" />Reset
      </button>
    </div>
    <div class="inspector-body">
      <section v-if="settings.text !== undefined" class="group">
        <div class="group-heading"><h3>Logo text</h3></div>
        <input v-model="settings.text" class="logo-input" aria-label="Logo text" maxlength="24" type="text" />
      </section>
      <section v-if="shader.surface" class="group">
        <div class="group-heading"><h3>Preview</h3></div>
        <div v-if="shader.slider" class="control-row shape-row">
          <span class="control-label">Label</span>
          <input class="logo-input slider-caption" aria-label="Label" v-model="settings.label" maxlength="24" type="text" />
        </div>
        <div v-else-if="!settings.gauge" class="control-row shape-row">
          <span class="control-label">Component</span>
          <div class="shape-field">
            <select v-model="demo.layout" aria-label="Component">
              <option v-for="layout in layouts" :key="layout" :value="layout">{{ layout }}</option>
            </select>
            <Icon name="down" />
          </div>
        </div>
        <div class="control-row">
          <span class="control-label">Backdrop</span>
          <div class="shape-field">
            <select v-model="demo.scene" aria-label="Backdrop">
              <option v-for="scene in scenes" :key="scene.name" :value="scene.name">{{ scene.name }}</option>
            </select>
            <Icon name="down" />
          </div>
        </div>
      </section>
      <SliderControls v-if="shader.slider" :settings="settings" />
      <GaugeControls v-if="settings.gauge" :settings="settings" />
      <section v-if="shader.maxColors" class="group">
        <div class="group-heading">
          <h3>Palette</h3>
          <div class="stepper">
            <button
              :disabled="settings.colors.length <= 1" aria-label="Remove color" title="Remove color"
              @click="$emit('resizePalette', -1)"
            ><Icon name="minus" /></button>
            <span>{{ settings.colors.length }}</span>
            <button
              :disabled="settings.colors.length >= shader.maxColors" aria-label="Add color" title="Add color"
              @click="$emit('resizePalette', 1)"
            ><Icon name="plus" /></button>
          </div>
        </div>
        <div class="color-grid">
          <ColorField
            v-for="(_, i) in settings.colors" :key="i"
            v-model="settings.colors[i]" :label="'Color ' + (i + 1)"
          />
        </div>
        <div class="color-grid background-row">
          <span>Background</span>
          <ColorField v-model="settings.background" label="Background" />
        </div>
      </section>
      <section v-for="(group, index) in shader.groups" :key="group.name" class="group">
        <div class="group-heading">
          <h3>{{ group.name }}</h3>
          <span v-if="shader.id === 'pulsar' && group.name === 'Magnetosphere' && settings.values.field > 0"
            class="field-legend" aria-label="Magnetic field lines">
            <span>Closed</span><span>Open</span>
          </span>
        </div>
        <div v-if="group.tint" class="color-grid">
          <span>Tint</span>
          <ColorField v-model="settings.background" label="Tint" />
        </div>
        <div v-if="index === 0 && shader.shapes.length" class="control-row shape-row">
          <span class="control-label">{{ shader.shapeLabel }}</span>
          <div class="shape-field">
            <select v-model="settings.shape" :aria-label="shader.shapeLabel">
              <option v-for="shape in shader.shapes" :key="shape" :value="shape">{{ shape }}</option>
            </select>
            <Icon name="down" />
          </div>
        </div>
        <div v-for="choice in group.choices" :key="choice.key" class="control-row shape-row">
          <span class="control-label">{{ choice.label }}</span>
          <div class="shape-field">
            <select v-model.number="settings.values[choice.key]" :aria-label="choice.label" @change="choice.apply?.(settings)">
              <option v-for="(name, i) in choice.options" :key="name" :value="i">{{ name }}</option>
            </select>
            <Icon name="down" />
          </div>
        </div>
        <div v-for="slider in group.sliders" :key="slider.key" class="control-row">
          <span class="control-label">{{ slider.label }}</span>
          <input
            v-model.number="settings.values[slider.key]" class="slider" type="range"
            :min="slider.min" :max="slider.max" :step="slider.step" :aria-label="slider.label"
            :style="{ '--fill': ((settings.values[slider.key] - slider.min) / (slider.max - slider.min)) * 100 + '%' }"
          />
          <input
            type="text" class="value" :aria-label="slider.label + ' value'"
            :value="formatted(settings.values[slider.key], slider)"
            @blur="commit($event, slider, settings)" @keydown.enter="commit($event, slider, settings)"
          />
        </div>
      </section>
    </div>
    <a v-if="shader.credit" class="credit" :href="shader.credit.url">
      {{ shader.credit.label }}<Icon name="external" />
    </a>
    <div v-if="shader.slider" class="source-row">
      <span>GlassSlider.vue</span>
      <CopyButton :component="exportSlider" />
    </div>
    <div v-if="settings.gauge" class="source-row">
      <span>ProgressGauge.vue</span>
      <CopyButton :component="exportGauge" />
    </div>
    <div v-if="shader.webgpu" class="source-row">
      <span>{{ shader.id }}-player.ts</span>
      <CopyButton :component="exportPlayer" caption="Copy TS" />
    </div>
    <div v-else class="source-row">
      <span>{{ shader.id }}.slang</span>
      <CopyButton :file="shader.id + '.slang'" />
    </div>
  </aside>
</template>

<style>
.inspector {
  width: 332px;
  flex-shrink: 0;
  display: flex;
  flex-direction: column;
  background: #151518;
  border-left: 1px solid var(--line);
  color: #d7d6de;
  font-size: 13px;
}
.inspector-body {
  flex: 1;
  min-height: 0;
  padding: 0 23px;
  overflow-y: auto;
  scrollbar-width: thin;
  scrollbar-color: #505056 transparent;
}
.inspector-heading, .source-row { margin: 0 23px; }
.inspector-heading, .group-heading, .source-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-shrink: 0;
}
.inspector-heading {
  height: 74px;
  border-bottom: 1px solid var(--line);
}
.inspector-heading h2 {
  display: flex;
  align-items: center;
  gap: 10px;
}
.inspector-heading h2 .icon {
  width: 18px;
  height: 18px;
}
.group {
  flex-shrink: 0;
  padding: 16px 0;
  border-bottom: 1px solid var(--line);
}
.group:last-child { border-bottom: none; }
.group-heading {
  margin-bottom: 10px;
}
.group-heading h3 {
  margin: 0;
  font-weight: 600;
  font-size: 11px;
  line-height: 16px;
  color: #9898a5;
  text-transform: uppercase;
  letter-spacing: 1.4px;
}
.field-legend {
  display: flex;
  gap: 12px;
  color: #87c4ff;
  font-size: 12px;
}
.field-legend span:last-child { color: #ffc474; }
.stepper {
  display: flex;
  align-items: center;
  height: 28px;
  border: 1px solid #323238;
  border-radius: 6px;
  background: #232327;
}
.stepper button {
  width: 28px;
  height: 26px;
  border-radius: 5px;
  color: #c8c8d0;
}
.stepper button:hover {
  background: #38383e;
}
.stepper button:disabled {
  opacity: 0.3;
  background: transparent;
  cursor: default;
}
.stepper span {
  width: 24px;
  text-align: center;
  font-size: 13px;
  font-family: var(--mono);
}
.color-grid {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
  gap: 9px;
  align-items: center;
}
.background-row {
  margin-top: 12px;
}
.control-row {
  display: flex;
  align-items: center;
  gap: 12px;
  height: 36px;
}
.control-label { width: 76px; }
.shape-row {
  margin-bottom: 5px;
}
.shape-field {
  position: relative;
  flex: 1;
}
.shape-field select {
  width: 100%;
  height: 33px;
  border-radius: 7px;
  border: 1px solid #34343b;
  background: #242428;
  color: #ecebf0;
  padding: 0 12px;
  font-size: 13px;
  appearance: none;
  cursor: pointer;
}
.shape-field .icon {
  position: absolute;
  right: 10px;
  top: 9px;
  color: #c5c4ca;
}
.slider {
  flex: 1;
  min-width: 0;
  height: 24px;
  appearance: none;
  cursor: pointer;
}
.slider::-webkit-slider-runnable-track {
  height: 3px;
  border-radius: 2px;
  background: linear-gradient(90deg, #baa1ff var(--fill), #44444d var(--fill));
}
.slider::-webkit-slider-thumb {
  background: #d6c6ff;
  width: 12px;
  height: 12px;
  border-radius: 6px;
}
.slider:hover::-webkit-slider-thumb {
  background: #ffffff;
}
.value {
  width: 53px;
  height: 27px;
  background: #252529;
  color: #e3e3eb;
  text-align: center;
  border: 1px solid #303036;
  border-radius: 6px;
  font-family: var(--mono);
  font-size: 12px;
  padding: 0;
}
.logo-input {
  width: 100%;
  height: 34px;
  padding: 0 10px;
  border: 1px solid #34343b;
  border-radius: 6px;
  background: #232327;
  color: #f5f4f8;
}
.slider-caption { flex: 1; min-width: 0; width: 0; }
.value:focus, .shape-field select:focus-visible, .logo-input:focus {
  border-color: #b6a0fa;
}
.credit {
  flex-shrink: 0;
  gap: 6px;
  height: 32px;
  font-size: 12px;
  color: #b6b5c1;
  border-top: 1px solid var(--line);
}
.credit:hover { color: #fff; }
.credit .icon { width: 12px; height: 12px; }
.source-row {
  min-height: 58px;
  border-top: 1px solid var(--line);
  margin-top: auto;
  font-family: var(--mono);
  font-size: 12px;
  color: #95959f;
}
.file-copy, .vue-copy {
  gap: 6px;
  color: #c9b6ff;
  font-family: system-ui, sans-serif;
}
.file-copy:hover, .vue-copy:hover {
  color: #ffffff;
}
.file-copy .icon, .vue-copy .icon {
  width: 14px;
  height: 14px;
}
@media (max-height: 837px) {
  .inspector-heading { height: 57px; }
  .group { padding: 12px 0; }
  .group-heading { margin-bottom: 8px; }
  .control-row { height: 33px; }
  .source-row { min-height: 48px; }
}
@media (max-width: 1020px) {
  .inspector { width: 305px; }
  .inspector-body { padding: 0 16px; }
  .inspector-heading, .source-row { margin: 0 16px; }
}
@media (max-width: 840px) {
  .inspector { width: 100%; border: 0; }
  .inspector-body { overflow-y: visible; flex: 0 0 auto; padding: 0 20px; }
  .inspector-heading, .source-row { margin: 0 20px; }
}
</style>
