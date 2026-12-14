import type { Preset, Shader } from "../gallery";
import { slider } from "./define";

const modes = ["Multiply", "OKLab", "Smoke", "Gold"];

// Frame Player v2, src-skathi/app/src/shell/Overrides.svelte. The first
// preset uses the player's controls, including its tint and outer border.
const optics = [
  slider("depth", "Depth", 40, 0, 96, 1),
  slider("bevel", "Bevel", 14, 1, 128, 1),
  slider("dispersion", "Dispersion", 0.08, 0, 0.5),
  slider("edgeBlur", "Edge blur", 3, 0, 16),
  slider("specular", "Specular", 0.6, 0, 2),
  slider("blur", "Blur", 2, 0, 16),
];
const contrast = [
  slider("localDark", "Darkening", 0.6, 0, 1),
  slider("localRadius", "Local radius", 24, 1, 96, 1),
  slider("saturation", "Saturation", 1.25, 0, 3),
  slider("rimDark", "Rim shade", 0.25, 0, 1),
  slider("smoke", "Smoke", 1, 0, 1),
  slider("spread", "Spread", 0, 0, 1),
  slider("wide", "Wide", 1, 0, 1),
  slider("levelMax", "Level", 0.75, 0, 1),
  slider("edgeAware", "Edge aware", 1, 0, 1),
  slider("isolate", "Isolation", 2, 0, 2, 1),
];
const surface = [
  slider("radius", "Corners", 18, 0, 96, 1),
  slider("tint", "Tint opacity", 0.04, 0, 1),
  slider("border", "Border", 0.18, 0, 1),
];
const defaults = Object.fromEntries([...optics, ...contrast, ...surface].map(s => [s.key, s.initial]));

function preset(name: string, shape: string, values: Record<string, number>, background = "#ffffff"): Preset {
  return { name, settings: { colors: [], background, shape, values: { ...defaults, ...values } } };
}

export const liquidGlass: Shader = {
  id: "liquid-plus",
  name: "Liquid Glass",
  reference: "https://github.com/frameplayer/frame-player/blob/v2/src-skathi/app/shaders/liquid-plus.slang",
  credit: {
    label: "Frame Player · GPL-3.0-or-later",
    url: "https://github.com/frameplayer/frame-player/blob/v2/README.md#license",
  },
  shapeLabel: "Mode",
  shapes: modes,
  maxColors: 0,
  groups: [
    { name: "Glass", sliders: optics },
    { name: "Surface", sliders: surface, tint: true },
    { name: "Local contrast", sliders: contrast },
  ],
  presets: [
    preset("Frame Player", "Gold", {}),
    preset("Crystal", "OKLab", {
      depth: 56, bevel: 20, dispersion: 0.24, blur: 0.4, edgeBlur: 1, specular: 1.2,
      localDark: 0.32, saturation: 1.5, smoke: 0, radius: 48, tint: 0.02, border: 0.32,
    }),
    preset("Frost", "Multiply", {
      depth: 18, bevel: 9, dispersion: 0.02, blur: 14, edgeBlur: 12, specular: 0.4,
      saturation: 0.85, smoke: 0, wide: 0, edgeAware: 0, radius: 26, tint: 0.18, border: 0.3,
    }, "#c2eaff"),
    preset("Obsidian", "Smoke", {
      depth: 32, bevel: 12, dispersion: 0.14, blur: 5, edgeBlur: 7, specular: 0.85,
      localDark: 0.78, saturation: 0.7, rimDark: 0.52, radius: 12, tint: 0.48, border: 0.12,
    }, "#0c0b21"),
  ],
  surface({ background, values: v }) {
    const rgb = parseInt(background.slice(1), 16);
    return {
      "background-color": `rgba(${rgb >> 16}, ${(rgb >> 8) & 255}, ${rgb & 255}, ${v.tint})`,
      "border-radius": v.radius + "px",
      "border": `1px solid rgba(255, 255, 255, ${v.border})`,
      "effect-quality": "auto",
    };
  },
  shading({ shape, values: v }) {
    // The sample covers the entire element. Keep the four video bounds
    // outside the panel, as in Frame Player before it applies video margins.
    const args = [
      v.depth + "px", v.bevel + "px", v.dispersion, v.edgeBlur + "px", v.specular, v.blur + "px",
      v.localDark, v.localRadius + "px", v.saturation, v.rimDark, v.smoke, v.spread,
      modes.indexOf(shape), v.wide, v.levelMax, v.edgeAware,
      "-100000px", "-100000px", "100000px", "100000px", v.isolate,
    ];
    return `liquid-plus(${args.join(", ")})`;
  },
};
