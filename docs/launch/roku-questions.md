# Draft Email to Roku Developer Support / Partner Success

> **Do NOT send automatically.** Review and edit `[YOUR STORY]` / contact details before sending via the Roku Developer Support portal or email.

**Subject:** Certification policy questions for OpenSofa (BYOC open-source M3U/Xtream player)

Hello Roku Certification Team,

I am an independent developer preparing **OpenSofa**, a free, open-source (MIT), ad-free bring-your-own-content (BYOC) media player for Roku TVs (`rsg_version=1.3`, `roAppMemoryMonitor` registered, `ui_resolutions=hd`).

`[YOUR STORY]`

OpenSofa ships completely empty — it contains no TV channels, movies, series, subscriptions, or playlist links, and does not sell any content or service. Users enter their own legal M3U/M3U8 playlist URL or Xtream Codes server credentials.

Before investing further in store submission, could you clarify three certification questions?

1. **User-entered playlist URLs:** Is a BYOC media player that ships empty and lets users add their own M3U/M3U8 URL or Xtream Codes server address eligible for the Roku Streaming Store, provided demo/review credentials use only licensed content?
2. **Rule 2.2 (Phone pairing / local setup):** Because long playlist URLs are hard to type with a TV remote, OpenSofa includes an optional 6-digit QR phone pairing page (temporary 5-minute relay deleted on first read) and a compile-gated LAN HTTP setup option (`LOCAL_SETUP=false` in store builds). Does either violate rule 2.2 when no account sign-up, subscription, or payment is involved?
3. **Rule 4.5 (Ambient & Photos modes):** OpenSofa includes optional user-opened Photos (NASA Images / Wikimedia Commons) and Ambient modes. They do **not** use hidden looping videos or override the system screensaver. Are user-launched photo/ambient views allowed under rule 4.5, or should they be removed from store builds?

Thank you for your guidance — one quick confirmation on these three items will help make sure our submission follows Roku's guidelines from day one.

Best regards,
`[YOUR NAME]`
Repository: https://github.com/melocalex/tv_project
