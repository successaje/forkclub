<p align="center"><img src="docs/logo.png" width="96" alt="Fork Club logo"></p>

<h1 align="center">Fork Club</h1>

<p align="center"><b>Fork the moderators. Keep the conversation.</b><br>
Forkable moderation for communities on Gno.land.</p>

<p align="center">
<a href="https://youtu.be/_DM7u1sS4Qw">▶ Demo video</a> ·
<a href="https://successaje.github.io/forkclub/">Web app</a> ·
<a href="https://gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1">Mainnet</a> ·
<a href="https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1">Onyx testnet</a> ·
<a href="https://dorahacks.io/build/55211">DoraHacks</a>
</p>

[![Fork Club demo video](docs/demo-thumbnail.jpg)](https://youtu.be/_DM7u1sS4Qw)

## The problem

Every online community has rules, and someone decides what you get to see. When you disagree with the moderators, your only real option is to leave. And when you leave, you lose everything: your posts, your history, your people. Communities split, and the conversation dies with the split.

## The idea

Fork Club separates **what is said** from **what is shown**.

- Posts live in one permanent **commons** on Gno.land and are never deleted.
- A **club** is a lens over that conversation: its own moderators, labels, and a policy written in readable Go.
- Anyone can **fork a club in one transaction**. The fork sees every post, past and future, and changes only the rules. Posts written in a fork reach the original too, unless its rules hide them.

So the same thread can be hidden in one club, folded in another, and fully visible in a third, and everyone can see which lens did what, and why.

[![Fork Club web app: one commons, three lenses](docs/screenshot-home.png)](https://successaje.github.io/forkclub/)

| Hidden in the original club, never deleted | Fully visible in a fork |
| --- | --- |
| ![Hidden post with reason and where it is still shown](docs/screenshot-hidden.png) | ![The same thread in the unfiltered fork](docs/screenshot-fork.png) |

## Try it in 2 minutes

Everything below is live on the Onyx testnet with demo data, and renders straight from the chain in gnoweb. No wallet needed to look around. Prefer a polished UI? The same data is in the **[web app](https://successaje.github.io/forkclub/)**, which reads the chain directly with no backend.

1. **[Open the club](https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1:c/gno-builders)**: Gno Builders, with a pinned welcome post.
2. **[See a hidden post](https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1:c/gno-builders/t/3)**: the moderators hid a price thread. It is marked, with the reason, never deleted, and links to the lens that still shows it: **[Builders, unfiltered](https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1:c/builders-unfiltered/t/3)**, a fork that kept the posts and dropped the hide.
3. **[Read the public moderation log](https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1:c/gno-builders/log)**: every pin and hide, with who did it and why.
4. **[See a fork with different rules](https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1:c/builders-strict/t/4)**: "Builders, strict links" forked the club and switched to the `no-links` policy, so a post with a link is folded there and shown normally in the original.
5. **[Read the policy code](https://onyx.testnets.gno.land/p/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/policy/v0$source&file=builtin.gno)**: policies are plain Go functions.
6. **[Open a GovDAO proposal debate](https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1:gov)**: any proposal gets a permanent discussion.
7. **[See the embed](https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/examples/tavern/v0)**: another realm adds a discussion with one function call.

To post, reply, label or fork, connect Adena (see [Web app](#web-app)) or use the gnoweb forms on each page.

## Use cases

- **DAO governance.** Every GovDAO proposal gets a permanent debate page. Voters pick whose moderation they trust.
- **Comments for any realm.** Apps embed a discussion with one call to `forkclub.Embed`: packages, games, launches.
- **Communities that split.** When moderators go rogue, fork the club and keep the whole history.
- **Anti-spam you choose.** min-age, named-only, allowlists, no-links, or your own policy package.
- **Accountable moderation.** Every label lands in a public log; hidden posts show the reason and where they are still visible.

## Live on Gno.land mainnet

Deployed under `g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97` on `gnoland-1` (packages go live once the Gno.land approval oracle enables them):

| What | Link |
| --- | --- |
| Fork Club (the lens) | https://gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1 |
| Realm path | `gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1` |
| GovDAO proposal discussions | https://gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1:gov |

## Live on the Onyx testnet

Deployed under `g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97` on `onyx-1`:

| What | Link |
| --- | --- |
| Fork Club (the lens) | https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1 |
| GovDAO proposal discussions | https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1:gov |
| Policy registry | https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/v1:policies |
| The commons | https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/commons/v1 |
| Embed example | https://onyx.testnets.gno.land/r/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/examples/tavern/v0 |
| Policy types and built-ins | https://onyx.testnets.gno.land/p/g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97/forkclub/policy/v0 |

## What's in the repo

| Path | What it is |
| --- | --- |
| `gno.land/p/forkclub/policy/v0` | Policy types (`Post`, `Context`, `Label`, `Visibility`) and five built-in policies |
| `gno.land/r/forkclub/commons/v1` | The permanent store of posts, plus the compose form used to write them |
| `gno.land/r/forkclub/v1` | The lens realm: clubs, forks, labels, policy registry, gnoweb pages, read API, JSON API, embeds |
| `gno.land/p/forkclub/examples/nolinks/v0` | Example custom policy: folds links from authors without a registered name |
| `gno.land/r/forkclub/examples/nolinks/v0` | Registers that policy with the lens |
| `gno.land/r/forkclub/examples/tavern/v0` | Example app page with an embedded discussion |
| `web/` | A web app with no backend: reads the chain directly and signs with the Adena wallet |
| `scripts/` | Local demo data, namespace build, deploy |

## How it works

- **Writing.** People post by calling `commons.Append` directly, so the commons always records the real author; no other realm can post in someone's name. gnoweb forms can only call the realm that renders them, so lens pages link to a compose page on the commons.
- **Families.** Every post belongs to a family, the conversation shared by a root club and all its forks (`club:<id>`), or by an anchor discussion (`anchor:<path or ID>`).
- **Anchor roots.** Every anchor has an open root lens with no moderators, at `/r/forkclub/v1:a?anchor=<anchor>`. Fork it to moderate your own view.
- **Policies.** A policy is a pure function `func(policy.Post, policy.Context) policy.Visibility` declared in a `/p/` package. The lens calls it in its own realm context. If it panics or returns an unknown verdict, the moderators' labels decide alone, so a broken policy can neither blank a club nor un-hide spam.
- **Custom policies** are registered by anyone through a small realm (see `examples/nolinks`). The lens cannot check where a function was declared, so their source is the registrant's claim: pages mark them "unverified", and they only ever run for clubs that chose them.
- **Labels.** Moderators label posts in their own club only: `hide`, `pin`, `spam`, `off-topic`, `sensitive`. Every action goes into the club's public log. A fork can inherit its parent's labels as they stood at the fork; editing a label keeps it inherited.
- **Shown elsewhere.** When a lens hides or folds a post, its pages link to the other lenses (with built-in policies) that still show it.
- **Thread paging.** Replies are stored in thread order, and every page and query takes a cursor, so a flood of replies can never bury later ones.
- **Embeds.** `forkclub.Embed(anchor, n)` returns a thread list wrapped in gnoweb's foreign-content sandbox; `forkclub.EmbedClub(club, n)` does the same through a moderated lens. See `examples/tavern`.

## Pages (all under `/r/forkclub/v1:`)

| Path | Shows |
| --- | --- |
| (empty) | Active discussions and recent forks |
| `c/<club>` | Threads through the club's lens, pinned first |
| `c/<club>/t/<post>` | One thread, 20 posts per page, with hidden and folded posts marked, never silently removed |
| `c/<club>/hidden`, `c/<club>/log` | What the lens hides and why; every moderator action |
| `c/<club>/fork`, `c/<club>/mod/<post>` | Fork form; labelling form |
| `c/<club>/tree` | Every lens on the conversation, drawn as a tree |
| `a?anchor=<anchor>` | An anchor discussion; `gov` lists the latest GovDAO proposals with their discussions |
| `policies`, `new`, `u/<address>` | Policy registry with source links; create a club; posts by an author |

## Read API

Everything a page shows can be read for free:

- **Go functions** for other realms and `vm/qeval`: `ClubInfo`, `Lenses`, `ClubThreads`, `ThreadPosts` (paged), `ClubLabels`, `ClubLog`, `Verdict`, `PolicyNames`. The commons offers `Get`, `FamilyThreads`, `ThreadPage`, `Replies`, `AuthorPosts`, `ActiveFamiliesAfter`.
- **JSON through `vm/qrender`** for browsers: `api/home`, `api/club`, `api/lenses`, `api/threads`, `api/thread`, `api/labels`, `api/log`, `api/policies`, `api/gov`, `api/compose`. Every route takes `?club=` (anchor roots as `anchor:<anchor>`). Thread lists carry excerpts; `api/thread` pages carry full bodies percent-encoded in `bodyPct`, read with `decodeURIComponent`.

## Web app

`web/` is plain HTML and JavaScript. It reads through the JSON API and signs with Adena's `DoContract`, so it needs no server of its own. Its lens tabs switch a thread between lenses without reloading: a post hidden in one club appears in full in a fork.

Serve it with any static server, for example `python3 -m http.server 8000 --directory web`. It targets the Onyx deployment by default; add `?preset=local` for a local gnodev chain, or set `?lens=…&commons=…&rpc=…&chain=…`.

## Run it locally

Requires Go 1.24 or later.

```bash
go install github.com/gnolang/gno/gnovm/cmd/gno@v1.8.0
```

```bash
go install github.com/gnolang/gno/gno.land/cmd/gnokey@v1.8.0
```

Run the tests from the repository root (the `gnowork.toml` file links the local packages):

```bash
gno test ./gno.land/...
```

`gnodev` lives in its own Go module in the Gno repository (`contribs/gnodev`), so build it from a checkout of the `v1.8.0` tag. Start it from the repository root and open http://127.0.0.1:8888/r/forkclub/v1:

```bash
gnodev local
```

`scripts/seed-local.sh` fills the local chain with a demo: a club, threads, a hidden thread, a fork that shows it again, and a GovDAO proposal discussion. It needs a gnokey home with two funded keys named `test1` and `bob` with empty passwords. gnodev premines `test1`; add the second account with `gnodev local -add-account <address>=100000000000ugnot`.

```bash
GNOKEY_HOME=<keys dir> scripts/seed-local.sh
```

## Deploy to the Onyx testnet

1. Create or import your own key with `gnokey add`, and get testnet GNOT from https://faucet.gno.land.
2. Pick a namespace: your address (`g1...`) or a registered name (`nym-...`). The vanity name `forkclub` would need a GovDAO proposal.
3. Build a copy with every path moved under your namespace, and test it:

    ```bash
    scripts/build-namespace.sh <namespace>
    ```

4. Deploy, dependencies first:

    ```bash
    scripts/deploy.sh <namespace> <key name>
    ```

New packages start inert until the approval oracle enables them, which can take seconds or hours; a package waiting on an import is held until that import is live. Check progress at https://gpas.onyx.testnets.gno.land/. Resubmitting identical bytes is reportedly dropped silently, so change a comment if you need to resubmit.

5. Register the example policy once it is live (the deploy script prints the command), and point `web/config.js` at your namespace.

## What it costs (actions measured on a local v1.8.0 chain)

Storage costs 100 ugnot per byte and is locked while the data exists. Gas is priced at the mainnet rate of 1 ugnot per 1,000 gas.

| Action | Storage | Gas | Total |
| --- | --- | --- | --- |
| Post or reply | ~3.9 KB | ~12M | ~0.40 GNOT |
| First reply to a post | ~6.9 KB | ~13M | ~0.70 GNOT |
| First post of a new discussion (a club's or an anchor's) | ~10.1 KB | ~12M | ~1.0 GNOT |
| Label | ~4 KB | ~12M | ~0.41 GNOT |
| Fork a club | ~7.3 KB | ~10M | ~0.74 GNOT |
| New club | ~5-6 KB | ~10M | ~0.50-0.60 GNOT |
| Reading, embeds, JSON | none | none | free |

An author's first post also stores their author record once, a few KB more.

Deploying all six packages to Onyx stored about 222 KB and used 144M gas. It cost 28.2 GNOT: 22.2 GNOT of storage deposit plus the 1 GNOT gas fee set on each of the six transactions.

Every page stays well inside the 3B-gas query budget even when all its posts are 4,000 bytes long: about 0.4B for a full thread page and 0.35B for a JSON thread page.

## Security notes

Before deploying, an independent review attacked the realms; every finding marked "must fix" is fixed and covered by a test (`gno.land/r/forkclub/v1/review_test.gno`, `commons_test.gno`):

- Families, clubs and anchors accept only URL-safe characters, checked with the native `MatchCharsetN`; names and reasons are stripped of bidi characters and refuse control characters; every heading built from user text is sanitized. Crafted links cannot place forms or headings on a page.
- Policy sources must be plain `/p/` package paths and can never claim the built-in package.
- Threads are paged by cursor, so floods cannot bury replies.
- Long bodies are cut before any word splitting, and JSON bodies use the native percent-encoder, keeping pages far inside the query budget.

## Known limits

- The lens cannot check which package declared a registered policy function. A custom policy declared in a `/r/` realm that panics breaks the pages of the clubs that chose it (and only those).
- Lists scan a bounded number of posts per page to stay inside the query budget; the hidden page checks up to 100 posts.
- A label the parent removes after a fork also stops applying in the fork.
- `Render` cannot see the viewer, so the lens is always in the URL.
- When gnodev reloads, it replays transactions at block 0, so the `min-age` policy sees a first-post height of 0 for replayed authors.
