<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref } from "vue";
import { shaderStyle, type Gesture, type Settings, type GalleryItem } from "./gallery";
import GpuView from "./GpuView.vue";
import type { GpuTimes } from "skathi:gpu";
import type { Demo } from "./scenes";
import ComponentScene from "./ComponentScene.vue";

const props = defineProps<{
  shader: GalleryItem;
  settings: Settings;
  paused: boolean;
  gesture?: Gesture;
  demo?: Demo;
}>();
defineEmits<{ toggle: []; timing: [times: GpuTimes] }>();

const paint = computed(() => props.shader.webgpu ? {} : shaderStyle(props.shader, props.settings, props.paused, props.gesture));
const host = ref<HTMLElement>();
const size = ref({ width: 0, height: 0 });
let observer: ResizeObserver | undefined;

onMounted(() => {
  if (!host.value || props.settings.text === undefined) return;
  observer = new ResizeObserver(([entry]) => { size.value = entry.contentRect; });
  observer.observe(host.value);
});
onUnmounted(() => observer?.disconnect());
</script>

<template>
  <GpuView v-if="shader.webgpu" :shader="shader" :settings="settings" :paused="paused"
    :interactive="!!demo" @timing="$emit('timing', $event)" />
  <ComponentScene
    v-else-if="shader.surface" :surface="paint" :paused="paused" :demo="demo" :settings="settings"
    :slider="shader.slider" @toggle="$emit('toggle')"
  />
  <div v-else ref="host" :style="paint">
    <div v-if="settings.text !== undefined" class="logo-text" :style="{
      fontSize: Math.min(size.height * 0.53, size.width * 1.24 / Math.max(1, settings.text.length)) + 'px',
    }">{{ settings.text }}</div>
  </div>
</template>

<style>
.logo-text {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 100%;
  height: 100%;
  font-weight: 900;
  line-height: 1;
  white-space: nowrap;
  color: #ffffff;
  pointer-events: none;
}
</style>
