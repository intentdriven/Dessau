---
id: dcn-2612301513367578
slug: this-repository-supplies-the-landing
date: 2026-12-30
files: ["README.md", ".github/landing-page.json", ".github/workflows/release.yml"]
rule_texts: none
---
2026-12-30 — This repository supplies the landing page's content and no longer publishes the page. The page at [redacted-user].sh/Dessau is built and deployed by another repository from README.md, whose marked blocks (web:tagline, web:intro, web:install, web:client) are its words, and from .github/landing-page.json. The renderer, its workflow and its checks are removed here, and so is the release run's site job; the checks on which release becomes the latest stay, in internal/archtest, because the installer depends on them. Nothing is deleted at Cloudflare, and no release is cut before this merges. The tagline is now 'Download MLX models on your Mac and serve them to the rest of your network.', changed in the identity block and every surface that renders from it. This supersedes the 2026-09-06 lines in .abcd/work/DECISIONS.md on rendering the page in this repository.
