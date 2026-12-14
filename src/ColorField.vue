<script setup lang="ts">
const color = defineModel<string>({ required: true });
defineProps<{ label: string }>();

function commit(event: Event) {
  const input = event.target;
  if (!(input instanceof HTMLInputElement)) return;
  const hex = input.value.trim().replace(/^#/, "");
  if (/^[0-9a-f]{6}$/i.test(hex)) color.value = "#" + hex.toLowerCase();
  input.value = color.value;
}
</script>

<template>
  <div class="color-field">
    <input v-model="color" type="color" class="swatch" :aria-label="label" :title="label" />
    <input
      :value="color" :aria-label="label + ' hex'" type="text" class="hex"
      @blur="commit" @keydown.enter="commit"
    />
  </div>
</template>

<style>
.color-field {
  display: flex;
  min-width: 0;
  align-items: center;
  height: 36px;
  padding: 0 8px;
  gap: 9px;
  background: #232327;
  border: 1px solid #323238;
  border-radius: 7px;
}
.color-field:focus-within {
  border-color: #b6a0fa;
}
.swatch {
  width: 20px;
  height: 20px;
  padding: 0;
  border: none;
  border-radius: 5px;
  background: transparent;
  cursor: pointer;
}
.swatch::-webkit-color-swatch-wrapper {
  padding: 0;
}
.swatch::-webkit-color-swatch {
  border: 1px solid #ffffff20;
  border-radius: 5px;
}
.hex {
  flex: 1;
  width: 0;
  min-width: 0;
  height: 28px;
  border: none;
  padding: 0;
  background: transparent;
  color: #e4e3e9;
  font-family: var(--mono);
  font-size: 13px;
}
</style>
