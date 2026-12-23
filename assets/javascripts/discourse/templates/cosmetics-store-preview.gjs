import CosmeticsStorePreviewStudio from "../components/cosmetics-store-preview-studio.gjs";

<template>
  <CosmeticsStorePreviewStudio
    @items={{@model.items}}
    @selections={{@model.selections}}
    @viewer={{@model.viewer}}
  />
</template>
