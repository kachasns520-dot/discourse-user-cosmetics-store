import CosmeticsStore from "../components/cosmetics-store.gjs";
import CosmeticsStoreCollectionProgress from "../components/cosmetics-store-collection-progress.gjs";

<template>
  <CosmeticsStore @model={{@model}} />
  <CosmeticsStoreCollectionProgress @model={{@model}} />
</template>
