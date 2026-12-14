import type { Shader } from "./gallery";
import { grainGradient } from "./shaders/grain-gradient";
import { lineSpiral, neonGlyphs } from "./shaders/react-bits";

// The scene is independent of the surface. Keep it when comparing presets,
// and leave it out of the CSS exported for the component.
export const layouts = ["Player", "Button", "Card"];
export interface Demo {
  layout: string;
  scene: string;
}

function scene(name: string, shader: Shader, preset: string) {
  const selected = shader.presets.find(p => p.name === preset);
  if (!selected) throw new Error(`Missing ${shader.name} preset "${preset}" for ${name}`);
  return { name, shader, settings: selected.settings };
}

const aurora = scene("Aurora", grainGradient, "Wave");
aurora.settings = {
  ...aurora.settings,
  colors: ["#4820e5", "#ff4899", "#ffab84", "#ffe4c5", "#3fe6ed", "#1773f9"],
  background: "#140a50",
  values: { ...aurora.settings.values, intensity: 0.64, noise: 0.065, scale: 1.48, speed: 0.68, rotation: -22 },
};

export const scenes = [
  aurora,
  scene("Ribbons", grainGradient, "Truchet"),
  scene("Helix", lineSpiral, "Classic"),
  scene("Signal", neonGlyphs, "Signal"),
];
