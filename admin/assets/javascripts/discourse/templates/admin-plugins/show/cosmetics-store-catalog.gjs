
import DButton from "discourse/ui-kit/d-button";
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import { i18n } from "discourse-i18n";
import CosmeticsStoreAuditAdmin from "discourse/plugins/discourse-user-cosmetics-store/admin/components/cosmetics-store-audit-admin";
import CosmeticsStoreHealthAdmin from "discourse/plugins/discourse-user-cosmetics-store/admin/components/cosmetics-store-health-admin";

export default <template>
    <div class="admin-config-page__main-area">
      <DPageSubheader
        @descriptionLabel={{i18n "discourse_cosmetics_store.admin.overview_description"}}
        @titleLabel={{i18n "discourse_cosmetics_store.admin.overview"}}
      >
        <:actions as |actions|>
          <actions.Wrapped>
            <DButton
              class="btn-default d-page-action-button"
              rel="noopener noreferrer"
              target="_blank"
              @href="/store"
              @icon="up-right-from-square"
              @label="discourse_cosmetics_store.admin.open_store"
            />
          </actions.Wrapped>
        </:actions>
      </DPageSubheader>

      <CosmeticsStoreHealthAdmin @health={{@controller.model.health}} />
      <CosmeticsStoreAuditAdmin @entries={{@controller.model.audit_log}} />
    </div>
  </template>;
