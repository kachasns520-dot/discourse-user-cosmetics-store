import CosmeticsStoreActivity from "../components/cosmetics-store-activity.gjs";

<template>
  <CosmeticsStoreActivity
    @activity={{@model.activity}}
    @viewer={{@model.viewer}}
  />
</template>
