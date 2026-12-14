# Skathi Shader Gallery

A native Vue and Skathi desktop gallery with 13 CSS shaders, two WebGPU shaders and 68 presets. Each shader has a single Slang source file.

## Run on Windows

Install Bun 1.4 or newer, then run

```sh
bun install
bun run dev
```

Select a tile to edit it. Hover a preset to animate its thumbnail. Use **Pause**, adjust **Speed**, or open the expanded preview and press Escape to return. **Reset** restores the selected preset. The gallery starts paused when the system requests reduced motion.

## Star on Skathi GPU

Open **Star** and drag the disk horizontally to change longitude or vertically to tilt its axis. Pause to inspect the moving surface. **Sun · G2**, **Class A** and **Class K** use 5772 K, 9700 K and 4440 K respectively. **Green WD** switches to a separate spectral model. **White light** shows the Sun with the color boost off. **Flare** frames a close view of the limb.

[Star](src/shaders/star.slang) uses [Skathi's GPU shader pipeline](https://skathi.land/guides/gpu-shaders/). The [TypeScript player](src/shaders/star-player.ts) uses the [shared renderer](src/shaders/gpu-player.ts) to load the compiled shader through `skathi:gpu`. Skathi supplies the typed parameter writer, pipeline layout and named bindings. Star and Pulsar share a single device. Each shader reuses its pipelines across previews.

To see the atmosphere in motion, choose **Flare** and set **Rotation** to zero. The active region stays in view while the loops rise and plasma flows down both legs. [NASA's SDO observations of coronal rain](https://svs.gsfc.nasa.gov/11168/) inspired the motion. The magnetic field and plasma are procedural approximations.

Choose **CME** for a side view of a coronal mass ejection. To step through the eruption, pause playback, press **Reset** and change **CME phase** from 0.18 (lift-off) through 0.36 (stretching) to 0.44 (detachment). **Offset X** leaves room for the expanding front. At **Speed** 1 the main source erupts every 18 seconds, with smaller events at three other active regions.

The bright compression front, dim cavity and twisted core follow the [three-part structure seen in coronagraph observations](https://stereo-ssc.nascom.nasa.gov/cor1/docs/Xie_apj_2021.pdf#page=1). A faint pulse spreads across the disk from the launch site, inspired by [SDO observations of coronal waves](https://science.nasa.gov/svs/super-hot-tsunami/). The animation compresses the timescale and uses prescribed plasma paths.

| Atmosphere control | Effect |
| --- | --- |
| Corona | Brightness of the surrounding gas, including the streamers and spicules |
| Streamers | Structure in the outer wind and the low canopy of closed loops |
| Spicules | Fine jets along the edge of the disk |
| Prominences | Emission and absorption by plasma above the paired spots, independent of **Corona** |
| Loop height | Height of the arches above their fixed roots |
| Coronal rain | Bright condensations that accelerate back toward the surface |
| Ejections | Strength of the flash, wave, expanding shell and filaments. Zero disables them independently of **Corona** and **Prominences** |
| CME reach | Distance travelled by the cloud and the resulting expansion |
| CME phase | Time offset in cycles, adjustable during playback or while paused |

The GPU integrates the corona along the line of sight at half resolution. Each ejection adds light and cavity depth to the two spare channels of that texture, sampling only the moving volume. A separate pass projects short sections of the magnetic arches, ejecta and wake as overlapping ellipses, accumulating light and optical depth at full resolution. The surface pass combines these layers with the photosphere, hiding material behind the disk. Bloom reuses the corona texture after composition. All passes retain linear HDR values until the display transform.

**Speed** controls time. **Rotation** changes the spin rate independently, so setting it to zero holds the longitude while convection and eruptions continue. Selecting a preset or pressing **Reset** restarts that view. With GPU timestamp support, the toolbar reports the cost of the preview passes in milliseconds. Hover the readout for a breakdown.

**Color boost** controls the artistic treatment of the plasma. Set it to zero for the normalized continuum colors. The shader integrates Planck radiance over 40 wavelengths using [analytic fits to the CIE 1931 observer](https://jcgt.org/published/0002/02/01/) and uses [power-2 limb darkening](https://arxiv.org/abs/2206.11098). The class temperatures follow the [Pecaut and Mamajek dwarf sequence](https://www.pas.rochester.edu/~emamajek/EEM_dwarf_UBVIJHK_colors_Teff.txt). The rotation rates, magnetic structures, convection and gravity darkening are illustrative. Disk size and brightness are normalized for viewing.

The **DZ · J1330+6435** model approximates the center and limb colors reported by [Hollands et al.](https://doi.org/10.1093/rasti/rzag069). To compare with the published disk-center color, choose **Green WD**, keep 4240 K and unit exposure, and set **Color boost**, **Bloom**, **Corona**, **Activity** and **Granulation** to zero. The center should read approximately `#D0FFB4`. Switch **Spectrum** to **Blackbody** at the same temperature to see the warmer continuum.

### Reuse Star

Save **Copy Slang** as `src/shaders/star.slang` and **Copy TS** as `src/shaders/star-player.ts` in another Skathi app. The exported TypeScript includes a `mountStar` helper with the current settings and playback state. Call `const player = await mountStar(canvas)` after mounting a canvas with a CSS width and height. Call `player.destroy()` on unmount. Skathi generates the shader declarations during the build.

## Pulsar on Skathi GPU

Open **Pulsar → Beacon** for a rotating neutron star. Drag horizontally to shift **Phase** and vertically to rotate the view. **Period (s)** gives the time for one displayed rotation at **Speed** 1. The animation slows the spin and compresses the distances between the star, magnetic field and surrounding wind.

The [Slang shader](src/shaders/pulsar.slang) models the [lighthouse effect](https://svs.gsfc.nasa.gov/20136/). **Obliquity** sets the angle between the magnetic and spin axes. **Inclination** measures the observer's angle from the spin axis. The pulse follows the alignment of either magnetic pole with the observer. **Beam angle** controls the cone half-angle in degrees. **Pulse** adjusts the extra light during a crossing.

| Preset | What to look for |
| --- | --- |
| Beacon | One close passage per rotation, with two opposing cones and a bright, rotating plasma sheet |
| Interpulse | Both poles cross the line of sight. Pause, reset and compare phases 0°, 90° and 180°. Change **Inclination** to 30° to miss both beams |
| Dipole | A diagram through both magnetic poles. Blue lines close back onto the star. Amber lines extend into the wind |
| Wind nebula | Expanding wisps in the spin equator, inspired by [Hubble observations of the Crab pulsar](https://science.nasa.gov/mission/hubble/science/science-behind-the-discoveries/hubble-pulsars/) |
| Polar cap | A close view of the hot spots and the curved surface |
| On axis | A beam directed at the observer at the start of playback |

### Light and magnetic geometry

The blue-white surface uses the Rayleigh–Jeans tail of a hot thermal spectrum. The polar caps receive extra heating. **Compactness** sets the ratio of Schwarzschild radius to stellar radius in [Beloborodov's light-bending approximation](https://arxiv.org/abs/astro-ph/0201117). Rays outside the apparent disk travel in straight lines. The shader approximates the magnetospheric continuum with a flat spectrum per unit frequency, inspired by [optical spectroscopy of Vela](https://arxiv.org/abs/0707.2036). **Surroundings → Gas color** affects only the nebula and wind wisps. The relative brightness of these components and the visible beam cones are illustrative.

**Field lines** adds a diagram to the scene. Only **Dipole** enables it by default. **Plasma** controls emission along the boundary between the closed and open field and in the current sheet farther out. **Particles** traces outward motion along open lines. These layers share a single geometry. See [Pétri's review of pulsar magnetospheres and winds](https://www.cambridge.org/core/journals/journal-of-plasma-physics/article/theory-of-pulsar-magnetosphere-and-wind/72D2F4DAE9EDD1D2EE5C924616D212AD) for the physical picture.

**Light cyl. (R*)** sets the light cylinder radius in stellar radii, independently of the slowed playback period. For real-time rendering, the shader approximates field opening with a [potential dipole and a spherical source surface](https://arxiv.org/abs/1012.4799) at `S = 0.9 R_L`. For `x = min(r/S, 1)` and magnetic colatitude θ, each line has constant flux `Ψ = (2/x + x²) sin²(θ) / 3`. Lines with `Ψ > 1` close, lines with `Ψ < 1` escape, and `Ψ = 1` marks the boundary. **Sweepback** delays the orientation with distance. Set it to zero to inspect the untwisted field. This analytic approximation omits the self-consistent currents of a rotating plasma simulation.

### Reuse Pulsar

Save **Copy Slang** as `src/shaders/pulsar.slang` and **Copy TS** as `src/shaders/pulsar-player.ts` in a Skathi project. The TypeScript export includes the shared renderer and your current settings. Call `const player = await mountPulsar(canvas)` on a mounted, sized canvas and `player.destroy()` on unmount. Copy while playing to start the exported scene in motion. Both GPU exports honor reduced motion.

## Component shading

### Progress Gauge

Open **Components → Progress Gauge**. The **Health** preset starts at 72 on a 44–100 scale, so the knob points straight up at the midpoint of the 240° arc. It uses 35 tick intervals, medium size and the default tone. **Zones** and **Demo** start off.

Change **Value** to see the arc, knob and number spring together. **Zones** changes the accent at 40% and 70% of the range when **Tone** is **Default**. Set **Ticks** to zero to hide the ring or **Delta** to zero to hide the change badge. **Demo** cycles through sample readings until you edit the reading or switch it off. **Processor**, **Credit** and **Storage** show units, deltas, zones and light mode.

To reuse the gauge in a Skathi project, copy [ProgressGauge.vue](src/components/ProgressGauge.vue) and [shaders/progress-gauge.slang](shaders/progress-gauge.slang). **Copy Vue** sets the current controls as the component defaults. **Copy Slang** exports the dial shader. **Copy CSS** gives the dial's static shading declaration. Its first argument is the percentage of the range.

```vue
<script setup lang="ts">
import { ref } from "vue";
import ProgressGauge from "./ProgressGauge.vue";

const reading = ref(72);
</script>

<template>
  <ProgressGauge :value="reading" :min="44" :max="100" :ticks="35" label="Health score" />
</template>
```

With `zones` enabled and the default tone, `@zonechange` receives `{ from, zone }` as the reading crosses a threshold. Each zone is `bad`, `mid` or `good`.

### Glass Slider

Open **Components → Glass Slider**. The gallery starts at 65 on a 0–100 scale. The demo changes a local value and leaves system audio alone. Drag anywhere on the track. The number changes immediately and the fill follows with a short bounce. Pull past either end to stretch the track by up to 44 px. Release it to spring back. Reduced motion keeps the fill in sync and turns off stretching and transitions.

In **Range**, set **Min** and **Max**, then enable **Stepped** to snap to 2–40 equal intervals. For example, a range from −1 to 1 with eight steps moves in increments of 0.25. Arrow keys move one step, or 1% of the range in continuous mode. Shift with an arrow and Page Up or Page Down move ten increments. Home and End jump to the limits. **Decimals** controls displayed precision. Auto uses the range and step size.

Toggle **Show value**, **Disabled** or **Full width** to check different layouts. The dots thin out on narrow tracks and fade near the text and moving fill. Set **Dots** or **Glow** to zero to switch either effect off. **Frosted**, **Pearl**, **Lagoon** and **Dusk** demonstrate different shapes, tints and blur settings on the track and fill.

To reuse the slider, save **Copy Vue** as [GlassSlider.vue](src/components/GlassSlider.vue) and **Copy Slang** as [shaders/glass-slider.slang](shaders/glass-slider.slang) in the target Skathi project. The exported component includes the selected appearance, label, range, flags and starting value. Place it over a photo or gradient. The following example assumes the component is beside its parent.

```vue
<script setup lang="ts">
import { ref } from "vue";
import GlassSlider from "./GlassSlider.vue";

const gain = ref(0.25);
</script>

<template>
  <GlassSlider v-model="gain" label="Gain" :min="-1" :max="1" stepped :steps="8" :decimals="2" block />
</template>
```

Use `v-model` for a controlled slider or `:default-value` to initialize local state. User edits emit `input` and `change` with the numeric value. A surrounding form can reset the component. In Skathi 0.12.0, use the bound value in a submit handler because `new FormData(form)` is unavailable.

**Copy CSS** exports the track and fill rules for restyling an existing slider. The preview backdrop and its light or dark overlay stay in the gallery.

### Liquid Glass

Open **Components → Liquid Glass** to try [Liquid Plus](shaders/liquid-plus.slang) on a player, button or card. The player arrows switch animated backdrops. Pause the scene to inspect the refracted edge. Changing the glass preset keeps your selected component and scene.

**Frame Player** uses the upstream control bar settings. **Crystal**, **Frost** and **Obsidian** show different refraction, blur and contrast settings. **Copy CSS** exports the selected surface's tint, corners, border, quality and `--shading` declaration. Apply it to a component above visible content. The [example backdrops](src/scenes.ts) are only for preview.

The [Frame Player shader](https://github.com/frameplayer/frame-player/blob/v2/src-skathi/app/shaders/liquid-plus.slang) is bundled unchanged under **GPL-3.0-or-later**. See its [source and license notice](licenses/frame-player/NOTICE.md) and [full license](licenses/frame-player/LICENSE). The [MIT license](LICENSE) covers the gallery's original code.

## Animated effects

These are independent Skathi implementations inspired by the linked references. The palettes, alternate presets and procedural artwork are part of this collection.

| Slang file | What to try | Reference |
| --- | --- | --- |
| [Grain Gradient](shaders/grain-gradient.slang) | Switch shapes without replacing the palette. Add up to seven colors. | [Paper](https://shaders.paper.design/grain-gradient) |
| [Heatwave](shaders/heatwave.slang) | Move the heat source, hover and click to send a pulse. | [React Bits](https://reactbits.dev/backgrounds/heatwave) |
| [Line Spiral](shaders/line-spiral.slang) | Reverse the spin, adjust the layers and click to light the tunnel. | [React Bits](https://reactbits.dev/backgrounds/line-spiral) |
| [Neon Glyphs](shaders/neon-glyphs.slang) | Change the character set, perspective and depth of the field. | [React Bits](https://reactbits.dev/backgrounds/neon-glyphs) |
| [Neon Logo](shaders/neon-logo.slang) | Type a word and move the pointer through it. | [React Bits](https://reactbits.dev/animations/neon-logo) |
| [Crystalized Ball](shaders/crystalized-ball.slang) | Move the cursor through the glass to stir the particles. | [React Bits](https://reactbits.dev/animations/crystalized-ball) |
| [Holo Card](shaders/holo-card.slang) | Tilt the alpine print with the pointer and change its foil finish. | [React Bits](https://reactbits.dev/components/holo-card) |
| [Laser Flow](shaders/laser-flow.slang) | Steer the beam and switch between a panel, horizon and twin beams. | [React Bits](https://reactbits.dev/animations/laser-flow) |
| [Sticker Peel](shaders/sticker-peel.slang) | Hover near an edge to peel it. Drag the center and release to throw it. | [React Bits](https://reactbits.dev/animations/sticker-peel) |
| [Ring Field](shaders/ring-field.slang) | Reverse the flow, tilt the rings and click to displace the dust. | [React Bits Pro](https://pro.reactbits.dev/docs/components/ring-field?browse=components) |

## Use a CSS effect in another Skathi app

1. Choose **Copy Slang** and save the source in your app's `shaders/` directory using the displayed file name.
2. Choose **Copy CSS** and paste the declarations into the rule for an element with a nonzero size. The following example uses [grain-gradient.slang](shaders/grain-gradient.slang).

```css
.hero {
  height: 360px;
  background-color: #000000;
  --shading: grain-gradient(#7300ff, #eba8ff, #00bfff, #2a00ff, #000000, 0, 1, 1, 0.5, 0.5, 0.25, 0, 0, 0, -1, -1, -1);
}
```

3. Run `bun run check` or rebuild the app. Skathi compiles files under `shaders/` and registers their [CSS signatures](https://skathi.land/guides/shader-library/). For animated effects, copying while paused sets speed to zero. Liquid Glass has no clock of its own.

Neon Logo reads the element's alpha with `[SkContent]`. Give it text, an SVG or an image on a transparent background. The gallery uses [ShaderView.vue](src/ShaderView.vue) to size the text.

Time and hover run in the shader. For click waves or sticker throwing, reuse [useGesture.ts](src/useGesture.ts) and the [argument mapping](src/shaders/define.ts). The copied CSS starts with no pending gesture.

## Development

```sh
bun run typecheck
bun run check
bun test
bun run build
```

The [native tests](tests/gallery.test.js) build and launch the debug executable, compare rendered frames, exercise the controls and verify CSS, Slang, Vue, JS and HTML exports without changing the system clipboard. The Windows debug build is written to `dist/debug/`.

To add an effect, put one `[SkEffect]` struct in `shaders/<id>.slang`. Register its presets and controls in [the catalog](src/gallery.ts). Keep the CSS argument order aligned with the Slang fields. Use [defineEffect](src/shaders/define.ts) for the common layout or supply a serializer like [Grain Gradient](src/shaders/grain-gradient.ts).

For component shading, supply a `surface` function like [Liquid Glass](src/shaders/liquid-plus.ts). This adds the entry to the Components filter and applies its styles to the controls in [ComponentScene.vue](src/ComponentScene.vue). The same declarations feed Copy CSS.

Record missing library features and workarounds in [Skathi shader standard library gaps](docs/skathi-std-gaps.md).
