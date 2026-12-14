<script lang="ts">
interface SliderScale {
  min?: number;
  max?: number;
  steps?: number;
  stepped?: boolean;
  decimals?: number;
}

// Keep the inspector and the standalone component on the same numeric scale.
export function sliderRange({ min = 0, max = 100, steps = 10, stepped, decimals = -1 }: SliderScale) {
  max = Math.max(min, max);
  steps = Math.max(2, Math.min(40, Math.round(steps)));
  const span = max - min;
  const step = span / (stepped ? steps : 100);
  // Keep quarters and fractional endpoints exact. Bound repeating fractions.
  let digits = Math.min(6, Math.max(0, Math.round(decimals)));
  while (decimals < 0 && digits < 6 && [min, max, step].some(n => Math.abs(n - Number(n.toFixed(digits))) > 1e-10)) {
    digits++;
  }

  function normalize(n: number) {
    if (!span || n <= min || !Number.isFinite(n)) return min;
    if (n >= max) return max;
    if (!stepped) return n;
    const index = Math.round((n - min) / step + 1e-10);
    if (index === 0) return min;
    return index === steps ? max : Number((min + index * step).toPrecision(14));
  }

  const percent = (n: number) => span ? (normalize(n) - min) * 100 / span : 0;
  const format = (n: number) => normalize(n).toFixed(digits).replace(/^-0(?=\.0+$|$)/, "0");
  return { min, max, span, step, steps, normalize, percent, format };
}
</script>

<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from "vue";

// Requires shaders/glass-slider.slang. Bind a number with v-model or set default-value.
const model = defineModel<number>();
const emit = defineEmits<{ input: [value: number]; change: [value: number] }>();
const props = withDefaults(defineProps<SliderScale & {
  label?: string;
  name?: string;
  defaultValue?: number;
  showValue?: boolean;
  dots?: boolean;
  glow?: boolean;
  block?: boolean;
  disabled?: boolean;
  thumbnail?: boolean;
  fillStyle?: Record<string, string>;
}>(), /* slider defaults */ { label: "Volume", defaultValue: 50, showValue: true, dots: true, glow: true });

const range = computed(() => sliderRange(props));
const value = computed(() => range.value.normalize(model.value ?? props.defaultValue));
const target = computed(() => range.value.percent(value.value));
const progress = ref(target.value);
const displayValue = computed(() => range.value.format(value.value));
const initialValue = value.value;

watch([model, range], () => {
  if (model.value !== undefined && model.value !== value.value) model.value = value.value;
}, { immediate: true });

function commit(n: number) {
  const next = range.value.normalize(n);
  if (next === value.value) return;
  model.value = next;
  emit("input", next);
  emit("change", next);
}

const track = ref<HTMLElement>();
const row = ref<HTMLElement>();
const caption = ref<HTMLElement>();
const number = ref<HTMLElement>();
const sizes = ref({ width: 0, inset: 0, label: 0, value: 0 });
const dragging = ref(false);
const overflow = ref(0);
const anchorRight = ref(false);
const motion = matchMedia("(prefers-reduced-motion: reduce)");
let pointer: { id: number; left: number; width: number } | undefined;
let observer: ResizeObserver | undefined;
let form: HTMLFormElement | null = null;

const edge = computed(() => sizes.value.width * progress.value / 100);
const showHandle = computed(() => {
  const s = sizes.value;
  return edge.value > s.inset + s.label + 20 && edge.value < s.width - s.inset - s.value - 20;
});

const segments = computed(() => {
  const { width, inset } = sizes.value;
  const { steps } = range.value;
  const limit = Math.max(1, Math.floor((width - 2 * inset) / 15));
  if (steps <= limit) return steps;
  for (let n = limit; n >= 2; n--) if (steps % n === 0) return n;
  return [20, 16, 12, 10, 8, 6, 5, 4, 3, 2].find(n => n <= limit) ?? 1;
});

function measure() {
  if (!track.value || !row.value || !caption.value || !number.value) return;
  const width = track.value.clientWidth;
  sizes.value = {
    width, inset: (width - row.value.clientWidth) / 2,
    label: caption.value.offsetWidth, value: number.value.offsetWidth,
  };
}

function reset(event: Event) {
  queueMicrotask(() => {
    if (!event.defaultPrevented && track.value) model.value = range.value.normalize(initialValue);
  });
}

onMounted(() => {
  observer = new ResizeObserver(measure);
  for (const el of [track.value, row.value, caption.value, number.value]) {
    if (el) observer.observe(el);
  }
  measure();
  if (props.thumbnail) return;
  form = track.value?.closest("form") ?? null;
  form?.addEventListener("reset", reset);
  motion.addEventListener("change", settle);
});
onBeforeUnmount(() => {
  stop();
  cancelAnimationFrame(frame);
  observer?.disconnect();
  form?.removeEventListener("reset", reset);
  motion.removeEventListener("change", settle);
});

// Fade each pip out at the measured text bounds and the moving fill edge.
function pip(i: number) {
  const { width, inset, label, value } = sizes.value;
  const x = inset + (width - 2 * inset) * i / segments.value;
  const gap = Math.min(x - Math.max(edge.value, inset + label + 6), width - inset - value - x);
  return { left: i * 100 / segments.value + "%", opacity: Math.min(1, Math.max(0, gap / 12)) };
}

// Integrate the fill at 60 Hz so the bounce has the same timing on fast displays.
// The unclipped position keeps its momentum when it crosses either endpoint.
const maxOverflow = 44;
const tick = 1000 / 60;
let position = target.value;
let velocity = 0;
let frame = 0;
let lastTick = 0;
let release: { distance: number; time: number } | undefined;

function settle() {
  cancelAnimationFrame(frame);
  frame = 0;
  velocity = 0;
  overflow.value = 0;
  release = undefined;
  position = target.value;
  progress.value = position;
}

function animate(now: number) {
  frame = 0;
  lastTick = Math.max(lastTick, now - 40 * tick);
  while (now - lastTick >= tick) {
    lastTick += tick;
    const diff = target.value - position;
    velocity = velocity * 0.6 + diff * 0.16;
    position += velocity;
    if (Math.abs(diff) < 0.04 && Math.abs(velocity) < 0.04) {
      position = target.value;
      velocity = 0;
      lastTick = now;
      break;
    }
  }
  // Interpolate the partial step on displays faster than 60 Hz.
  const fraction = Math.max(0, now - lastTick) / tick;
  const nextVelocity = velocity * 0.6 + (target.value - position) * 0.16;
  progress.value = Math.max(0, Math.min(100, position + nextVelocity * fraction));
  if (release) {
    // Damped spring with stiffness 210 and damping 22, released at rest.
    const t = Math.max(0, now - release.time) / 1000;
    const w = Math.sqrt(210 - 11 * 11);
    const amplitude = release.distance * Math.exp(-11 * t);
    overflow.value = amplitude * (Math.cos(w * t) + 11 / w * Math.sin(w * t));
    if (amplitude < 0.01) {
      release = undefined;
      overflow.value = 0;
    }
  }
  if (release || velocity || position !== target.value) frame = requestAnimationFrame(animate);
}

function wake() {
  if (motion.matches || props.thumbnail || props.disabled) return settle();
  if (frame) return;
  lastTick = performance.now();
  frame = requestAnimationFrame(animate);
}
watch(target, wake);

const transform = computed(() => {
  const width = sizes.value.width;
  if (!width || !overflow.value) return "none";
  const x = 1 + overflow.value / width;
  const y = 1 - 0.18 * overflow.value / maxOverflow;
  return "scale(" + x + ", " + y + ")";
});

function move(event: PointerEvent) {
  if (!pointer || event.pointerId !== pointer.id) return;
  const x = event.clientX - pointer.left;
  const distance = Math.max(0, -x, x - pointer.width);
  anchorRight.value = x < 0;
  overflow.value = motion.matches ? 0 : maxOverflow * Math.tanh(distance / (2 * maxOverflow));
  const { min, max, span } = range.value;
  commit(x <= 0 ? min : x >= pointer.width ? max : min + span * x / pointer.width);
}

function start(event: PointerEvent) {
  const el = track.value;
  if (!el || props.disabled || props.thumbnail || pointer || event.button !== 0) return;
  const width = el.clientWidth;
  if (width <= 0) return;
  // The opposite edge stays fixed, even when re-grabbing during spring-back.
  const box = el.getBoundingClientRect();
  const left = anchorRight.value ? box.right - width : box.left;
  release = undefined;
  el.focus();
  el.setPointerCapture(event.pointerId);
  pointer = { id: event.pointerId, left, width };
  dragging.value = true;
  move(event);
}

function stop(event?: PointerEvent) {
  if (!pointer || (event && pointer.id !== event.pointerId)) return;
  const id = pointer.id;
  pointer = undefined;
  dragging.value = false;
  if (overflow.value > 0) {
    release = { distance: overflow.value, time: performance.now() };
    wake();
  }
  if (track.value?.hasPointerCapture(id)) track.value.releasePointerCapture(id);
}
watch(() => props.disabled, disabled => {
  if (disabled) {
    stop();
    settle();
  }
});

function keydown(event: KeyboardEvent) {
  if (props.disabled || props.thumbnail || dragging.value) return;
  const { min, max, step } = range.value;
  let delta = 0;
  switch (event.key) {
    case "ArrowRight": case "ArrowUp": delta = event.shiftKey ? 10 : 1; break;
    case "ArrowLeft": case "ArrowDown": delta = event.shiftKey ? -10 : -1; break;
    case "PageUp": delta = 10; break;
    case "PageDown": delta = -10; break;
    case "Home": case "End": break;
    default: return;
  }
  event.preventDefault();
  commit(delta ? Number((value.value + step * delta).toPrecision(14)) : event.key === "Home" ? min : max);
}
</script>

<template>
  <div
    ref="track" class="glass-slider" :class="{ dragging, disabled, thumbnail, block, 'no-glow': disabled || !glow }"
    :role="thumbnail ? undefined : 'slider'" :tabindex="thumbnail ? undefined : disabled ? -1 : 0"
    :aria-hidden="thumbnail" :aria-disabled="disabled" :aria-label="label.trim() || 'Volume'"
    :aria-valuemin="range.min" :aria-valuemax="range.max" :aria-valuenow="value" :aria-valuetext="displayValue"
    :style="{ transform, transformOrigin: anchorRight ? 'right center' : 'left center' }"
    @pointerdown="start" @pointermove="move" @pointerup="move($event); stop($event)"
    @pointercancel="stop" @lostpointercapture="stop" @keydown="keydown"
  >
    <div v-if="progress > 0" class="gs-fill"
      :style="[fillStyle, { width: progress + '%', opacity: Math.min(1, progress / 2) }]"></div>
    <div v-if="dots" class="gs-pips" aria-hidden="true">
      <span v-for="i in segments + 1" :key="i" :style="pip(i - 1)"></span>
    </div>
    <span v-if="showHandle" class="gs-handle" :style="{ left: progress + '%' }"></span>
    <div ref="row" class="gs-row">
      <span v-show="label" ref="caption" class="gs-caption">{{ label }}</span>
      <span v-show="showValue" ref="number" class="gs-number" :class="{ maximum: value === range.max }">{{ displayValue }}</span>
    </div>
    <input v-if="name && !thumbnail" type="range" style="display: none" :name="name" :disabled="disabled"
      :min="range.min" :max="range.max" step="any" :value="value" />
  </div>
</template>

<style scoped>
.glass-slider {
  --shading: glass-slider(14px, 14px, 1.4, #ffffff, 0.06, 0.14, 0.9);
  --gs-pad: 16px;
  --gs-dots: 0.4;
  position: relative;
  flex-shrink: 0;
  width: 260px;
  height: 48px;
  max-width: 100%;
  overflow: hidden;
  border-radius: 999px;
  color: #ededed;
  font-size: 14px;
  font-weight: 500;
  user-select: none;
  touch-action: none;
  cursor: grab;
}
.glass-slider.block { width: 100%; }
.glass-slider:focus-visible { outline: 2px solid currentColor; outline-offset: 3px; }
.glass-slider.dragging { cursor: grabbing; }
.glass-slider.disabled { opacity: 0.45; cursor: not-allowed; }
.glass-slider.no-glow { --shading: glass-slider(14px, 14px, 1.4, #ffffff, 0.06, 0.14, 0); }
.glass-slider.thumbnail, .glass-slider > * { pointer-events: none; }
.gs-fill {
  --shading: glass-slider(10px, 10px, 1.3, #ffffff, 0.14, 0.16, 0, 2);
  position: absolute;
  inset: 0 auto 0 0;
  border-radius: inherit;
  corner-shape: inherit;
}
.gs-row, .gs-pips { position: absolute; inset: 0 var(--gs-pad); }
.gs-row { display: flex; align-items: center; gap: 10px; }
.gs-caption { min-width: 0; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.gs-number {
  margin-left: auto;
  flex-shrink: 0;
  font-weight: 600;
  font-variant-numeric: tabular-nums;
  transition: transform 260ms cubic-bezier(0.34, 1.56, 0.64, 1);
}
.gs-number.maximum { transform: translateX(-10px); }
.gs-pips { opacity: var(--gs-dots); }
.gs-pips span, .gs-handle {
  position: absolute;
  top: 50%;
  width: 3px;
  height: 3px;
  border-radius: 99px;
  background-color: currentColor;
  transform: translate(-50%, -50%);
}
.gs-handle {
  width: 2px;
  height: 1.3em;
  transform: translate(-16px, -50%);
  opacity: 0;
  transition: opacity 160ms ease;
}
.glass-slider:hover .gs-handle, .glass-slider:focus-visible .gs-handle,
.glass-slider.dragging .gs-handle { opacity: 1; }
.glass-slider.disabled .gs-handle { opacity: 0; }
@media (prefers-reduced-motion: reduce) {
  .gs-handle, .gs-number { transition: none; }
}
</style>
