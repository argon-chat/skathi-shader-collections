<script setup lang="ts">
import { computed } from "vue";
import { scenes, type Demo } from "./scenes";
import type { Settings, Shader } from "./gallery";
import { sliderProps } from "./shaders/glass-slider";
import GlassSlider from "./components/GlassSlider.vue";
import GaugePreview from "./GaugePreview.vue";
import Icon from "./Icon.vue";

const props = defineProps<{
  surface: Record<string, string>;
  paused: boolean;
  demo?: Demo;
  settings: Settings;
  slider?: Shader["slider"];
}>();
defineEmits<{ toggle: [] }>();

const index = computed(() => Math.max(0, scenes.findIndex(scene => scene.name === props.demo?.scene)));
const active = computed(() => scenes[index.value]);

function step(delta: number) {
  if (props.demo) props.demo.scene = scenes[(index.value + delta + scenes.length) % scenes.length].name;
}
</script>

<template>
  <div class="scene" :style="{
    backgroundColor: active.settings.background,
    '--shading': active.shader.shading(active.settings, paused),
  }">
    <GaugePreview v-if="settings.gauge" :surface="surface" :settings="settings" :paused="paused" :thumbnail="!demo" />
    <div v-else-if="slider" class="slider-stage" :class="{ daylight: settings.values.theme }">
      <GlassSlider
        v-model="settings.values.value" class="sample-surface" v-bind="sliderProps(settings)"
        :style="surface" :fill-style="slider.fill(settings)" :thumbnail="!demo"
      />
    </div>
    <!-- A thumbnail sits inside a gallery button and must not nest controls. -->
    <div v-else-if="!demo" class="sample-surface mini-player" :style="surface" aria-hidden="true">
      <Icon name="previous" /><Icon :name="paused ? 'play' : 'pause'" /><Icon name="next" />
    </div>
    <button
      v-else-if="demo.layout === 'Button'" class="sample-surface scene-button" :style="surface"
      @click="$emit('toggle')"
    >
      <Icon :name="paused ? 'play' : 'pause'" />{{ paused ? "Play animation" : "Pause animation" }}
    </button>
    <div v-else class="sample-surface scene-player" :class="{ 'scene-card': demo.layout === 'Card' }" :style="surface">
      <div class="soundwave" aria-hidden="true">
        <span v-for="(height, i) in [24, 50, 76, 43, 95, 64, 37, 68, 46, 22]" :key="i" :style="{ height: height + '%' }"></span>
      </div>
      <div class="scene-info">
        <span class="scene-name">{{ active.name }}</span>
        <span class="scene-effect">{{ active.shader.name }}</span>
      </div>
      <div class="transport">
        <button title="Previous scene" aria-label="Previous scene" @click="step(-1)"><Icon name="previous" /></button>
        <button class="scene-play" :aria-label="paused ? 'Play scene' : 'Pause scene'" @click="$emit('toggle')">
          <Icon :name="paused ? 'play' : 'pause'" />
        </button>
        <button title="Next scene" aria-label="Next scene" @click="step(1)"><Icon name="next" /></button>
      </div>
    </div>
  </div>
</template>

<style>
.scene { position: relative; }
.slider-stage {
  position: absolute;
  inset: 0;
  border-radius: inherit;
  padding: 0 8%;
  display: flex;
  align-items: center;
  justify-content: center;
  background-color: #0000006b;
}
.slider-stage.daylight { background: linear-gradient(180deg, #ffffff0f, #ffffff24); }
.strip .glass-slider { max-height: 48%; }
.strip .glass-slider .gs-row, .strip .glass-slider .gs-pips { inset: 0 9px; }
.strip .glass-slider .gs-row { font-size: 11px; }
@media (max-width: 1030px) {
  .strip .glass-slider .gs-row { font-size: 9px; }
  .strip .glass-slider .gs-pips { display: none; }
}
.scene, .sample-surface, .soundwave, .transport {
  display: flex;
  align-items: center;
  justify-content: center;
}
.sample-surface:not(.glass-slider):not(.gauge-dial) {
  flex-shrink: 0;
  color: #fff;
  box-shadow: 0 12px 30px #03031c30;
}
.scene-player {
  width: 440px;
  max-width: 90%;
  padding: 22px 24px;
  gap: 18px;
}
.soundwave {
  gap: 3px;
  height: 45px;
}
.soundwave span {
  width: 3px;
  background-color: #fff;
  border-radius: 6px;
}
.scene-info {
  display: flex;
  flex-direction: column;
  flex: 1;
  gap: 3px;
}
.scene-name { font-size: 21px; font-weight: 650; letter-spacing: -0.5px; }
.scene-effect { font-size: 14px; color: #ffffffd9; }
.transport { gap: 8px; }
.transport button {
  width: 40px;
  height: 40px;
  border-radius: 50%;
  color: #fff;
}
.transport button:hover { background-color: #ffffff29; }
.transport .scene-play {
  width: 48px;
  height: 48px;
  background-color: #fff;
  color: #1c1829;
}
.transport .scene-play:hover { background-color: #ffffffdf; }
.transport .icon, .scene-button .icon { width: 21px; height: 21px; }
.scene-card {
  flex-direction: column;
  width: 246px;
  max-height: 92%;
  gap: 16px;
}
.scene-card .scene-info { align-items: center; flex: 0 0 auto; }
.scene-card .soundwave { height: 64px; min-height: 0; gap: 5px; }
.scene-card .soundwave span { width: 5px; }
.scene-button {
  gap: 10px;
  padding: 19px 30px;
  font-size: 18px;
  font-weight: 600;
}
.scene-button:hover { color: #effaff; }
.transport button:active, .scene-button:active { transform: scale(0.96); }
.mini-player {
  width: 52%;
  height: 32%;
  gap: 24px;
  box-shadow: 0 5px 16px #03031c38;
}
.mini-player .icon { width: 22px; height: 22px; }
.strip .mini-player { width: 68%; height: 46%; gap: 12px; }
.strip .mini-player .icon { width: 15px; height: 15px; }
@media (max-width: 1040px) {
  .strip .mini-player { gap: 6px; }
  .strip .mini-player .icon { width: 12px; height: 12px; }
}
@media (max-width: 540px), (max-height: 600px) {
  .scene-player { padding: 15px; gap: 12px; }
  .scene-player .soundwave { gap: 2px; height: 34px; }
  .scene-player .soundwave span { width: 2px; }
  .transport { gap: 3px; }
  .transport .scene-play { width: 40px; height: 40px; }
}
</style>
