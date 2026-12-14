import type { WebGPUShader } from "../gallery";
import { slider } from "./define";

const gasColors = ["Indigo", "Copper", "Silver", "Violet"] as const;
const groups = [
  { name: "Lighthouse", sliders: [
    slider("period", "Period (s)", 5.6, 2, 20),
    slider("obliquity", "Obliquity", 48, 0, 90, 1),
    slider("inclination", "Inclination", 52, 0, 180, 1),
    slider("phase", "Phase", -122, -180, 180, 1),
    slider("aperture", "Beam angle", 8, 2, 22, 1),
    slider("beams", "Beams", 1.28, 0, 3),
    slider("pulse", "Pulse", 1, 0, 2),
  ] },
  { name: "Magnetosphere", sliders: [
    slider("plasma", "Plasma", 1.12, 0, 3),
    slider("field", "Field lines", 0, 0, 3),
    slider("lightCylinder", "Light cyl. (R*)", 5.2, 3, 20, 0.1),
    slider("sweep", "Sweepback", 1, 0, 2),
    slider("particles", "Particles", 0.38, 0, 2),
    slider("compactness", "Compactness", 0.34, 0, 0.45),
  ] },
  { name: "Surroundings", choices: [{ key: "palette", label: "Gas color", options: [...gasColors] }], sliders: [
    slider("wind", "Wind", 0, 0, 3),
    slider("nebula", "Nebula", 1, 0, 3),
    slider("stars", "Star field", 1, 0, 2),
  ] },
  { name: "View", sliders: [
    slider("speed", "Speed", 1, 0, 2),
    slider("tilt", "Tilt", -6, -180, 180, 1),
    slider("zoom", "Zoom", 0.22, 0.09, 1.12),
    slider("bloom", "Bloom", 1, 0, 2),
    slider("exposure", "Exposure", 1, 0.1, 2),
  ] },
];

const defaults: Record<string, number> = {};
for (const group of groups) {
  for (const control of group.sliders) defaults[control.key] = control.initial;
}

function preset(name: string, gas: typeof gasColors[number], values: Record<string, number>) {
  const settings = { ...defaults, palette: gasColors.indexOf(gas), ...values };
  return { name, settings: { shape: "", colors: [], background: "#020307", values: settings } };
}

export const pulsar: WebGPUShader<"pulsar"> = {
  id: "pulsar",
  name: "Pulsar",
  reference: "https://svs.gsfc.nasa.gov/20136/",
  maxColors: 0,
  shapeLabel: "",
  shapes: [],
  groups,
  presets: [
    preset("Beacon", "Indigo", {}),
    preset("Interpulse", "Violet", { inclination: 90, obliquity: 90, phase: -72, tilt: 32,
      period: 4.2, aperture: 6, zoom: 0.19, lightCylinder: 4, beams: 1.32 }),
    preset("Dipole", "Silver", { inclination: 90, obliquity: 17, phase: 90, tilt: 5,
      field: 1, sweep: 0, beams: 0, zoom: 0.18, plasma: 0.07, particles: 0, period: 14,
      stars: 0.32, nebula: 0, bloom: 0.58 }),
    preset("Wind nebula", "Copper", { inclination: 63, obliquity: 14, phase: -65, tilt: 38,
      wind: 1.5, nebula: 1.68, plasma: 0.54, beams: 1.5, zoom: 0.14, aperture: 7, period: 7.5 }),
    preset("Polar cap", "Indigo", { inclination: 37, obliquity: 51, phase: 52, tilt: 38,
      zoom: 0.67, compactness: 0.4, aperture: 12, plasma: 0.48, beams: 0.54, period: 10, exposure: 0.81 }),
    preset("On axis", "Violet", { inclination: 56, obliquity: 56, phase: 0, tilt: 15,
      aperture: 13, zoom: 0.25, period: 8, pulse: 1.12, beams: 1 }),
  ],
  webgpu({ values: v }) {
    return {
      rotation: 2 * Math.PI / v.period, phase: v.phase, tilt: v.tilt, zoom: v.zoom,
      inclination: v.inclination, obliquity: v.obliquity, compactness: v.compactness,
      aperture: v.aperture, beams: v.beams, pulse: v.pulse, plasma: v.plasma,
      field: v.field, lightCylinder: v.lightCylinder, sweep: v.sweep,
      particles: v.particles, wind: v.wind, nebula: v.nebula, stars: v.stars,
      palette: v.palette, exposure: v.exposure, bloom: v.bloom,
    };
  },
};
