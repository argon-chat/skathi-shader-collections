<script setup lang="ts">
import { onUnmounted, ref } from "vue";
import Icon from "./Icon.vue";

const props = defineProps<{ text?: string; file?: string; component?: () => string; caption?: string }>();
const feedback = ref("");
let timer: ReturnType<typeof setTimeout>;

async function copy() {
  clearTimeout(timer);
  try {
    let text = props.component?.() ?? props.text;
    if (props.file) {
      const source = await fetch(`shaders/${props.file}`);
      if (!source.ok) throw new Error("Cannot read source");
      text = await source.text();
    }
    if (!text) throw new Error("Nothing to copy");
    await navigator.clipboard.writeText(text);
    feedback.value = "Copied";
  } catch {
    feedback.value = "Copy failed";
  }
  timer = setTimeout(() => { feedback.value = ""; }, 1800);
}

onUnmounted(() => clearTimeout(timer));
</script>

<template>
  <button
    :class="component ? 'vue-copy' : file ? 'file-copy' : 'primary'"
    :title="caption ?? (component ? 'Copy Vue component with current settings' : file ? 'Copy ' + file : 'Copy the Skathi CSS declaration')"
    @click="copy"
  >
    <Icon :name="feedback === 'Copied' ? 'check' : file ? 'copy' : 'code'" />
    <span>{{ feedback || caption || (component ? "Copy Vue" : file ? "Copy Slang" : "Copy CSS") }}</span>
  </button>
</template>
