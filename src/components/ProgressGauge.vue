<script lang="ts">
export const gaugeDefaults = {
  value: 72, min: 44, max: 100, ticks: 35, delta: 0,
  label: "Health score", unit: "", minLabel: "", maxLabel: "",
  size: "md", tone: "default", color: "", theme: "dark", zones: false, demo: false,
} as const;

export const gaugeWidths = { sm: 200, md: 260, lg: 320 };
export const gaugeThemes = {
  dark: { ink: "#ededed", secondary: "#a1a1a1", muted: "#666666", paper: "#16161b" },
  light: { ink: "#191920", secondary: "#555563", muted: "#858591", paper: "#fafafd" },
};
const toneColors = { default: "", danger: "#ff6b6b", warn: "#f5a623", success: "#3ecf8e" };

export function gaugeScale(min: number, max: number, value: number) {
  if (max <= min) max = min + 1;
  value = Math.max(min, Math.min(value, max));
  return { min, max, value, percent: (value - min) * 100 / (max - min) };
}

export function gaugePaint(props: {
  theme: keyof typeof gaugeThemes;
  tone: keyof typeof toneColors;
  color: string;
  zones: boolean;
  ticks: number;
}, percent: number) {
  const { ink, secondary, muted, paper } = gaugeThemes[props.theme];
  const accent = toneColors[props.tone] || props.color || ink;
  const ticks = Math.max(0, Math.min(120, Math.round(props.ticks)));
  const zones = props.zones ? (props.tone === "default" ? 1 : 2) : 0;
  return `progress-gauge(${percent}, ${ticks}, ${zones}, ${accent}, ${ink}, ${secondary}, ${muted}, ${paper})`;
}
</script>

<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, watch } from "vue";

type Zone = "bad" | "mid" | "good";
const props = withDefaults(defineProps<{
  value?: number;
  min?: number;
  max?: number;
  ticks?: number;
  delta?: number;
  label?: string;
  unit?: string;
  minLabel?: string;
  maxLabel?: string;
  size?: "sm" | "md" | "lg";
  tone?: "default" | "danger" | "warn" | "success";
  color?: string;
  theme?: "light" | "dark";
  zones?: boolean;
  demo?: boolean;
  paused?: boolean;
  thumbnail?: boolean;
}>(), gaugeDefaults);
const emit = defineEmits<{ zonechange: [detail: { from: Zone; zone: Zone }] }>();
const dial = ref<HTMLElement>();
const width = ref<number>(gaugeWidths[props.size]);
const palette = computed(() => gaugeThemes[props.theme]);
const scale = computed(() => gaugeScale(props.min, props.max, props.value));

const motion = matchMedia("(prefers-reduced-motion: reduce)");
const visible = ref(true);
const reduced = ref(motion.matches);
const demoPercent = ref<number>();
const target = computed(() => demoPercent.value ?? scale.value.percent);
const percent = ref(target.value);
const reading = computed(() => Math.round(scale.value.min + (scale.value.max - scale.value.min) * percent.value / 100));
const paint = computed(() => gaugePaint(props, percent.value));
const zone = computed<Zone | "">(() => {
  if (!props.zones || props.tone !== "default") return "";
  return percent.value < 40 ? "bad" : percent.value < 70 ? "mid" : "good";
});
watch(zone, (next, from) => {
  if (next && from && !props.thumbnail) emit("zonechange", { from, zone: next });
});

let position = percent.value;
let velocity = 0;
let frame = 0;
let last = 0;
function animate(now: number) {
  const step = Math.min(0.032, (now - last) / 1000) / 2;
  last = now;
  for (let i = 0; i < 2; i++) {
    velocity += (200 * (target.value - position) - 13 * velocity) * step;
    position += velocity * step;
  }
  if (Math.abs(velocity) < 0.02 && Math.abs(position - target.value) < 0.02) {
    settle();
    return;
  }
  percent.value = Math.max(0, Math.min(100, position));
  frame = requestAnimationFrame(animate);
}
function settle() {
  cancelAnimationFrame(frame);
  frame = 0;
  velocity = 0;
  position = target.value;
  percent.value = position;
}
const still = computed(() => props.thumbnail || props.paused || reduced.value || !visible.value);
watch([target, still], () => {
  if (still.value) settle();
  else if (!frame && position !== target.value) {
    last = performance.now();
    frame = requestAnimationFrame(animate);
  }
});
watch(() => props.demo && !still.value, (on, _, cleanup) => {
  if (!on) { demoPercent.value = undefined; return; }
  const timer = setInterval(() => {
    let next;
    do next = 18 + Math.random() * 78; while (Math.abs(next - target.value) < 15);
    demoPercent.value = next;
  }, 2400);
  cleanup(() => clearInterval(timer));
}, { immediate: true });

let resize: ResizeObserver | undefined;
let visibility: IntersectionObserver | undefined;
function motionChanged() { reduced.value = motion.matches; }
onMounted(() => {
  if (!dial.value) return;
  resize = new ResizeObserver(([entry]) => { width.value = entry.contentRect.width; });
  resize.observe(dial.value);
  if (props.thumbnail) return;
  visibility = new IntersectionObserver(([entry]) => { visible.value = entry.isIntersecting; });
  visibility.observe(dial.value);
  motion.addEventListener("change", motionChanged);
});
onUnmounted(() => {
  cancelAnimationFrame(frame);
  resize?.disconnect();
  visibility?.disconnect();
  motion.removeEventListener("change", motionChanged);
});
</script>

<template>
  <div ref="dial" class="gauge-dial" :style="{
    width: gaugeWidths[size] + 'px', fontSize: width + 'px', backgroundColor: palette.paper, '--shading': paint,
  }" :role="thumbnail ? undefined : 'meter'" :aria-hidden="thumbnail"
    :data-zone="zone" :aria-busy="percent !== target"
    :aria-label="label || 'Gauge'" :aria-valuemin="scale.min" :aria-valuemax="scale.max"
    :aria-valuenow="demoPercent === undefined ? scale.value : reading">
    <div class="gauge-mid" :style="{ color: palette.secondary }">
      <div class="gauge-reading">
        <span class="gauge-number" :style="{ color: palette.ink }">{{ reading }}</span>
        <span v-if="unit" class="gauge-unit" :style="{ color: palette.muted }">{{ unit }}</span>
      </div>
      <span v-if="label" class="gauge-label">{{ label }}</span>
      <span v-if="delta && width > 100" class="gauge-delta" :class="{ negative: delta < 0 }">
        {{ delta > 0 ? '↑' : '↓' }} {{ Math.abs(delta) }}
      </span>
    </div>
    <div class="gauge-ends" :style="{ color: palette.muted }">
      <span>{{ minLabel || scale.min }}</span>
      <span>{{ maxLabel || scale.max }}</span>
    </div>
  </div>
</template>

<style>
.gauge-dial {
  position: relative;
  max-width: 100%;
  aspect-ratio: 200 / 168;
  font-variant-numeric: tabular-nums;
}
.gauge-mid {
  position: absolute;
  top: 34%;
  left: 0;
  right: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 0.008em;
}
.gauge-reading { display: flex; align-items: baseline; gap: 0.008em; }
.gauge-number { font-size: 0.19em; line-height: 1; font-weight: 650; letter-spacing: -0.04em; }
.gauge-unit { font-size: 0.08em; font-weight: 500; }
.gauge-label { font-size: 0.052em; max-width: 70%; }
.gauge-label, .gauge-ends span { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.gauge-delta {
  font-size: 0.046em;
  font-weight: 600;
  color: #3ecf8e;
  background: #3ecf8e21;
  border-radius: 999px;
  padding: 0.2em 0.6em;
  margin-top: 0.34em;
}
.gauge-delta.negative { background: #ff6b6b21; color: #ff6b6b; }
.gauge-ends {
  position: absolute;
  bottom: 1%;
  left: 9%;
  right: 9%;
  display: flex;
  justify-content: space-between;
  font-size: 0.046em;
}
.gauge-ends span { max-width: 46%; }
</style>
