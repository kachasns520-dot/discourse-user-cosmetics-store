import CosmeticsStoreBaseRoute from "./cosmetics-store-base.js";

export default class CosmeticsStoreHistoryRoute extends CosmeticsStoreBaseRoute {
  redirect() {
    this.replaceWith("cosmetics-store-activity");
  }
}
