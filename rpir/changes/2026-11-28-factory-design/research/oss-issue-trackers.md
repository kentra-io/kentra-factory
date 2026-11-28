# Self-hosted open-source issue trackers for the factory

As of 2026-11-28. Evidence: four web lookups (Linear-style trackers, classic PM suites, git-forge issue trackers, agent fit) and a hands-on Plane Community Edition POC on the Mac mini.

## Conclusion

- **Answer:** Plane Community Edition is the best self-hosted candidate. It has a REST API that covers work items, states, labels, cycles, modules, comments and relations, plus an official MIT MCP server. It is AGPL-3.0, its custom states work in the free edition, and its owner UX is the closest to Linear. The runner-up is Forgejo. It needs about a tenth of Plane's memory and has trusted-header login built in, but it has no custom workflow states (only open/closed plus labels) and no official MCP. Neither tracker has a global rank order across projects, so the CEO's queue order has to live in the console or a rank field either way. GitHub Issues stays the baseline to beat: Plane beats it on self-hosting and UX, but costs about 1.9 GiB of RAM, 12 containers and an auth bridge to get there.
- **Verdict:** Plane is the pick if the tracker must be self-hosted. If self-hosting is optional, keep GitHub Issues until the console needs something only Plane gives.
- **Confidence:** Medium. The API, states, footprint and Community Edition limits for Plane were tested hands-on. The others rest on documentation only.
- **Rests on:** the POC (37 work items, custom states, modules, cycles, relations and comments, all created through the REST API); about 1.9 GiB measured at idle; official docs for the Plane MCP server and Forgejo reverse-proxy auth.
- **Untested:** Plane's MCP server against this instance (the run was blocked); Plane's UI in a browser; Plane's memory after a long idle or under load; a Tailscale-header bridge for Plane; OneDev and Kan hands-on; GitHub Issues measured against the same needs.

## Shortlist

| Tracker | Licence and paid-only gaps | Services and footprint | API and MCP/CLI | Rank order and states | Auth | Activity | Fit |
|---|---|---|---|---|---|---|---|
| Plane CE v1.5.1 | AGPL-3.0. OIDC/SAML SSO, work item types (real epics), custom properties and estimates via the API are paid or missing | 12 running containers (Postgres, Valkey, RabbitMQ, MinIO-compatible store, api, worker, beat-worker, web, space, admin, live, proxy). About 1.9 GiB idle, about 4.6 GB of images | REST with `X-API-Key`, 60 requests/min by default (configurable). Official MIT MCP server (`plane-mcp-server`, stdio on CE). No official CLI | Custom states per project: yes. Priority field. Manual order is per project only; no global rank | Email/password, magic link, Google/GitHub/GitLab/Gitea login. No trusted-header auth | Release 2026-11-25, pushed 2026-11-27, 63k stars | Best overall; heavy |
| Forgejo v17 | Licence not verified by the lookups (GPL by common knowledge). No paid tier | Single Go binary, SQLite or Postgres. About 100-230 MB per third-party reports | Full REST API. Third-party MCP servers only | Open/closed plus labels and milestones. Project boards unconfirmed over the API (a user report says the endpoints 404). No custom states, no rank | Trusted header `X-WEBAUTH-USER` for the web UI, trusted proxies default to localhost. API header auth flag exists, docs conflict | Releases every quarter, 17.2.4 on 2026-11-24 | Light; weak on workflow |
| OneDev | MIT. An Enterprise tier is claimed by a third party, not confirmed | Java 17 app, embedded DB or Postgres. "2 core 2GB box", 1 GB for personal use | REST API (details unverified). Official TOD CLI to query and edit issues | Custom issue states and fields with transition rules. Rank via a custom field, untested | Not found | Latest release not verified | Worth a spike |
| Kan | AGPL-3.0. A paid pro edition is claimed by a review, not by the repo | Next.js plus Postgres. RAM not found | Official MCP (`npx @kan.bn/mcp`). REST reference not found | Kanban lists and cards. Custom states not verified | OAuth and OIDC. No trusted header found | Pushed 2026-11-27, no GitHub releases | Small, immature |
| OpenProject | GPL-3.0. OIDC, SAML, LDAP group sync, 2FA and custom actions are Enterprise | All-in-one container with Postgres and memcached, arm64 published. 4 GB recommended | HAL/REST API v3 with OpenAPI spec. Community MCP servers only | Custom statuses and workflows, work package hierarchy | Kerberos header via Apache only | Active, exact latest release unverified | Capable, heavy, not Linear-like |

## Ruled out

- **Huly:** the repo is frozen and hosted Huly has shut down. It also needs 8 GB RAM minimum and has no official API or MCP.
- **Tegon:** archived on 2025-06-13.
- **Multica:** source-available under extra conditions (SPDX NOASSERTION), not open source. It is an agent runner more than a tracker.
- **Worklenz:** no documented REST API, MCP or SSO. Telemetry is on by default.
- **GitLab CE:** 8 GB minimum on one node. Epics are Premium. Too heavy for the Mac mini.
- **Gitea:** same shape as Forgejo with an open-core Enterprise line. A 2026 CVE shows its Docker image trusted any proxy for `X-WEBAUTH-USER`. Forgejo is the cleaner pick of the two.
- **Taiga:** MPL-2.0 with a good REST API, but needs RabbitMQ, has no official MCP and its release activity is unverified.
- **Redmine:** complete REST API and custom statuses, but dated UX and no official MCP.
- **Tuleap:** primary docs for install and API could not be reached. Enterprise-oriented and heavy.
- **Leantime:** open core with some features cloud-only. Its API is JSON-RPC with an MCP bridge that needs a plugin.
- **Kanboard:** MIT and light, with a JSON-RPC API. Plain kanban only, no custom fields confirmed, no MCP.
- **Agent-native trackers (Filigree, pit, prodboard and similar):** small and unproven, with self-reported features. The owner UX is not what is wanted here.

## Plane POC

- **Version:** Plane Community Edition v1.5.1 (released 2026-11-25), Docker Compose, from the release's compose and env files. Bound to `127.0.0.1:8090` only.
- **What was built:** one workspace with six projects modelled on the factory: Control Plane (CTRL), Factory Host Spec (HOST), Board (BOARD), Evals (EVAL), kafka dq (KDQ) and kentra academy (ACAD). There are 37 work items in total. Each project has the same 8 states: Backlog, Ranked, Planning, Waiting on owner, Implementing, Reviewing, Done, Cancelled. It also has 8 shared labels. CTRL has 5 parent items with 13 sub-items, 4 modules, 2 weekly cycles, 5 relations (blocked by, relates to) and 3 comments. One comment is an owner-decision request with options A and B, on an item at "Waiting on owner". Everything, including the admin user, workspace and API token, was created through the API with no clicks.
- **Snags:**
  - The first start took about 5.5 minutes to a working API, because of migrations and one crash from a RabbitMQ DNS race that the restart policy recovered.
  - The default `APP_RELEASE=stable` floats, so it was pinned.
  - The 60 requests/min API limit had to be raised to populate the instance.
  - The admin sign-up endpoint is undocumented (`/api/instances/admins/sign-up/`, CSRF, form post). It returns a silent 500 on `false` instead of `False`.
  - Project names reject hyphens.
  - Deleting default states leaves the state order scrambled, so it needs a manual drag.
  - Comments always show the token's user as the author, so each agent needs its own Plane user and token to be attributable.
- **Community Edition gaps:**
  - The public API has no endpoints for estimates, work item types (so epics are plain parent items), pages, views, initiatives or worklogs.
  - OIDC/SAML SSO is paid, and so is the OAuth MCP transport.
  - There is no trusted-header auth, so the console would need a bridge (for example, the console signs in to Plane on the owner's behalf, or Plane is shown read-only through the API).
  - There is no global rank across projects.
- **MCP result:** not run. Running `uvx plane-mcp-server stdio` with the token was denied by the permission classifier and was not worked around. The docs say Community Edition must use stdio with a personal access token. A third-party report says the upstream server targets Plane Cloud and misses some self-hosted endpoints. The REST API worked throughout, so agents could fall back to it.
- **Footprint:** 13 services, with 12 running and a one-shot migrator. Idle memory is about 1.85 GiB: worker 1.04 GiB, api 154 MiB, live 145 MiB, beat-worker 142 MiB, RabbitMQ 122 MiB, space 103 MiB, object store 74 MiB, Postgres 71 MiB, and the rest under 15 MiB each. Idle CPU is near zero. Images take about 4.6 GB. On a small host this is a large share for a tracker, and most of it is the Celery worker.

## Sources

- Plane repo and API: https://github.com/makeplane/plane ; https://api.github.com/repos/makeplane/plane/releases/latest
- Plane editions: https://plane.so/blog/plane-and-its-editions
- Plane self-hosting: https://developers.plane.so/self-hosting/methods/docker-compose
- Plane API: https://developers.plane.so/api-reference/introduction
- Plane MCP: https://developers.plane.so/dev-tools/mcp-server-self-host ; https://github.com/makeplane/plane-mcp-server
- Plane OIDC: https://developers.plane.so/self-hosting/govern/oidc-sso
- Plane changelog: https://plane.so/changelog/2026-05-31-epics-work-item-type-publish-mcp-apps
- Huly: https://github.com/hcengineering/platform ; https://raw.githubusercontent.com/hcengineering/huly-selfhost/main/README.md
- Tegon: https://github.com/tegonhq/tegon
- Kan: https://github.com/kanbn/kan
- Worklenz: https://github.com/Worklenz/worklenz
- Multica: https://github.com/multica-ai/multica ; https://raw.githubusercontent.com/multica-ai/multica/HEAD/SELF_HOSTING.md
- OpenProject: https://github.com/opf/openproject ; https://www.openproject.org/docs/system-admin-guide/authentication/ ; https://www.openproject.org/docs/api/ ; https://www.openproject.org/docs/installation-and-operations/installation/docker/
- Taiga: https://github.com/taigaio/taiga-docker ; https://docs.taiga.io/api.html
- Redmine: https://www.redmine.org/projects/redmine/wiki/RedmineInstall ; https://www.redmine.org/projects/redmine/wiki/Rest_api ; https://www.redmine.org/projects/redmine/wiki/Rest_Issues
- Tuleap: https://help.tuleap.com/docs/release-notes
- Leantime: https://github.com/Leantime/leantime
- Kanboard: https://github.com/kanboard/kanboard ; https://docs.kanboard.org/v1/api/
- Forgejo: https://forgejo.org/2026-10-release-v17-0/ ; https://codeberg.org/forgejo/forgejo/releases ; https://forgejo.org/docs/latest/admin/setup/reverse-proxy/ ; https://forgejo.org/docs/latest/admin/config-cheat-sheet/ ; https://forgejo.org/docs/latest/user/issue-tracking-basics/
- Gitea: https://github.com/go-gitea/gitea/blob/main/LICENSE ; https://docs.gitea.com/usage/authentication ; https://advisories.gitlab.com/golang/code.gitea.io/gitea/CVE-2026-20896/
- GitLab: https://docs.gitlab.com/install/requirements/ ; https://docs.gitlab.com/user/group/epics/ ; https://handbook.gitlab.com/handbook/company/stewardship/
- OneDev: https://onedev.io/ ; https://github.com/theonedev/onedev ; https://docs.onedev.io/installation-guide/run-on-bare-metal
- Tailscale identity headers: https://tailscale.com/docs/features/tailscale-serve.md ; https://tailscale.com/docs/concepts/tailscale-identity
