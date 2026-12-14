import type { Preset, Settings, Shader } from "../gallery";
import { slider } from "./define";

const sizes = [
  { width: 210, height: 40, font: 13, pad: 13, radius: 10 },
  { width: 260, height: 48, font: 14, pad: 16, radius: 12 },
  { width: 320, height: 58, font: 15, pad: 20, radius: 14 },
];
const corners = ["Pill", "Rounded", "Subtle", "Square", "Squircle"];
const control = [
  slider("dots", "Dots", 0.4, 0, 1),
  slider("glow", "Glow", 0.9, 0, 2),
];
const material = [
  slider("blur", "Track blur", 14, 0, 40, 1),
  slider("fillBlur", "Fill blur", 10, 0, 40, 1),
  slider("saturation", "Saturation", 1.4, 0, 3),
  slider("tint", "Track tint", 0.06, 0, 1),
  slider("fill", "Fill tint", 0.14, 0, 1),
  slider("rim", "Rim", 0.14, 0, 1),
];
const defaults = Object.fromEntries([...control, ...material].map(s => [s.key, s.initial]));
const pearl = { blur: 22, saturation: 1.7, tint: 0.64, fill: 0.92, rim: 0.55, dots: 0.3 };

export function sliderProps(settings: Settings) {
  const { min, max, steps, decimals, dots, glow } = settings.values;
  const { label, disabled, stepped, showValue, block } = settings;
  return { label, disabled, stepped, showValue, block, min, max, steps, decimals, dots: dots > 0, glow: glow > 0 };
}

function changeTheme(settings: Settings) {
  const style: Record<string, number> = settings.values.theme === 1 ? pearl : defaults;
  for (const key of Object.keys(pearl)) settings.values[key] = style[key];
}

function preset(name: string, shape: string, values: Record<string, number>, background = "#ffffff"): Preset {
  return {
    name,
    settings: {
      label: "Volume", disabled: false, stepped: false, showValue: true, block: false,
      colors: [], background, shape,
      values: { ...defaults, value: 65, min: 0, max: 100, steps: 10, decimals: -1, size: 1, theme: 0, ...values },
    },
  };
}

function frost(settings: Settings, fill: boolean) {
  const { values: v, background } = settings;
  const blur = (fill ? v.fillBlur : v.blur) + "px";
  const saturation = fill ? Math.max(0, Math.round(v.saturation * 100 - 10) / 100) : v.saturation;
  const fillRim = v.theme ? 0 : Math.min(1, Math.round(v.rim * 100 + 2) / 100);
  const glow = fill || settings.disabled ? 0 : v.glow;
  const args = [
    blur, blur, saturation, background, fill ? v.fill : v.tint, fill ? fillRim : v.rim, glow, fill ? 2 : v.theme,
  ];
  return `glass-slider(${args.join(", ")})`;
}

export const glassSlider: Shader = {
  id: "glass-slider",
  name: "Glass Slider",
  shapeLabel: "Corners",
  shapes: corners,
  maxColors: 0,
  groups: [
    { name: "Slider", sliders: control, choices: [
      { key: "size", label: "Size", options: ["Small", "Medium", "Large"] },
      { key: "theme", label: "Theme", options: ["Dark", "Light"], apply: changeTheme },
    ] },
    { name: "Frost", sliders: material, tint: true },
  ],
  presets: [
    preset("Frosted", "Pill", {}),
    preset("Pearl", "Pill", { theme: 1, ...pearl }),
    preset("Lagoon", "Squircle", { size: 2, blur: 19, tint: 0.12, fill: 0.46, glow: 1.3, rim: 0.24 }, "#49f7ef"),
    preset("Dusk", "Rounded", { size: 0, blur: 8, fillBlur: 5, tint: 0.12, fill: 0.42, dots: 0.65 }, "#e5adff"),
  ],
  surface({ shape, values: v, block }) {
    const size = sizes[v.size];
    const radii = [999, size.radius, 8, 0, size.height * 0.46 + 3];
    return {
      width: block ? "100%" : size.width + "px",
      height: size.height + "px",
      "font-size": size.font + "px",
      "border-radius": radii[corners.indexOf(shape)] + "px",
      "corner-shape": shape === "Squircle" ? "squircle" : "round",
      color: v.theme ? "#181624" : "#ededed",
      "box-shadow": v.theme ? "0 12px 32px -14px #14142866" : "none",
      "--gs-pad": size.pad + "px",
      "--gs-dots": String(v.dots),
    };
  },
  shading: settings => frost(settings, false),
  slider: { fill: settings => ({ "--shading": frost(settings, true) }) },
};
