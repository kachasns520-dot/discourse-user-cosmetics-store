import Component from "@glimmer/component";
import { trustHTML } from "@ember/template";
import { i18n } from "discourse-i18n";
import CosmeticsStoreProfileEffectLayers from "./cosmetics-store-profile-effect-layers.gjs";

const COLOR_PATTERN = /^(?:#[0-9a-f]{3,8}|(?:rgb|hsl)a?\([0-9\s.,%+/-]+\)|[a-z]+)$/i;

function safeColor(value, fallback) {
  const color = String(value || "").trim();
  return COLOR_PATTERN.test(color) ? color : fallback;
}

function nonNegativeNumber(value, fallback = 0) {
  const number = Number(value);

  return Number.isFinite(number) && number >= 0 ? number : fallback;
}

export default class CosmeticsStoreUserCardPreview extends Component {
  get items() {
    return this.args.product?.items ?? [];
  }

  get avatarFrame() {
    return this.itemFor("avatar_frame");
  }

  get avatarFrameUrl() {
    return this.avatarFrame?.image_url;
  }

  get nameplate() {
    return this.itemFor("nameplate");
  }

  get cardDecoration() {
    return this.itemFor("card_decoration");
  }

  get cardDecorationUrl() {
    return this.cardDecoration?.image_url;
  }

  get profileEffect() {
    return this.itemFor("profile_effect");
  }

  get profileEffectLayers() {
    return this.profileEffect?.layers ?? [];
  }

  get hasProfileEffectLayers() {
    return this.profileEffectLayers.length > 0;
  }

  get profileEffectUrl() {
    return this.profileEffect?.image_url;
  }

  get user() {
    return this.args.user ?? {};
  }

  get displayName() {
    return this.user.name || this.user.username || i18n("discourse_cosmetics_store.user_card_preview.fallback_name");
  }

  get username() {
    return this.user.username || i18n("discourse_cosmetics_store.user_card_preview.fallback_username");
  }

  get initial() {
    return this.displayName.trim().charAt(0).toLocaleUpperCase() || "S";
  }

  get avatarUrl() {
    return this.user.avatar_url;
  }

  get backgroundUrl() {
    return this.user.card_background_url || this.user.profile_background_url;
  }

  get bannerClass() {
    return `cstore-user-card-preview__banner${this.backgroundUrl ? "" : " is-default"}`;
  }

  get visualStyle() {
    const source = this.cardDecoration || this.nameplate || this.avatarFrame || this.profileEffect || {};
    const effect = this.profileEffect ?? {};
    const innerWidth = Math.max(
      nonNegativeNumber(effect.effect_inner_width ?? effect.inner_width, 1200),
      1,
    );
    const previewScale = 304 / innerWidth;
    const effectTopSpace =
      nonNegativeNumber(
        effect.effect_overflow_top ?? effect.overflow_top,
      ) * previewScale;
    const effectBottomSpace =
      nonNegativeNumber(
        effect.effect_overflow_bottom ?? effect.overflow_bottom,
      ) * previewScale;
    const effectSideSpace =
      nonNegativeNumber(
        effect.effect_overflow_horizontal ?? effect.overflow_horizontal,
      ) * previewScale;

    return trustHTML(
      `--cstore-user-card-from:${safeColor(source.gradient_from, "#5865f2")};` +
        `--cstore-user-card-to:${safeColor(source.gradient_to, "#eb459e")};` +
        `--cstore-user-card-glow:${safeColor(source.glow_color, "transparent")};` +
        `--cstore-user-card-effect-top-space:${effectTopSpace}px;` +
        `--cstore-user-card-effect-bottom-space:${effectBottomSpace}px;` +
        `--cstore-user-card-effect-side-space:${effectSideSpace}px`,
    );
  }

  itemFor(kind) {
    return this.items.find((item) => item.kind === kind);
  }

  <template>
    <div class="cstore-user-card-preview-host" style={{this.visualStyle}}>
      <CosmeticsStoreProfileEffectLayers
        @effect={{this.profileEffect}}
        @stackOrder="back"
      />

      <article aria-label={{i18n "discourse_cosmetics_store.user_card_preview.aria_label" name=this.displayName}} class="cstore-user-card-preview">
        <div class={{this.bannerClass}}>
          {{#if this.backgroundUrl}}
            <img alt="" loading="eager" src={{this.backgroundUrl}} />
          {{/if}}
        </div>

        <div class="cstore-user-card-preview__avatar-wrap">
          <span class="cstore-user-card-preview__avatar">
            {{#if this.avatarUrl}}
              <img alt="" loading="eager" src={{this.avatarUrl}} />
            {{else}}
              <b>{{this.initial}}</b>
            {{/if}}
          </span>
          {{#if this.avatarFrameUrl}}
            <img alt="" class="cstore-user-card-preview__avatar-frame" loading="eager" src={{this.avatarFrameUrl}} />
          {{/if}}
          <i class="cstore-user-card-preview__status" title={{i18n "discourse_cosmetics_store.user_card_preview.online"}}></i>
        </div>

        <div class="cstore-user-card-preview__body">
          <div class="cstore-user-card-preview__nameplate {{if this.nameplate 'has-nameplate'}}">
            {{#if this.nameplate.image_url}}
              <img alt="" loading="eager" src={{this.nameplate.image_url}} />
            {{/if}}
            <strong>{{this.displayName}}</strong>
          </div>
          <span class="cstore-user-card-preview__username">@{{this.username}}</span>

          <div class="cstore-user-card-preview__divider"></div>
          <small>{{i18n "discourse_cosmetics_store.user_card_preview.about"}}</small>
          <p>{{i18n "discourse_cosmetics_store.user_card_preview.tagline"}}</p>
          <small>{{i18n "discourse_cosmetics_store.user_card_preview.member_since"}}</small>
          <p>{{i18n "discourse_cosmetics_store.user_card_preview.member"}}</p>
          <div class="cstore-user-card-preview__message">{{i18n "discourse_cosmetics_store.user_card_preview.send_message" username=this.username}}</div>
        </div>

        {{#if this.cardDecorationUrl}}
          <img alt="" class="cstore-user-card-preview__decoration" loading="eager" src={{this.cardDecorationUrl}} />
        {{/if}}

        {{#unless this.hasProfileEffectLayers}}
          {{#if this.profileEffectUrl}}
            <img alt="" class="cstore-user-card-preview__legacy-effect" loading="eager" src={{this.profileEffectUrl}} />
          {{/if}}
        {{/unless}}
      </article>

      <CosmeticsStoreProfileEffectLayers
        @effect={{this.profileEffect}}
        @stackOrder="front"
      />
    </div>
  </template>
}
