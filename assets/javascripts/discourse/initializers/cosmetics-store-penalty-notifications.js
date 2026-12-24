import getURL from "discourse/lib/get-url";
import { withPluginApi } from "discourse/lib/plugin-api";
import { i18n } from "discourse-i18n";

export function penaltyNotificationRenderer(NotificationItemBase) {
  return class extends NotificationItemBase {
    get linkHref() {
      return getURL("/store/activity");
    }

    get linkTitle() {
      return i18n("discourse_cosmetics_store.activity.title");
    }

    get icon() {
      return "coins";
    }

    get description() {
      return i18n("discourse_cosmetics_store.notifications.penalty_description", {
        amount: this.notification.data.amount,
        reason: this.notification.data.reason,
        balance_after: this.notification.data.balance_after,
      });
    }
  };
}

export default {
  name: "cosmetics-store-penalty-notifications",

  initialize() {
    withPluginApi((api) => {
      if (!api.registerNotificationTypeRenderer) {
        return;
      }

      api.registerNotificationTypeRenderer(
        "cosmetics_store_penalty",
        penaltyNotificationRenderer
      );
    });
  },
};
