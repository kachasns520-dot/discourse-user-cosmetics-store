import Component from "@glimmer/component";
import { trustHTML } from "@ember/template";
import { i18n } from "discourse-i18n";
import { prefersReducedMotion } from "../lib/cosmetics-store-motion.js";
import CosmeticsStoreProfileEffectLayers from "./cosmetics-store-profile-effect-layers.gjs";

const MOTION_HEAVY_KINDS = new Set(["card_decoration", "profile_effect"]);
const I18N_PREFIX = "discourse_cosmetics_store.preview";

export default class CosmeticsStorePreview extends Component {
  get previewUser() {
    return this.args.previewUser ?? {};
  }

  get previewName() {
    return (
      this.previewUser.name ||
      this.previewUser.username ||
      i18n(`${I18N_PREFIX}.fallback_user`)
    );
  }

  get previewAvatarUrl() {
    return this.previewUser.avatar_url;
  }

  get previewItems() {
    const reduceMotion = prefersReducedMotion();

    return (this.args.product?.items || []).slice(0, 4).map((item) => ({
      ...item,
      hasEffectLayers: Array.isArray(item.layers) && item.layers.length > 0,
      showMotionAsset: !reduceMotion || !MOTION_HEAVY_KINDS.has(item.kind),
      visualStyle: trustHTML(
        `--cstore-from:${item.gradient_from || "#5865f2"};` +
          `--cstore-to:${item.gradient_to || "#eb459e"};` +
          `--cstore-glow:${item.glow_color || "transparent"}`,
      ),
    }));
  }

  get isBundle() {
    return this.args.product?.product_type === "bundle";
  }

  get userCardLabel() {
    return i18n(`${I18N_PREFIX}.user_card`);
  }

  get itemCountLabel() {
    return i18n(`${I18N_PREFIX}.item_count`, {
      count: this.args.product?.item_count ?? 0,
    });
  }

  <template>
    <div class="cstore-preview {{if this.isBundle 'cstore-preview--bundle' 'cstore-preview--single'}}">
      {{#if @product.preview_background_url}}
        <img alt="" class="cstore-preview__background" loading="lazy" src={{@product.preview_background_url}} />
      {{else if @product.card_image_url}}
        <img alt="" class="cstore-preview__background cstore-preview__background--card" loading="lazy" src={{@product.card_image_url}} />
      {{/if}}
      <div class="cstore-preview__surface">
        {{#each this.previewItems as |item|}}
          <div class="cstore-preview-item cstore-preview-item--{{item.kind}}" style={{item.visualStyle}} title={{item.name}}>
            {{#if (eq item.kind "avatar_frame")}}
              <span class="cstore-preview__avatar">
                {{#if this.previewAvatarUrl}}
                  <img alt="" class="cstore-preview__avatar-image" loading="eager" src={{this.previewAvatarUrl}} />
                {{else}}
                  <i></i>
                {{/if}}
              </span>
              {{#if item.image_url}}<img alt="" class="cstore-preview__frame" loading="lazy" src={{item.image_url}} />{{/if}}
            {{else if (eq item.kind "nameplate")}}
              <span class="cstore-preview__nameplate">
                {{#if item.image_url}}<img alt="" loading="lazy" src={{item.image_url}} />{{/if}}
                <b>{{this.previewName}}</b>
              </span>
            {{else if (eq item.kind "card_decoration")}}
              <span class="cstore-preview__card">
                {{#if item.showMotionAsset}}
                  {{#if item.image_url}}<img alt="" loading="lazy" src={{item.image_url}} />{{/if}}
                {{/if}}
                <i></i><b>{{this.userCardLabel}}</b>
              </span>
            {{else}}
              <span class="cstore-preview__effect">
                <CosmeticsStoreProfileEffectLayers
                  @effect={{item}}
                  @stackOrder="back"
                />
                <span class="cstore-preview__effect-card"><i></i></span>
                {{#unless item.hasEffectLayers}}
                  {{#if item.showMotionAsset}}
                    {{#if item.image_url}}<img alt="" class="cstore-preview__effect-legacy" loading="lazy" src={{item.image_url}} />{{/if}}
                  {{/if}}
                {{/unless}}
                <CosmeticsStoreProfileEffectLayers
                  @effect={{item}}
                  @stackOrder="front"
                />
              </span>
            {{/if}}
            {{#if this.isBundle}}<small>{{item.name}}</small>{{/if}}
          </div>
        {{/each}}
      </div>
      {{#if this.isBundle}}<span class="cstore-preview__count">{{this.itemCountLabel}}</span>{{/if}}
    </div>
  </template>
}
