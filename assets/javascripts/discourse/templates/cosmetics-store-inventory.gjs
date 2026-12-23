import CosmeticsStoreInventory from "../components/cosmetics-store-inventory.gjs";

<template>
  <CosmeticsStoreInventory
    @inventory={{@model.inventory}}
    @viewer={{@model.viewer}}
  />
</template>
