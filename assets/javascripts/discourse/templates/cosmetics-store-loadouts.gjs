import CosmeticsStoreLoadouts from "../components/cosmetics-store-loadouts.gjs";

<template>
  <CosmeticsStoreLoadouts
    @loadouts={{@model.loadouts}}
    @viewer={{@model.viewer}}
  />
</template>
