# RevenueCat API v2: the calls that work, and the four that do not

Written from a full pass on 2026-12-19 that wired ten apps. Every rejection below
was a real 400 whose `message` named the missing property, so the shape is not a
guess. Auth header on every call: `Authorization: Bearer <developer secret key>`
(the developer key from the vault, never the project's public SDK key). Base
URL `https://api.revenuecat.com/v2`.

## The sequence, one call per line

    POST /projects                                        {"name": "<store app name>"}
    POST /projects/{p}/apps                                {"name":"<name> (Play)","type":"play_store","play_store":{"package_name":"com.roidnet.<id>"}}
    POST /projects/{p}/apps                                {"name":"<name> (App Store)","type":"app_store","app_store":{"bundle_id":"com.roidnet.<id>"}}
    POST /projects/{p}/entitlements                        {"lookup_key":"pro","display_name":"Pro"}
    POST /projects/{p}/products                            {"store_identifier":"pro_lifetime","app_id":"<play app id>","type":"non_consumable","display_name":"Pro lifetime","title":"Pro"}
    POST /projects/{p}/products                            {"store_identifier":"pro_lifetime","app_id":"<ios app id>","type":"non_consumable","display_name":"Pro lifetime","title":"Pro"}
    POST /projects/{p}/offerings                           {"lookup_key":"default","display_name":"Default"}
    POST /projects/{p}/offerings/{offering}/packages       {"lookup_key":"$rc_lifetime","display_name":"Pro lifetime"}
    POST /projects/{p}/packages/{package}/actions/attach_products   {"products":[{"product_id":"<id>","eligibility_criteria":"all"}, ...]}
    POST /projects/{p}/entitlements/{ent}/actions/attach_products   {"product_ids":["<id>", ...]}

Read back, and use these in the app builds:

    GET /projects/{p}/apps/{app}/public_api_keys           -> items[0].key = goog_… / appl_…

## The five shapes that were rejected, and why

    POST /projects/{p}/apps  {"type":"play_store","package_name":"…"}
      -> 400 "\"play_store\" is a required property"
      The store block is nested, not flattened: {"play_store":{"package_name":"…"}},
      and {"app_store":{"bundle_id":"…"}} for iOS.

    POST /projects/{p}/packages  {"offering_id":"…", …}
      -> 404
      Packages are not a project-level collection. They live under the offering:
      POST /projects/{p}/offerings/{offering}/packages.

    POST /projects/{p}/packages/{pkg}/actions/attach_products  {"product_id":"…"}
      -> 400 "\"products\" is a required property"
      It takes a list: {"products":[{"product_id":"…","eligibility_criteria":"all"}]}.

    POST /projects/{p}/entitlements/{ent}/actions/attach_products  {"product_id":"…"}
      -> 400 "\"product_ids\" is a required property"
      Plural, and a list: {"product_ids":["…"]}.

    POST /projects/{p}/offerings/{offering}/packages/{pkg}/actions/attach_products
      -> 404 resource_missing
      Packages are created under the offering but attached at project level:
      POST /projects/{p}/packages/{pkg}/actions/attach_products. Creation and
      attach do not live at the same depth, which is the trap: the creation path
      looks like it should keep working one segment further in, and it does not.

## What this does not do

It creates the RevenueCat side only. The store product `pro_lifetime` must exist
in Play Console and in App Store Connect before RevenueCat can validate it, and
the price lives in the stores, not here: the batch price is 6.99 USD lifetime
with local tiers left to the stores. Until those exist the app still runs, because
billing is fail-closed: no key means no purchase button, and the paywall says so.
