import Component from "@glimmer/component";
import { service } from "@ember/service";

const SUPPORT_URL = "https://buymeacoffee.com/erespawn";
const BANNER_URL =
  "https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png";

export default class CosmeticsStoreAdminSupportBanner extends Component {
  @service router;

  get showBanner() {
    return this.router.currentRouteName?.endsWith(
      "adminPlugins.show.settings"
    );
  }

  <template>
    {{#if this.showBanner}}
      <a
        aria-label="Support this project on Buy Me a Coffee"
        class="cstore-admin-support-banner"
        href={{SUPPORT_URL}}
        rel="noopener noreferrer"
        target="_blank"
      >
        <img
          alt="Buy Me a Coffee"
          height="49"
          loading="eager"
          src={{BANNER_URL}}
          width="174"
        />
      </a>
    {{/if}}
  </template>
}
