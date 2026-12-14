import type { WebGPUShader } from "../gallery";
import { slider } from "./define";

const groups = [
  { name: "Photosphere", sliders: [
    slider("temperature", "Kelvin", 5772, 2500, 16000, 1),
    slider("limb", "Darkening", 0.68, 0, 1),
    slider("granules", "Granulation", 1, 0, 2),
    slider("detail", "Cell density", 1, 0.3, 2.5),
    slider("activity", "Activity", 1, 0, 2),
  ] },
  { name: "Atmosphere", sliders: [
    slider("corona", "Corona", 1, 0, 2),
    slider("wind", "Streamers", 1, 0, 2),
    slider("spicules", "Spicules", 1, 0, 2),
    slider("loops", "Prominences", 1, 0, 2),
    slider("lift", "Loop height", 1, 0.3, 1.65),
    slider("rain", "Coronal rain", 1, 0, 2),
  ] },
  { name: "Coronal mass ejections", sliders: [
    slider("ejections", "Ejections", 1, 0, 2),
    slider("reach", "CME reach", 0.9, 0.3, 1.65),
    slider("cmePhase", "CME phase", 0.06, 0, 1),
  ] },
  { name: "Light", sliders: [
    slider("bloom", "Bloom", 1, 0, 2),
    slider("exposure", "Exposure", 1, 0.1, 2),
    slider("grade", "Color boost", 0.94, 0, 1),
  ] },
  { name: "View", sliders: [
    slider("speed", "Speed", 1, 0, 4),
    slider("rotation", "Rotation", 1, 0, 4),
    slider("zoom", "Zoom", 0.73, 0.25, 3),
    slider("tilt", "Tilt", 22, -180, 180, 1),
    slider("phase", "Longitude", 10, -180, 180, 1),
    slider("offsetX", "Offset X", 0, -1.5, 1.5),
    slider("offset", "Offset Y", 0, -1.25, 1.25),
    slider("stars", "Star field", 0.55, 0, 2),
  ] },
];
const defaults: Record<string, number> = {};
for (const group of groups) {
  for (const control of group.sliders) defaults[control.key] = control.initial;
}
const spectra = ["Blackbody", "DZ · J1330+6435"];

function preset(name: string, values: Record<string, number>, shape = spectra[0]) {
  return { name, settings: { shape, colors: [], background: "#030409", values: { ...defaults, ...values } } };
}

export const star: WebGPUShader<"star"> = {
  id: "star",
  name: "Star",
  reference: "https://doi.org/10.1093/rasti/rzag069",
  maxColors: 0,
  shapeLabel: "Spectrum",
  shapes: spectra,
  groups,
  presets: [
    preset("Sun · G2", {}),
    preset("Class A", { temperature: 9700, limb: 0.49, granules: 0.42, activity: 0.22, detail: 1.45,
      exposure: 1.47, corona: 1.14, wind: 0.77, spicules: 0.42, ejections: 0, loops: 0.07, tilt: 23, phase: 74, rotation: 1.78 }),
    preset("Class K", { temperature: 4440, limb: 0.76, granules: 1.12, activity: 1.34,
      rain: 1.32, ejections: 1.24, cmePhase: 0.74, loops: 1.36, zoom: 0.69, tilt: -37, phase: -72, speed: 0.79 }),
    preset("Green WD", { temperature: 4240, limb: 0.54, granules: 0.62, activity: 0.14,
      corona: 0.43, wind: 0.34, spicules: 0.19, ejections: 0, loops: 0, zoom: 0.66, grade: 0.38, tilt: 9, phase: 128, speed: 0.58 }, spectra[1]),
    preset("White light", { grade: 0, exposure: 0.87, corona: 0.03, ejections: 0, loops: 0, granules: 0.42,
      activity: 0.88, zoom: 0.82, phase: 19, speed: 0.66, bloom: 0.1, wind: 0, stars: 0 }),
    preset("Flare", { temperature: 5290, zoom: 2.28, offset: 0.97, activity: 1.28,
      loops: 1.58, ejections: 0.62, reach: 0.67, cmePhase: 0, rain: 1.38, wind: 0.85,
      granules: 1.13, tilt: 64, phase: 0, speed: 0.77, rotation: 0.1 }),
    preset("CME", { temperature: 5560, zoom: 0.80, offsetX: -0.89, offset: 0.01, tilt: 156,
      phase: 0, activity: 1.26, rain: 1.21, ejections: 1.62, cmePhase: 0.36, reach: 1.03, wind: 0.83, rotation: 0.04 }),
  ],
  webgpu({ shape, values: v }) {
    return {
      dz: spectra.indexOf(shape), kelvin: v.temperature, darkening: v.limb,
      granules: v.granules, detail: v.detail, activity: v.activity,
      corona: v.corona, wind: v.wind, loops: v.loops, lift: v.lift,
      spicules: v.spicules, rain: v.rain,
      bloom: v.bloom, exposure: v.exposure, grade: v.grade,
      zoom: v.zoom, rotation: v.rotation, tilt: v.tilt, longitude: v.phase,
      offsetX: v.offsetX, offsetY: v.offset, stars: v.stars,
      ejections: v.ejections, reach: v.reach, cmePhase: v.cmePhase,
    };
  },
};
