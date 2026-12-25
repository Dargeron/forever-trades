# Forever Trades: project memory

Static website plus an hourly GitHub Actions job for **WoW: Forever, EU PvP ruleset**. For the
chosen faction (Alliance or Horde) it shows what to **buy on the Blackwater (neutral) auction
house and sell at home**, and what to **buy at home and sell on Blackwater**, ranked and named,
with a return-vs-market-size chart and a budget shopping list. Hosted on GitHub Pages.
Full background, decisions and history: `docs/HANDOFF.md`.

## Layout
- `pipeline/update.py`: the whole pipeline, standard library only. `run` (default) and `probe`.
- `pipeline/config.json`: region `eu`, ruleset 1 (PvP), house ids 110/113/116, cuts. The fallback auto-matcher
  (`resolve_houses` / `match_scores`, used only if ids are null) needs a `pipeline/fingerprint.json`, which is
  deliberately not in the repo: the earlier one was a stored AHledger sample (their terms forbid keeping data), and
  it could not separate PvP from its look-alike group anyway. Re-verify ids with fresh in-game prices instead.
- `pipeline/items.json`: item id → [name, quality, class, subclass, randomSuffixGear]. Rebuild with `tools/build_items.py`,
  which also writes `pipeline/vendor.json`: `sell` (vendor sell price → auction deposits) and `gear` (white weapons and
  armour NPC vendors sell: [vendor price, faction 'A'/'H'/''] → price cap). Forever-only items' sell prices come from
  Blizzard's item API into `names.json` under `_sell`.
- `pipeline/recipes.json`: every Engineering and smelting recipe (skill, made per craft, reagents, trainer/schematic +
  source, Gnomish/Goblin), vendor prices of vendor-sold reagents, bind-on-pickup products, Forever-only item names
  and sell prices. Rebuild with `tools/build_recipes.py`. **Reagents and amounts are WoW: Forever's**, from
  `pipeline/forever_recipes.json` (Blizzard's static-forever API: run the manual "Read recipes from Blizzard"
  workflow, download its artifact, `python3 tools/import_forever_recipes.py recipes_forever.json`). Forever changed
  29 of 175 Classic recipes (Mechanical Dragonling: 4 Iron Strut, 4 Gyrochronatom, 2 Citrine, Fused Wiring; rockets
  make 5…) and added ~90 (Season of Discovery recipes, also served, are skipped). The API has no skill levels or
  schematics: those come from wow-classic-items; `FOREVER_SKILL` (wow.gg) and rocket colours fill some new ones;
  the rest are `skill: null` (hidden on the site unless "unknown skill" is ticked).
- `site/`: `index.html`, `style.css`, `app.js` (vanilla JS, no dependencies; Cinzel from Google Fonts). Reads
  `site/data/latest.json`. WoW look: dark leather/gold (parchment in light mode), quality-coloured names, coin colours.
  Sections: ranked table, return-vs-market chart, ten biggest markets/returns, shopping list, busiest on Blackwater.
  Two tabs: "Auction trades" and "Engineering" (`#engineering`, loads `data/engineering.json` when opened).
- `.github/workflows/update.yml`: checks at :09/:29/:49 (Blizzard's hourly snapshot is stamped ~:25 but published 15–20+
  min later; a check with nothing new exits in seconds), plus push to main, plus manual. GitHub's schedule had never
  fired as of 14 Nov 2026, so an hourly Claude scheduled task in the owner's account starts the workflow by hand at
  :53 (force false) unless a scheduled run succeeded in the last 70 minutes. Restores and saves history on the
  `state` branch (force-pushed single commit), deploys Pages via artifact. `probe.yml`: manual house listing.
- `tools/selftest.py`: 9 simulated hours, offline. Run after any pipeline change.
- `addon/ForeverTrades/`: the in-game addon (owner's request). WoW: Forever runs on the modern (Midnight) client,
  `## Interface: 16001` (third-party figure; if wrong, players tick "Load out of date AddOns"). Addons can't go online,
  so the pipeline writes `site/data/ForeverTrades_Data.lua` (both factions' two lists, site order, no top-N) and
  `site/data/ForeverTrades.zip` (addon + that file) every run; `UpdateData.bat`/`.command` download the data file.
  `Logic.lua` has no game calls; `ForeverTrades.lua` is the window/events (C_AuctionHouse owned auctions, with the
  legacy API as fallback; Blackwater detected by zone names in en/es/de/fr plus a manual switch remembered per zone;
  listings stored per character and house in `ForeverTradesDB`, older than 48 h ignored). Keep it Lua 5.1.
  **Live prices** (owner's request): on opening, it reads the house you're at (`C_AuctionHouse.ReplicateItems`, one
  full read per 15 min, chunked; else `SendSearchQuery` per listed item, throttled) and `L.Relive` re-prices: buy here
  → cheapest other-seller listing now is the buy price; sell here → min(`top`, cheapest now), `top` = recent price at
  home (min of median/typical/paid) or half the other faction's on Blackwater (written into the data file). Not
  listed where you'd buy → "doesn't pay now", sorted last and greyed. UpdateDataEvery15Min.bat/.command loop.
  The two .bat files are self-contained (same PowerShell after `#PS-START#`; keep them identical, ASCII, CRLF, PowerShell
  5.1): they find the game's own addon folder(s) (running game, uninstall registry, usual paths) and print the file
  updated and the price dates. The old ones wrote next to themselves, so a copy on the Desktop never reached the game
  (owner, 25 Dec 2026: in-game prices stuck at 17 Dec although the site was fresh). Test with pwsh on Linux:
  set `FT_BAT`, and `FT_EXTRA_ROOT` for a fake "World of Warcraft" folder.
  **2.0 (25 Dec 2026)**: 1.x was never seen in the game and its text was scrambled (TOPLEFT + RIGHT anchors also fix the
  vertical middle): use `FT.Text` (one corner, width, height); the test rejects mixed anchors. Icons, names from the game
  client (`RequestLoadItemDataByID`), a Horde/Alliance/BW line per row, and prices on every item tooltip
  (`TooltipDataProcessor`) from `ForeverTradesPrices` ("id:alliance:horde:bw;", negative = not listed, 3-day median).
  The owner had a newer addon (icons, Horde prices on hover) made elsewhere; it is not in this repo and was overwritten
  on his PC by our zip on 25 Dec 2026. If he finds it, compare before replacing anything.
  `tools/addon_test.py <data.lua>` runs it in Lua 5.4 (ctypes, liblua5.4) against a fake game API.

## Running it
- Live site: https://dargeron.github.io/forever-trades/ (anyone with the link). Pages source: GitHub Actions.
- Secrets `BLIZZARD_CLIENT_ID` / `BLIZZARD_CLIENT_SECRET` are set in the repo's Actions secrets by the owner.
- GitHub pauses scheduled workflows in public repos after 60 days without activity. Don't add keep-alive tricks
  (GitHub disabled the best-known keep-alive action for breaking its terms); re-enable from the Actions tab.

## Commands
```bash
python3 tools/build_items.py
python3 tools/selftest.py
python3 tools/addon_test.py /tmp/ft-selftest/out/ForeverTrades_Data.lua   # after the self-test
BLIZZARD_CLIENT_ID=… BLIZZARD_CLIENT_SECRET=… python3 pipeline/update.py run --state state --out site/data [--force]
python3 -m http.server -d site 8000
```

## Key facts
- Blizzard API: host `https://eu.api.blizzard.com`, namespaces `dynamic-forever-eu` / `static-forever-eu`, locale `en_GB`,
  OAuth client credentials at `https://oauth.battle.net/token`. Houses: `/data/wow/ruleset/1/auctions/` (trailing slash
  required), `/data/wow/ruleset/1/auctions/{id}` (`auctions` list + `commodities` link), `.../{id}/commodities`.
  15 houses (110–125, no 122), 5 per name ("Alliance/Horde/Blackwater Auction House"). Data is identical under every
  ruleset id and the ruleset mapping is NOT labelled. **EU PvP = Alliance 110, Horde 113, Blackwater 116**
  (verified 13 Nov 2026 by exact-price matching; pinned in config.json; look-alike group 111/114/117).
  Prices are copper. `Last-Modified` = snapshot time (about hourly); `If-Modified-Since` is ignored. Don't use
  `item.modifiers` (type 28) as a gear variant: it differs per listing. API shows listings only, never sales.
- Cuts: 5% on faction houses, 15% on Blackwater. Blackwater is shared by Booty Bay, Gadgetzan and Everlook; purchases arrive by mail.
- Sales are inferred by diffing hourly snapshots (see `diff_sales`). Cancellations can leak in, so treat as estimates.
  Forever's snapshots are often 2 h apart (20:19, 22:19, 00:19 on 13–14 Nov): above `SHORT_GAP_HOURS` (1.75) only
  VERY_LONG listings that vanish count as sold (LONG = 2–12 h left may just have expired: ten 10g Short Staffs did).
- **'Paid' never sets a price alone** (`cautious`): with nothing listed now and no median or typical price, an item has
  no price (Short Staff showed ×77 from a fake 9g "paid" in the Horde house). `vendor_cap` caps vendor-sold white gear.
- **Deposits** (`deposit`, `config.json` → `deposit`): 24 h listing = 60% of vendor sell price on faction houses, 300% on
  Blackwater (Classic rule, which Forever uses), min 1s per listing (Blizzard plans 1c: then set `min_listing` 1),
  shared by a stack of 20 for stackable classes. Main table: `expected` = profitEach − dep (deposit where you list:
  home house, or Blackwater when selling there); `marketDay` = sold a day × (price − that house's faction deposit),
  `marketGross` before it. The chart and top-ten tables use the net `marketDay`.
- **Rescan button** (header): POSTs workflow_dispatch to the GitHub API with a fine-grained token (Actions: write, this
  repo only) that the owner pastes once; it lives only in that browser's localStorage (`ft-gh-key`). Without one it
  links to GitHub's Run workflow page. Never put a token in the repo or the site's code. Long-press/right-click the
  button for the key dialog. After a dispatch the page polls latest.json for 6 min and reloads when it changes.
- Thresholds: show if return ≥ ×1.15 and (after warming) profit ≥ 3s a day; "your share" = 25% of estimated daily
  sales where the buyers are; Solid ≥ ×2. Never cut a list to a top N (the owner missed items that way).
- **Rated at the cheapest listing** (`plan`, owner's rule 15 Nov): buy, ×, profit each and expected use the cheapest
  listing now, never an average for a suggested amount (averaging 1,628 Murloc Eyes up the ladder gave ×1.12 and hid a
  ×1.6 trade). Profit a day walks the ladder, each unit at its own price, only while it still pays ×1.15, at most your
  share; `payUpTo` = back / 1.15 (site: "paying no more than"; addon: "pay up to").
- **Home → Blackwater** (`to_blackwater`): sell = min(½ × other faction's cautious price, cheapest Blackwater listing);
  volume and "your share" come from the other faction's sales. Blackwater asks above that are ignored. Owner's rule:
  quantity caps come from Alliance/Horde sales, never Blackwater's. The ½ is `other_faction_share` in config.json.
- Sales estimates start after the first hourly diff (`EARLY_SALES_HOURS` = 1, flagged early on the site); below
  `MIN_SALES_HOURS` = 6 ("warming") every price gap is listed without a volume filter.
- `neutralTop` (`busiest`): items selling 0.5+/day on Blackwater that resell at a profit in a faction house
  (cautious price × 0.95 > Blackwater's cheapest listing NOW, or the average paid if none is listed; `basisNow`), by gold
  a day; `xA`/`xH`/`resellX` are those ratios. (Using the average paid showed ×1.19 next to a dearer Blackwater price.)
  Owner's rule: drop anything dearer on Blackwater than both houses pay (cross-character transfers);
  `hiddenItems`/`hiddenGold` count what was dropped.
- Site sorting: every column heading with `data-sort` sorts its table (again flips; arrow + `aria-sort`); the
  drop-down mirrors the ranked table. The chart has its own name filter (`#chart-search`, labels every match up to
  30); the owner wants the dots never to move, so axes and dot sizes always come from all items and the filter
  only hides dots. Dark theme is the default; parchment via the ☀ button (localStorage).
- **Versioned deploys**: GitHub Pages lets browsers cache the page/JS/CSS for 10 min while `latest.json` is always
  fetched fresh, so an old script once misread renamed fields (the Blackwater prices showed "–"). `update.yml` stamps
  `?v=<sha>` into index.html, `VERSION` into app.js, and the pipeline writes `siteVersion` (from GITHUB_SHA) into the
  data; a page whose VERSION differs reloads once to `?v=<siteVersion>`. Keep the `dev` placeholders in the source.
- Busiest table shows `low`/`aLow`/`hLow` = cheapest listing now (Blackwater empty when none); the resell ratios use
  the cautious `aRef`/`hRef`. Check layouts at 320–1440 px: the 9-column table drops columns at 1100/900/760/640.
- **Spike protection / price history** (owner's request after a ×488 Billy Club): `cautious(low, typ, paid, med)` =
  min of cheapest listing, 3-day hourly median market price (`series_median`, ≥3 points), 7-day typical and average
  paid (`avg_paid`). `diff_sales` treats a same-or-lower-price repost of the same quantity as a cancel. State keeps
  `series.json.gz` (per house: snapshot minutes `t` + per item `[low, mkt]` aligned, 72 h, ~3 MB gz when full) and
  `alltime.json.gz` (cheapest ever + date). The pipeline writes `site/data/series/<id>.json` for every listed item;
  the site loads it when an item is opened (graph + table). No backfill exists: history starts 13 Nov 2026.
- Every item is clickable everywhere: table rows expand (`expandable`), chart dots and tile names open a card
  (`openModal`). Details panels are built on first open, so no history file loads with the page.
- Money display: g/s/c; coppers only under 10s; 10s and up rounded to silver; 100g+ shows gold only.
- **Engineering** (`material_costs` / `engineering` in update.py, owner's request, skill 220 by default): per recipe and
  faction, one craft's materials at the cheapest of: buying in that house (`walk` up the listings for the amount;
  median/typical if none listed, marked `recent`), the vendor price, or making it (smelting/engineering parts,
  recursively, no cycles). Sell = cautious price in that house (kept to 2 decimals: ammo is a few copper, 200 a
  craft); profit per craft = n × sell × 0.95 − cost; profit a day = profit / n × 25% of sold a day. BoP products
  are left out; Mining skill for smelting is assumed. Rows carry the full material tree (`parts`, nodes `i, qty,
  how, c, ah, v, mk, p...`); names of materials are in `names`. The site filters by skill/schematic/specialisation.
- Chart "Across" switch: market a day (default, the owner's original spec) or sale price; remembered. Dot size = sale
  price of one item (owner's request), log-scaled across all chart items (10c to 750g on live data), with a size key;
  drawn biggest first so small dots stay on top. The owner once
  read market a day as price (a 2g pattern selling 21/day sat right of a 5g one selling 5/day).
- Never move gold between factions (Blizzard forbids it on Classic versions). Trade goods only. The site says so.

## Conventions
- Keep the pipeline standard-library only; keep the site dependency-free; insert names with `textContent`.
- Credit: "Prices from Blizzard's Battle.net API"; item names from wow-classic-items (MIT). Not affiliated with Blizzard.
- No secrets in the repo: `BLIZZARD_CLIENT_ID` / `BLIZZARD_CLIENT_SECRET` live in GitHub Actions secrets.
- The repo is public (free GitHub Pages), so keep personal details out of committed files.
