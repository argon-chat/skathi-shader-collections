import type { Preset, Settings, Shader } from "../gallery";
import { gaugeDefaults, gaugePaint, gaugeScale, gaugeThemes, gaugeWidths } from "../components/ProgressGauge.vue";
import { slider } from "./define";

const tones = ["default", "danger", "warn", "success"] as const;
const sizes = ["sm", "md", "lg"] as const;

export function gaugeProps({ values: v, shape, label, background, gauge }: Settings) {
  return {
    value: v.value, min: v.min, max: v.max, ticks: v.ticks, delta: v.delta,
    label: label ?? "", unit: gauge?.unit ?? "", minLabel: gauge?.minLabel ?? "", maxLabel: gauge?.maxLabel ?? "",
    size: sizes[v.size], tone: tones.find(tone => tone === shape.toLowerCase()) ?? "default",
    color: background, theme: v.theme ? "light" as const : "dark" as const,
    zones: !!gauge?.zones, demo: !!gauge?.demo,
  };
}

export function gaugeTheme(settings: Settings) {
  return settings.values.theme ? gaugeThemes.light : gaugeThemes.dark;
}

function preset(name: string, label: string, values: Record<string, number>, unit = "", color = "", zones = false): Preset {
  return {
    name,
    settings: {
      colors: [], background: color, label, shape: "Default",
      gauge: { unit, minLabel: "", maxLabel: "", zones, demo: false },
      values: { min: 0, max: 100, ticks: 40, delta: 0, size: 1, theme: 0, ...values },
    },
  };
}

export const progressGauge: Shader = {
  id: "progress-gauge",
  name: "Progress Gauge",
  shapeLabel: "Tone",
  shapes: tones.map(name => name[0].toUpperCase() + name.slice(1)),
  maxColors: 0,
  groups: [{
    name: "Dial",
    sliders: [slider("ticks", "Ticks", 35, 0, 120, 1), slider("delta", "Delta", 0, -100, 100, 1)],
    choices: [
      { key: "size", label: "Size", options: ["Small", "Medium", "Large"] },
      { key: "theme", label: "Theme", options: ["Dark", "Light"] },
    ],
  }],
  presets: [
    preset("Health", gaugeDefaults.label, { value: gaugeDefaults.value, min: gaugeDefaults.min, ticks: gaugeDefaults.ticks }),
    preset("Processor", "CPU usage", { value: 34, delta: -3 }, "%", "#74c6ff"),
    preset("Credit", "Credit score", { value: 748, min: 300, max: 850, delta: 12, ticks: 55 }, "", "", true),
    preset("Storage", "Space used", { value: 86, theme: 1, ticks: 25 }, "%", "#8052ec"),
  ],
  surface(settings) {
    const { ink, paper } = gaugeTheme(settings);
    return {
      width: gaugeWidths[sizes[settings.values.size]] + "px",
      "max-width": "100%",
      "aspect-ratio": "200 / 168",
      "background-color": paper,
      color: ink,
    };
  },
  shading(settings) {
    const p = gaugeProps(settings);
    return gaugePaint(p, gaugeScale(p.min, p.max, p.value).percent);
  },
};
