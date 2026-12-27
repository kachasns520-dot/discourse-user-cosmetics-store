# frozen_string_literal: true

# name: discourse-user-cosmetics-store
# about: Native Orbs storefront, missions, and wallet integration for discourse-user-cosmetics.
# version: 2.1.4
# authors: dupless54
# url: https://github.com/dupless54/discourse-user-cosmetics-store
# required_version: 3.3.0

enabled_site_setting :discourse_cosmetics_store_enabled

register_asset "stylesheets/discourse-cosmetics-store.scss"
register_asset "stylesheets/discourse-cosmetics-store-native.scss"
register_asset "stylesheets/discourse-cosmetics-store-polish.scss"
register_asset "stylesheets/discourse-cosmetics-store-loadouts.scss"
register_asset "stylesheets/discourse-cosmetics-store-preview.scss"
register_asset "stylesheets/discourse-cosmetics-store-availability.scss"
register_asset "stylesheets/discourse-cosmetics-store-accessibility.scss"
register_asset "stylesheets/discourse-cosmetics-store-wardrobe.scss"
register_asset "stylesheets/discourse-cosmetics-store-activity.scss"
register_asset "stylesheets/discourse-cosmetics-store-mobile.scss"
register_asset "stylesheets/discourse-cosmetics-store-responsive-native.scss"
register_asset "stylesheets/discourse-cosmetics-store-navigation.scss"
register_asset "stylesheets/discourse-cosmetics-store-dialog-responsive.scss"

%w[cart-shopping check clock coins eye gift heart image palette paper-plane right-to-bracket ticket xmark].each do |icon|
  register_svg_icon icon
end

module ::DiscourseCosmeticsStore
  PLUGIN_NAME = "discourse-user-cosmetics-store"
  VERSION = "2.1.4"
  GIFT_NOTIFICATION_NAME = :cosmetics_store_gift
  GIFT_NOTIFICATION_TYPE = 12_001
  PENALTY_NOTIFICATION_NAME = :cosmetics_store_penalty
  PENALTY_NOTIFICATION_TYPE = 12_002

  def self.install_notification_type!(name, type)
    existing_id = Notification.types[name]
    existing_name = Notification.types[type]

    if (existing_id && existing_id != type) || (existing_name && existing_name != name)
      Rails.logger.error(
        "[#{PLUGIN_NAME}] notification type collision for #{name}=#{type}",
      )
      return false
    end

    Notification.types[name] = type
    true
  end

  def self.install_notification_types!
    gift_installed = install_notification_type!(GIFT_NOTIFICATION_NAME, GIFT_NOTIFICATION_TYPE)
    penalty_installed =
      install_notification_type!(PENALTY_NOTIFICATION_NAME, PENALTY_NOTIFICATION_TYPE)

    gift_installed && penalty_installed
  end

  def self.base_plugin_ready?
    return false unless defined?(::DiscourseUserCosmetics::Integration)
    if SiteSetting.respond_to?(:discourse_user_cosmetics_enabled) &&
         !SiteSetting.discourse_user_cosmetics_enabled
      return false
    end

    integration = ::DiscourseUserCosmetics::Integration
    return false unless integration.respond_to?(:contract_manifest)
    return false unless integration.contract_version == 1

    %i[ownership entitlements grants selections loadouts showcase].all? do |capability|
      integration.supports?(capability)
    end
  end

  def self.base_integration_ready?
    defined?(::DiscourseUserCosmetics::Integration) &&
      ::DiscourseUserCosmetics::Integration.respond_to?(:register_entitlement_provider) &&
      ::DiscourseUserCosmetics::Integration.respond_to?(:owned_item_ids) &&
      ::DiscourseUserCosmetics::Integration.respond_to?(:entitled_item_ids) &&
      ::DiscourseUserCosmetics::Integration.respond_to?(:grant!)
  end

  def self.base_plugin_name
    if defined?(::DiscourseUserCosmetics::PLUGIN_NAME)
      ::DiscourseUserCosmetics::PLUGIN_NAME
    else
      "discourse-user-cosmetics"
    end
  end

  def self.install_cosmetics_integration!
    return false unless base_plugin_ready?

    ::DiscourseUserCosmetics::Integration.register_entitlement_provider(PLUGIN_NAME) do |**kwargs|
      EntitlementProvider.call(**kwargs)
    end
    true
  end
end

after_initialize do
  Rails.application.config.filter_parameters += %i[
    identity_number
    address
    phone
    shopier_osb_password
    shopier_osb_username
    shopier_webhook_token
    stripe_secret_key
    stripe_webhook_secret
    paypal_client_secret
    paytr_merchant_key
    paytr_merchant_salt
    iyzico_secret_key
    shipy_api_key
  ]

  require_relative "app/models/discourse_cosmetics_store/product"
  require_relative "app/models/discourse_cosmetics_store/product_item"
  require_relative "app/models/discourse_cosmetics_store/wallet"
  require_relative "app/models/discourse_cosmetics_store/ledger_entry"
  require_relative "app/models/discourse_cosmetics_store/purchase"
  require_relative "app/models/discourse_cosmetics_store/gift"
  require_relative "app/models/discourse_cosmetics_store/mission"
  require_relative "app/models/discourse_cosmetics_store/mission_claim"
  require_relative "app/models/discourse_cosmetics_store/favorite"
  require_relative "app/models/discourse_cosmetics_store/orb_package"
  require_relative "app/models/discourse_cosmetics_store/payment"
  require_relative "app/models/discourse_cosmetics_store/payment_refund"
  require_relative "app/models/discourse_cosmetics_store/payment_event"
  require_relative "app/jobs/discourse_cosmetics_store/reconcile_wallets"
  require_relative "lib/discourse_cosmetics_store/catalog"
  require_relative "lib/discourse_cosmetics_store/entitlement_provider"
  require_relative "lib/discourse_cosmetics_store/wallet_service"
  require_relative "lib/discourse_cosmetics_store/purchase_service"
  require_relative "lib/discourse_cosmetics_store/gift_notification"
  require_relative "lib/discourse_cosmetics_store/penalty_notification"
  require_relative "lib/discourse_cosmetics_store/gift_service"
  require_relative "lib/discourse_cosmetics_store/mission_progress"
  require_relative "lib/discourse_cosmetics_store/mission_claim_service"
  require_relative "lib/discourse_cosmetics_store/payment_http"
  require_relative "lib/discourse_cosmetics_store/payment_providers"
  require_relative "lib/discourse_cosmetics_store/payment_service"
  require_relative "lib/discourse_cosmetics_store/payment_fulfillment_service"
  require_relative "lib/discourse_cosmetics_store/payment_refund_service"
  require_relative "lib/discourse_cosmetics_store/payment_event_service"
  require_relative "lib/discourse_cosmetics_store/admin_audit"
  require_relative "lib/discourse_cosmetics_store/admin_audit_hooks"
  require_relative "lib/discourse_cosmetics_store/seeder"
  require_relative "app/controllers/discourse_cosmetics_store/store_controller"
  require_relative "app/controllers/discourse_cosmetics_store/inventory_controller"
  require_relative "app/controllers/discourse_cosmetics_store/loadouts_controller"
  require_relative "app/controllers/discourse_cosmetics_store/preview_controller"
  require_relative "app/controllers/discourse_cosmetics_store/activity_controller"
  require_relative "app/controllers/discourse_cosmetics_store/history_controller"
  require_relative "app/controllers/discourse_cosmetics_store/admin_controller"
  require_relative "app/controllers/discourse_cosmetics_store/payments_controller"
  require_relative "app/controllers/discourse_cosmetics_store/payment_callbacks_controller"

  if DiscourseCosmeticsStore::AdminController.ancestors.exclude?(
       DiscourseCosmeticsStore::AdminAuditHooks
     )
    DiscourseCosmeticsStore::AdminController.prepend(DiscourseCosmeticsStore::AdminAuditHooks)
  end

  unless DiscourseCosmeticsStore.install_notification_types!
    Rails.logger.error(
      "[#{DiscourseCosmeticsStore::PLUGIN_NAME}] store notifications are disabled " \
        "because a notification type could not be registered.",
    )
  end

  unless DiscourseCosmeticsStore.install_cosmetics_integration!
    Rails.logger.error(
      "[#{DiscourseCosmeticsStore::PLUGIN_NAME}] #{DiscourseCosmeticsStore.base_plugin_name} " \
        "is missing or could not be loaded. The store will stay unavailable until the dependency is fixed.",
    )
  end

  Rails.application.reloader.to_prepare do
    DiscourseCosmeticsStore.install_cosmetics_integration!
  end

  add_admin_route(
    "discourse_cosmetics_store.admin.title",
    DiscourseCosmeticsStore::PLUGIN_NAME,
    { use_new_show_route: true },
  )

  Discourse::Application.routes.append do
    get "/store" => "list#latest"
    get "/store/browse" => "list#latest"
    get "/store/browse/:category" => "list#latest",
        constraints: { category: /avatar-frames|nameplates|card-decorations|profile-effects|bundles|items/ }
    get "/store/orbs" => "list#latest"
    get "/store/favorites" => "list#latest"
    get "/store/inventory" => "list#latest"
    get "/store/loadouts" => "list#latest"
    get "/store/preview" => "list#latest"
    get "/store/activity" => "list#latest"
    get "/store/history" => "list#latest"
    get "/store/collections" => "list#latest"
    get "/store/collections/:collection_slug" => "list#latest",
        constraints: { collection_slug: /[a-z0-9][a-z0-9\-]*/ }

    defaults format: :json do
      get "/cosmetics-store" => "discourse_cosmetics_store/store#index"
      get "/cosmetics-store/inventory" => "discourse_cosmetics_store/inventory#index"
      put "/cosmetics-store/inventory/:id/equip" => "discourse_cosmetics_store/inventory#equip",
          constraints: { id: /\d+/ }
      delete "/cosmetics-store/inventory/:kind/equip" => "discourse_cosmetics_store/inventory#unequip",
             constraints: { kind: /avatar_frame|nameplate|card_decoration|profile_effect/ }
      get "/cosmetics-store/loadouts" => "discourse_cosmetics_store/loadouts#index"
      post "/cosmetics-store/loadouts" => "discourse_cosmetics_store/loadouts#create"
      put "/cosmetics-store/loadouts/:id" => "discourse_cosmetics_store/loadouts#update",
          constraints: { id: /\d+/ }
      delete "/cosmetics-store/loadouts/:id" => "discourse_cosmetics_store/loadouts#destroy",
             constraints: { id: /\d+/ }
      post "/cosmetics-store/loadouts/:id/apply" => "discourse_cosmetics_store/loadouts#apply",
           constraints: { id: /\d+/ }
      get "/cosmetics-store/preview" => "discourse_cosmetics_store/preview#index"
      post "/cosmetics-store/preview/apply" => "discourse_cosmetics_store/preview#apply"
      get "/cosmetics-store/activity" => "discourse_cosmetics_store/activity#index"
      get "/cosmetics-store/history" => "discourse_cosmetics_store/history#index"
      post "/cosmetics-store/products/:id/purchase" => "discourse_cosmetics_store/store#purchase",
           constraints: { id: /\d+/ }
      post "/cosmetics-store/products/:id/gift" => "discourse_cosmetics_store/store#gift",
           constraints: { id: /\d+/ }
      put "/cosmetics-store/products/:id/favorite" => "discourse_cosmetics_store/store#favorite",
          constraints: { id: /\d+/ }
      delete "/cosmetics-store/products/:id/favorite" => "discourse_cosmetics_store/store#unfavorite",
             constraints: { id: /\d+/ }
      post "/cosmetics-store/missions/:id/claim" => "discourse_cosmetics_store/store#claim_mission",
           constraints: { id: /\d+/ }
      post "/cosmetics-store/payments" => "discourse_cosmetics_store/payments#create"
      get "/cosmetics-store/payments/:payment_token/status" => "discourse_cosmetics_store/payments#status",
          constraints: { payment_token: /[0-9a-f]{48}/ }
      get "/cosmetics-store/payments/:payment_token/return" => "discourse_cosmetics_store/payments#return_from_provider",
          constraints: { payment_token: /[0-9a-f]{48}/ }
      post "/cosmetics-store/webhooks/:provider" => "discourse_cosmetics_store/payment_callbacks#webhook",
           constraints: { provider: /stripe|paypal|shopier/ }
      post "/cosmetics-store/callbacks/:provider" => "discourse_cosmetics_store/payment_callbacks#callback",
           constraints: { provider: /paytr|iyzico|shipy|shopier-osb/ }

      scope "/admin/plugins/user-cosmetics-store", constraints: AdminConstraint.new do
        get "/catalog" => "discourse_cosmetics_store/admin#index"
        post "/products" => "discourse_cosmetics_store/admin#create_product"
        put "/products/:id" => "discourse_cosmetics_store/admin#update_product",
            constraints: { id: /\d+/ }
        delete "/products/:id" => "discourse_cosmetics_store/admin#destroy_product",
               constraints: { id: /\d+/ }
        post "/missions" => "discourse_cosmetics_store/admin#create_mission"
        put "/missions/:id" => "discourse_cosmetics_store/admin#update_mission",
            constraints: { id: /\d+/ }
        delete "/missions/:id" => "discourse_cosmetics_store/admin#destroy_mission",
               constraints: { id: /\d+/ }
        get "/wallet" => "discourse_cosmetics_store/admin#wallet"
        post "/wallet/adjust" => "discourse_cosmetics_store/admin#adjust_wallet"
        post "/orb-packages" => "discourse_cosmetics_store/admin#create_orb_package"
        put "/orb-packages/:id" => "discourse_cosmetics_store/admin#update_orb_package",
            constraints: { id: /\d+/ }
        delete "/orb-packages/:id" => "discourse_cosmetics_store/admin#destroy_orb_package",
               constraints: { id: /\d+/ }
        post "/payments/:payment_token/refund" => "discourse_cosmetics_store/admin#refund_payment",
             constraints: { payment_token: /[0-9a-f]{48}/ }
      end
    end
  end

  DiscourseCosmeticsStore::Seeder.seed_defaults!

  if defined?(::DiscourseWorkflows::NodeType) && respond_to?(:register_discourse_workflows_node)
    require_relative "lib/discourse_cosmetics_store/workflows/adjust_orbs"
    register_discourse_workflows_node(DiscourseCosmeticsStore::Workflows::AdjustOrbs)
  end
end
