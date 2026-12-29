# Liquid Glass on iPhone: what Apple says

Read on 26 December 2026. Wording is ours; pages were read through a tool that
condenses them, so open the link before quoting one. **(S)** marks a claim taken
from a search summary only: the page itself was not opened.

Current system: iOS 27 shipped 14 September 2026; 27.3.1 on 21 December
([releases](https://developer.apple.com/news/releases/)).

Short names: HIG = `developer.apple.com/design/human-interface-guidelines/`.
219 is [Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/),
356 is [New design system](https://developer.apple.com/videos/play/wwdc2025/356/),
284 is [UIKit, new design](https://developer.apple.com/videos/play/wwdc2025/284/),
323 is [SwiftUI, new design](https://developer.apple.com/videos/play/wwdc2025/323/),
adopt is [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass).

## Where it goes

- A layer for controls and navigation above content. Not in the content layer;
  the exception is a switch or slider while it is being used. Use it sparingly
  on custom controls ([materials](https://developer.apple.com/design/human-interface-guidelines/materials)).
- No glass on glass: what sits on glass is a fill or vibrancy. At rest, content
  should not collide with glass: move or scale the content ([219]).
- **Regular** is the default: blurs and adjusts luminosity; for anything with much
  text (alerts, popovers). **Clear** only over photo or video, with a 35% dark
  layer if what is behind is bright
  ([materials](https://developer.apple.com/design/human-interface-guidelines/materials)),
  and bold bright content on top. Never mix the two ([219]).
- Bars flip light or dark with what is behind them; menus and other large pieces
  do not. Larger pieces act thicker: deeper shadow, more scatter. Shadow grows
  over text, fades over a plain light ground ([219]).

## Colour

- Glass has no colour of its own. Symbols and text on small bars are one ink,
  dark over light and light over dark. Tint only a primary action or a status,
  and tint the background, not the symbol; not several controls
  ([color](https://developer.apple.com/design/human-interface-guidelines/color)).
- One or two prominent buttons per view at most
  ([buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)).

## Tab bar and search

- Floats over content. Do not hide or disable tabs; keep the number small
  ([tab-bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)).
- Shrinking on scroll is opt-in (`onScrollDown`); it comes back on scrolling the
  other way ([284]). With an accessory, the bar collapses into the current tab at
  the leading corner, the accessory moves into the middle, search sits trailing;
  a tap on the tab or a scroll to the top restores it
  ([tab-bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)).
- Search tab at the trailing end, two kinds: a normal tab opening a page with the
  field at top, or a separate button that opens the keyboard at once. Elsewhere:
  bottom toolbar (preferred, the field rises over the keyboard), top toolbar, or
  inline under the title for one list
  ([search-fields](https://developer.apple.com/design/human-interface-guidelines/search-fields),
  [WWDC26 search](https://developer.apple.com/videos/play/wwdc2026/292/)).
- iOS 27: any one tab can be "prominent", stays when the bar collapses
  ([UIKit 27](https://developer.apple.com/videos/play/wwdc2026/278/)).

## Top bars

- Symbol buttons that belong together share one glass shape; at most about three
  groups. A text button gets its own. One prominent action, trailing. Standard
  Back symbol, no word "Back". Titles under 15 characters
  ([toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars), [284]).
- Large title: 34 pt, 41 leading
  ([typography](https://developer.apple.com/design/human-interface-guidelines/typography));
  it scrolls with the content under the bar and becomes the small title ([284]).
- No solid bar background: a scroll edge effect instead, one per view, only where
  something floats. Soft fades and blurs; hard is denser with a defined edge
  ([scroll-views](https://developer.apple.com/design/human-interface-guidelines/scroll-views),
  [layout](https://developer.apple.com/design/human-interface-guidelines/layout)).
  On iOS 27 "automatic" has its own stronger look and no longer equals soft
  ([UIKit 27](https://developer.apple.com/videos/play/wwdc2026/278/)). Bars may
  also slide away on scroll (same source).

## Sheets, menus, keyboard

- Sheets have a larger radius; a half sheet is inset from the edges and turns
  more opaque as it is pulled to full height ([adopt]), where it is opaque and
  meets the edge ([323]). Cancel leading, Done trailing; grabber if resizable;
  medium detent is about half
  ([sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)).
- A menu opens out of the button that was touched ([219]). An action sheet also
  springs from its source ([356]); destructive on top, Cancel at the bottom
  ([action-sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets)).
- Menu icons: all in a group or none; optional top row of 4 icons, or 3 with
  labels ([menus](https://developer.apple.com/design/human-interface-guidelines/menus)).
  Context menu: preview lifts, screen dims, destructive last, about three groups
  ([context-menus](https://developer.apple.com/design/human-interface-guidelines/context-menus)).
- Controls above the keyboard sit on glass if the app uses glass elsewhere, placed
  by the keyboard layout guide
  ([virtual-keyboards](https://developer.apple.com/design/human-interface-guidelines/virtual-keyboards)).
  A custom bottom input bar can take the scroll edge effect ([284]).

## Corners, sizes

- Three shapes: fixed radius; capsule (radius is half the height); concentric
  (parent's radius minus the padding). At the iPhone's screen edge: a capsule with
  extra margin ([356]). Apple gives no radius numbers.
- Touch target 44 by 44 pt (28 minimum); about 12 pt around a bezelled control,
  24 pt around a bare one. Contrast 4.5:1 up to 17 pt, 3:1 from 18 pt or bold
  ([accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)).

## Movement

- Appears by bending light in, not by fading. On touch it flexes like gel and
  lights from under the finger, spreading to neighbouring glass; menus morph from
  their button ([219]). Interactive glass scales, bounces, shimmers ([323]).
  Trackpad response is quieter
  ([motion](https://developer.apple.com/design/human-interface-guidelines/motion)).
  No durations or curves are published.

## Accessibility settings

- Reduce Transparency: frostier, hides more behind. Increase Contrast: mostly
  black or white with a contrasting border. Reduce Motion: weaker effects, no
  elasticity ([219]).
- Reduce Motion also: tighter springs, follow the finger, fades instead of
  slides, no animating into or out of blur
  ([accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)).

## What changed after the complaints

- iOS 26 betas reduced transparency before release (S,
  [GSMArena](https://m.gsmarena.com/the_latest_ios_261_beta_lets_you_tone_down_the_liquid_glass-amp-69987.php)).
- iOS 26.1 added a choice of Clear or Tinted (more opaque) (S,
  [Apple Support](https://support.apple.com/en-us/123075)).
- iOS 27: stronger diffusion, a darkened edge, brighter highlights, and a slider
  from ultra clear to fully tinted; apps get it without rebuilding
  ([keynote](https://developer.apple.com/videos/play/wwdc2026/101/),
  [State of the Union](https://developer.apple.com/videos/play/wwdc2026/102/)).
  The slider is at Settings, Appearance, Liquid Glass, and is unavailable while
  Reduce Transparency or Increase Contrast is on (S,
  [iPhone guide](https://support.apple.com/en-is/guide/iphone/iphd6804774e/ios)).
- The opt-out (`UIDesignRequiresCompatibility`) is ignored in builds for iOS 27
  or later ([docs](https://developer.apple.com/documentation/bundleresources/information-property-list/uidesignrequirescompatibility)).
  The upload minimum is still the iOS 26 SDK
  ([requirements](https://developer.apple.com/news/upcoming-requirements/)).

## App icons

- 1024 px square layers, background plus foreground, unmasked; hard edges. Looks:
  default, dark, clear light, clear dark, tinted light, tinted dark; missing ones
  are generated. A flat bitmap is split into two layers automatically. Built in
  Icon Composer
  ([app-icons](https://developer.apple.com/design/human-interface-guidelines/app-icons)).

## A new shape of iPhone

- iPhone Duo (folding): on the outer display, and inside in landscape, toolbars
  and tab bar move to the side. No point sizes given
  ([HIG](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)).

## Messengers that took it up

- Slack: search in the tab bar, composer, conversation headers, create and channel
  menus; it dropped capsule and gradient header ideas, partly for contrast
  ([Apple session](https://developer.apple.com/videos/play/meet-with-apple/255/)).
- Telegram iOS: glass across the app, 3 January 2026; effects can be turned down
  under Power Saving
  ([Telegram](https://telegram.org/blog/new-design-ai-summaries)). It began as
  Telegram's own drawing, not Apple's (S,
  [9to5Mac](https://9to5mac.com/2025/10/13/telegram-adopts-a-liquid-glass-like-design-no-ios-26-required/)).
- WhatsApp: tab bar, navigation bar, floating composer, message menu, rolled out
  in stages through 2026; one tracker also says message bubbles (S,
  [WABetaInfo](https://wabetainfo.com/whatsapp-is-widely-rolling-out-the-full-liquid-glass-experience/)).
  In December a one-container composer was in beta (S,
  [9to5Mac](https://9to5mac.com/2026/12/18/whatsapp-is-testing-a-welcome-redesign-of-its-chat-bar-on-ios/)).
- Signal: glass playback controls in the media viewer, a beta note (S,
  [forum](https://community.signalusers.org/t/beta-feedback-for-the-upcoming-ios-7-90-release/73771)).

## For our web prototype

- Safari does not apply SVG `url()` filters inside `backdrop-filter`, so true
  bending of light is not available there (S,
  [WebKit bug](https://bugs.webkit.org/show_bug.cgi?id=245510)).
- Not confirmed: that Safari reports `prefers-reduced-transparency`. Do not let
  the solid fallback depend on that query alone until tried on an iPhone.

## Could not confirm

- Sizes of the glass tab bar, bar buttons, sheet radius or inset; blur radius;
  animation timing. Apple's pages read here give none.
- What exactly iOS 26 betas changed, beta by beta.
- A deadline for building with the iOS 27 SDK.
- Viber, Discord, Messenger: nothing found.
- `www.apple.com`, `support.apple.com`, `9to5mac.com` and `wabetainfo.com` did not
  resolve from this session (outside its allowed network); left alone.
- The HIG's ordinary pages give only a title to the reader; the text came from the
  data file each page itself loads
  (`developer.apple.com/tutorials/data/.../<page>.json`).
