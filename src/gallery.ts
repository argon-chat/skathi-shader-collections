import { grainGradient } from "./shaders/grain-gradient";
import { heatwave, lineSpiral, neonGlyphs } from "./shaders/react-bits";
import { neonLogo, crystalizedBall, holoCard, laserFlow, stickerPeel, ringField } from "./shaders/effects";
import { liquidGlass } from "./shaders/liquid-plus";
import { glassSlider } from "./shaders/glass-slider";
import { progressGauge } from "./shaders/progress-gauge";
import { star } from "./shaders/star";
import { pulsar } from "./shaders/pulsar";
import type { StarParameters } from "./shaders/star-player";
import type { PulsarParameters } from "./shaders/pulsar-player";

export interface Settings {
  colors: string[];
  background: string;
  shape: string;
  values: Record<string, number>;
  text?: string;
  label?: string;
  disabled?: boolean;
  showValue?: boolean;
  stepped?: boolean;
  block?: boolean;
  gauge?: { unit: string; minLabel: string; maxLabel: string; zones: boolean; demo: boolean };
}

export interface Preset {
  name: string;
  settings: Settings;
}

export interface Slider {
  key: string;
  label: string;
  min: number;
  max: number;
  step: number;
}

export interface Gesture {
  x: number;
  y: number;
  time: number;
  vx?: number;
  vy?: number;
}

interface CatalogEntry {
  id: string;
  name: string;
  reference?: string;
  presets: Preset[];
  shapes: string[];
  shapeLabel: string;
  groups: {
    name: string;
    sliders: Slider[];
    tint?: boolean;
    choices?: { key: string; label: string; options: string[]; apply?: (settings: Settings) => void }[];
  }[];
  maxColors: number;
  credit?: { label: string; url: string };
  surface?: (settings: Settings) => Record<string, string>;
  slider?: { fill: (settings: Settings) => Record<string, string> };
  interaction?: "wave" | "drag";
}

export interface Shader extends CatalogEntry {
  webgpu?: never;
  shading: (settings: Settings, paused: boolean, gesture?: Gesture) => string;
}

interface GPUParameters {
  star: StarParameters;
  pulsar: PulsarParameters;
}

export interface WebGPUShader<K extends keyof GPUParameters> extends CatalogEntry {
  id: K;
  webgpu: (settings: Settings) => GPUParameters[K];
}

export type GPUItem = { [K in keyof GPUParameters]: WebGPUShader<K> }[keyof GPUParameters];
export type GalleryItem = Shader | GPUItem;

export const gallery: GalleryItem[] = [
  grainGradient, star, pulsar, heatwave, lineSpiral, neonGlyphs, neonLogo,
  crystalizedBall, holoCard, laserFlow, stickerPeel, ringField, liquidGlass, glassSlider, progressGauge,
];

export function shaderStyle(shader: Shader, settings: Settings, paused: boolean, gesture?: Gesture) {
  const paint = shader.surface?.(settings) ?? {
    "background-color": settings.text === undefined ? settings.background : "transparent",
  };
  return { ...paint, "--shading": shader.shading(settings, paused, gesture) };
}

export function exportCss(shader: Shader, settings: Settings, paused: boolean) {
  const declarations = (styles: Record<string, string>, indent = "") =>
    Object.entries(styles).map(([name, value]) => `${indent}${name}: ${value};`).join("\n");
  const track = shaderStyle(shader, settings, paused);
  if (!shader.slider) return declarations(track);
  const fill = shader.slider.fill(settings);
  return `.glass-slider {\n${declarations(track, "  ")}\n}\n.glass-slider .gs-fill {\n${declarations(fill, "  ")}\n}`;
}

export function settingsFor(preset: Preset): Settings {
  const { colors, values, gauge, ...rest } = preset.settings;
  return { ...rest, colors: [...colors], values: { ...values }, gauge: gauge && { ...gauge } };
}
