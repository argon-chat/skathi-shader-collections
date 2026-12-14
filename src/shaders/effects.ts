import { defineEffect, slider } from "./define";

const speed = slider("speed", "Speed", 1, 0, 4);
const glow = slider("glow", "Glow", 1, 0, 2);

export const neonLogo = defineEffect({
  id: "neon-logo",
  name: "Neon Logo",
  reference: "https://reactbits.dev/animations/neon-logo",
  shapeLabel: "Finish",
  shapes: ["Plasma", "Chrome", "Outline"],
  cssColors: 3,
  groups: [
    { name: "Heat map", sliders: [
      speed,
      slider("distortion", "Distortion", 0.5, 0, 2),
      slider("frequency", "Frequency", 1, 0, 3),
      glow,
      slider("grain", "Grain", 0.08, 0, 1),
    ] },
    { name: "Pointer", sliders: [
      slider("radius", "Radius", 0.22, 0, 0.6),
      slider("melt", "Melt", 1, 0, 1),
    ] },
  ],
  variants: [
    { name: "Plasma", text: "Skathi", colors: ["#4421ff", "#00efff", "#ff55e6"], background: "#0a051d" },
    { name: "Chrome", text: "Flux", colors: ["#1a2c6e", "#8effef", "#ebfaff"], background: "#031220",
      shape: "Chrome", values: { glow: 0.6, frequency: 0.7 } },
    { name: "Ember", text: "HEAT", colors: ["#e01842", "#ff8722", "#fcff99"], background: "#21050e",
      values: { distortion: 1.4, frequency: 0.8, glow: 0.75 } },
    { name: "Outline", text: "Glow", colors: ["#fd398e", "#9d51ff", "#a9faff"], background: "#13091d",
      shape: "Outline", values: { glow: 0.42 } },
  ],
});

export const crystalizedBall = defineEffect({
  id: "crystalized-ball",
  name: "Crystalized Ball",
  reference: "https://reactbits.dev/animations/crystalized-ball",
  shapeLabel: "Motion",
  shapes: ["Swirl", "Orbit", "Storm"],
  cssColors: 3,
  groups: [
    { name: "Particles", sliders: [
      speed,
      slider("radius", "Radius", 0.8, 0.3, 1.25),
      slider("swirl", "Swirl", 1, 0, 2),
      slider("density", "Density", 0.6, 0, 1),
    ] },
    { name: "Glass", sliders: [
      slider("current", "Current", 1, 0, 2),
      glow,
      slider("refraction", "Refraction", 1, 0, 2),
      slider("attraction", "Pointer", 1, 0, 2),
    ] },
  ],
  variants: [
    { name: "Amethyst", colors: ["#712bff", "#ff54cf", "#ffe1f5"], background: "#10091e" },
    { name: "Glacier", colors: ["#0f5ca9", "#44ceff", "#b9ffff"], background: "#041629",
      shape: "Orbit", values: { refraction: 1.7, swirl: 1.45 } },
    { name: "Solar", colors: ["#c72030", "#ff9819", "#fff4b0"], background: "#200706",
      shape: "Storm", values: { density: 1, glow: 1.4, current: 1.6 } },
    { name: "Pearl", colors: ["#6e4ea1", "#e692ff", "#fffaff"], background: "#463853",
      values: { speed: 0.4, swirl: 0.4, current: 0.2 } },
  ],
});

export const holoCard = defineEffect({
  id: "holo-card",
  name: "Holo Card",
  reference: "https://reactbits.dev/components/holo-card",
  shapeLabel: "Finish",
  shapes: ["Spectrum", "Etched", "Glitter"],
  cssColors: 3,
  groups: [
    { name: "Card", sliders: [
      speed,
      slider("scale", "Scale", 0.84, 0.4, 1.1),
      slider("tilt", "Tilt", 0.65, 0, 1),
      slider("rotation", "Rotation", -5, -30, 30, 1),
    ] },
    { name: "Foil", sliders: [
      slider("foil", "Foil", 1, 0, 2),
      slider("glitter", "Glitter", 0.85, 0, 2),
      slider("glare", "Glare", 1, 0, 2),
      slider("parallax", "Parallax", 0.8, 0, 1),
    ] },
  ],
  variants: [
    { name: "Summit", colors: ["#353485", "#ff748c", "#ffe695"], background: "#211835" },
    { name: "Dusk", colors: ["#23134d", "#9a49de", "#ffad72"], background: "#180e25",
      shape: "Etched", values: { rotation: 6, foil: 1.6 } },
    { name: "Lunar", colors: ["#163c67", "#11d3cb", "#dbfffa"], background: "#081a2b",
      shape: "Glitter", values: { rotation: 0, glitter: 1.25, foil: 0.45 } },
    { name: "Copper", colors: ["#6b2120", "#ee841e", "#ffde8a"], background: "#23100f",
      shape: "Etched", values: { foil: 0.5, glare: 0.3 } },
  ],
});

export const laserFlow = defineEffect({
  id: "laser-flow",
  name: "Laser Flow",
  reference: "https://reactbits.dev/animations/laser-flow",
  shapeLabel: "Surface",
  shapes: ["Panel", "Horizon", "Twin"],
  cssColors: 3,
  groups: [
    { name: "Beam", sliders: [
      speed,
      slider("offsetX", "Offset X", 0.24, -0.75, 0.75),
      slider("impact", "Impact Y", 0.15, -0.7, 0.8),
      slider("width", "Thickness", 1, 0.15, 3),
      slider("surface", "Width", 0.78, 0.2, 1),
    ] },
    { name: "Atmosphere", sliders: [
      slider("haze", "Haze", 0.55, 0, 1),
      glow,
      slider("wisps", "Wisps", 1, 0, 2),
      slider("tracking", "Tracking", 0.55, 0, 1),
    ] },
  ],
  variants: [
    { name: "Radiant", colors: ["#5935ff", "#ff66bd", "#fff1fb"], background: "#070510" },
    { name: "Ion", colors: ["#2242c6", "#24baff", "#deffff"], background: "#030a18",
      shape: "Twin", values: { offsetX: 0.63, surface: 0.65 } },
    { name: "Flare", colors: ["#e32103", "#ff921c", "#fff6cb"], background: "#1d0703",
      shape: "Horizon", values: { impact: 0.4, width: 1.75, offsetX: 0, haze: 0.86 } },
    { name: "Mint", colors: ["#036b73", "#35ffac", "#dcfff4"], background: "#011a1c",
      values: { offsetX: -0.55, impact: 0, wisps: 1.65 } },
  ],
});

export const stickerPeel = defineEffect({
  id: "sticker-peel",
  name: "Sticker Peel",
  reference: "https://reactbits.dev/animations/sticker-peel",
  shapeLabel: "Cut",
  shapes: ["Flower", "Star", "Disc"],
  cssColors: 3,
  interaction: "drag",
  groups: [
    { name: "Sticker", sliders: [
      speed,
      slider("scale", "Scale", 0.74, 0.3, 0.95),
      slider("rotation", "Rotation", -12, -90, 90, 1),
      slider("peel", "Peel", 0.3, 0, 1),
    ] },
    { name: "Material", sliders: [
      slider("gloss", "Gloss", 0.65, 0, 1),
      slider("foil", "Foil", 0.07, 0, 1),
      slider("shadow", "Shadow", 0.68, 0, 1),
      slider("swing", "Swing", 0.64, 0, 1),
    ] },
  ],
  variants: [
    { name: "Sunny", colors: ["#ffcf28", "#231833", "#fffdf8"], background: "#443093" },
    { name: "Pop", colors: ["#ff7292", "#4d1432", "#fff7e2"], background: "#5e141d",
      shape: "Star", values: { gloss: 0.1, rotation: 8 } },
    { name: "Holo", colors: ["#8859de", "#150e2c", "#f7eaff"], background: "#1a1338",
      shape: "Disc", values: { foil: 0.74, peel: 0.4 } },
    { name: "Matte", colors: ["#70d6b7", "#13262b", "#fffbe5"], background: "#144551",
      values: { gloss: 0, foil: 0, rotation: 21, peel: 0.18 } },
  ],
});

export const ringField = defineEffect({
  id: "ring-field",
  name: "Ring Field",
  reference: "https://pro.reactbits.dev/docs/components/ring-field?browse=components",
  shapeLabel: "Flow",
  shapes: ["Outward", "Inward"],
  cssColors: 2,
  interaction: "wave",
  groups: [
    { name: "Ribbons", sliders: [
      speed,
      slider("rings", "Rings", 6, 2, 24, 1),
      slider("thickness", "Thickness", 0.34, 0, 0.8),
      slider("folds", "Folds", 3, 1, 12, 1),
      slider("fold", "Fold", 0.9, 0, 1),
      slider("dust", "Dust", 0.14, 0, 1),
      slider("innerRadius", "Inner", 0.42, 0, 1),
      slider("outerRadius", "Outer", 1.3, 1.05, 2.5),
    ] },
    { name: "Flow", sliders: [
      slider("flowSpeed", "Flow rate", 0.05, 0, 1),
      slider("morph", "Morph", 0.13, 0, 0.45),
      slider("lobes", "Lobes", 3, 0, 12, 1),
      slider("turbulence", "Turbulence", 0.45, 0, 1),
      slider("twist", "Twist", 0.4, -2, 2),
      slider("aspect", "Aspect", 1, 0.5, 2),
      slider("tilt", "Tilt", 0, 0, 75, 1),
    ] },
    { name: "Light", sliders: [
      slider("sparkle", "Sparkle", 0.05, 0, 1),
      slider("glow", "Glow", 0.4, 0, 2),
      slider("intensity", "Intensity", 1, 0, 3),
    ] },
  ],
  variants: [
    { name: "Tide", colors: ["#2f6fe0", "#b8f3ff"], background: "#070c17" },
    { name: "Orbit", colors: ["#9a24fe", "#ffebff"], background: "#110622",
      values: { tilt: 52, rings: 11, morph: 0.03, aspect: 1.3 } },
    { name: "Nova", colors: ["#dc1457", "#ffdf63"], background: "#13040c",
      shape: "Inward", values: { lobes: 5, flowSpeed: 0.4, glow: 0.76, morph: 0.26 } },
    { name: "Ink", colors: ["#132a77", "#117ca0"], background: "#f0f3ff",
      values: { sparkle: 0, dust: 0.04, intensity: 0.7 } },
  ],
});
