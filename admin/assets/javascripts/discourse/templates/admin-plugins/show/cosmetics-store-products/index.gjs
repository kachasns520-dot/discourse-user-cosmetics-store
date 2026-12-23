import DButton from "discourse/ui-kit/d-button";
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import { i18n } from "discourse-i18n";
import CosmeticsStoreProductsAdmin from "discourse/plugins/discourse-user-cosmetics-store/admin/components/cosmetics-store-products-admin";

const NEW_ROUTE = "adminPlugins.show.cosmetics-store-products.new";

export default <template>
  <div class="admin-config-page__main-area">
    <DPageSubheader
      @descriptionLabel={{i18n "discourse_cosmetics_store.admin.products_description"}}
      @titleLabel={{i18n "discourse_cosmetics_store.admin.products"}}
    >
      <:actions as |actions|>
        <actions.Wrapped>
          <DButton
            class="btn-primary"
            @icon="plus"
            @label="discourse_cosmetics_store.admin.product.add"
            @route={{NEW_ROUTE}}
          />
        </actions.Wrapped>
      </:actions>
    </DPageSubheader>

    <CosmeticsStoreProductsAdmin @model={{@controller.model}} />
  </div>
</template>;
