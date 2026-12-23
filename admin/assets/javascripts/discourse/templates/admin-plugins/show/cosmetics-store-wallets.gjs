
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import { i18n } from "discourse-i18n";
import CosmeticsStoreWalletsAdmin from "discourse/plugins/discourse-user-cosmetics-store/admin/components/cosmetics-store-wallets-admin";

export default <template>
    <div class="admin-config-page__main-area">
      <DPageSubheader
        @descriptionLabel={{i18n "discourse_cosmetics_store.admin.wallets_description"}}
        @titleLabel={{i18n "discourse_cosmetics_store.admin.wallets"}}
      />
      <CosmeticsStoreWalletsAdmin @model={{@controller.model}} />
    </div>
  </template>;
