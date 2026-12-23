# OpenSofa Launch Plan

Execute these steps **in order**, one community at a time. Never post identical copy across communities, never use fake accounts, and never solicit votes.

## Checklist

- [ ] **1. Release `v1.0.0-beta.1` and recruit 5 to 10 testers**
  - Publish the GitHub release (regular release with "Beta" in the title — **not** marked pre-release, so `releases/latest` works).
  - Attach `dist/OpenSofa.zip` and verify the SHA-256 checksum matches `docs/RELEASE_NOTES_v1.0.0-beta.1.md`.
  - Send `docs/launch/tester-guide.md` to 5–10 people who install on their own Roku TV without live help.
- [ ] **2. Fix what blocked testers**
  - Triage issues from `.github/ISSUE_TEMPLATE/bug_report.yml`.
  - Fix install friction, crashes, or playback bugs before announcing publicly.
  - Ship a fresh beta release if needed and re-verify on real Roku hardware.
- [ ] **3. Submit to `awesome-iptv` and `AlternativeTo`**
  - Use [`awesome-iptv.md`](awesome-iptv.md) (title `OpenSofa` only, repo URL, no links in description).
  - Use [`alternativeto.md`](alternativeto.md) (clean plain-text descriptions, no inline links).
- [ ] **4. Record and publish the 3-minute Portuguese video**
  - Follow [`video-pt.md`](video-pt.md). Blur TV IP, passwords, and any personal URLs.
- [ ] **5. Post on Reddit, one community at a time**
  - Check each subreddit's current sidebar rules before posting.
  - Use [`reddit.md`](reddit.md) (consider `r/RokuDevelopers` instead of `r/Roku`, verify `r/IPTV` rules first, and note `r/selfhosted`'s 3-month repo age rule).
- [ ] **6. Publish TabNews, `r/brdev`, and Show HN**
  - Use [`brasil.md`](brasil.md) (prefix TabNews title with `Pitch:`; keep `r/brdev` strictly technical).
  - Use [`show-hn.md`](show-hn.md) and stay available in the thread to answer questions.

*(Optional side task: send [`roku-questions.md`](roku-questions.md) to Roku Developer Support before working on store certification submission.)*

---

## Tracking Table

Record the date, link, and `OpenSofa.zip` download count **before** and **after** each step.

| Step / Channel | Date | Post / Issue Link | Downloads Before | Downloads After | Notes / Feedback |
|---|---|---|---|---|---|
| 1. Beta release + 5–10 testers | | | 0 | | |
| 3a. awesome-iptv | | | | | |
| 3b. AlternativeTo | | | | | |
| 4. YouTube (PT-BR 3 min) | | | | | |
| 5a. r/Roku / r/RokuDevelopers | | | | | |
| 5b. r/IPTV | | | | | |
| 5c. r/selfhosted | | | | | |
| 6a. TabNews | | | | | |
| 6b. r/brdev | | | | | |
| 6c. Show HN | | | | | |
