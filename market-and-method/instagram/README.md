# Instagram | Can a story about a song start a conversation?

A fan who comments on a cooking video may quietly save a track after a performance clip. For an album launch I would keep the music central and test whether the artist's story makes listeners want to hear more.

## Why the comparison matters

From 6 February 2023 to 4 February 2024, 349 of 34,811 posts generated 37.29% of recorded likes and comments. A few popular posts could pull a simple average away from a typical artist's experience.

- **309 artists** appear in the archive. The sample covers Grammy winners, so emerging artists may see different patterns.
- **278 artists** had both frontstage and backstage content. Compare median comments per 1,000 followers within each artist, then take the median difference across artists.
- **257 artists** could be compared within the same month and video status. The gap narrowed. Both the sample and the matching changed.

The 349 posts account for 1,841,245,235 of 4,937,540,657 likes and comments across all contexts. The calculation rounds 1% of posts up to the next whole post. The paired comparison uses backstage minus frontstage and excludes offstage posts. The median gap was +0.0394 comments per 1,000 followers. After matching by calendar year-month and video flag it was +0.0275. Take the median across each artist's eligible groups first, then across artists, so the 2,505 matched groups do not give prolific artists extra weight.

Follower counts at extraction are a proxy for audience size. The visual label cannot tell us the purpose of a post. Counts alone cannot establish sentiment, reach or streaming activity.

## How I would test a release

Randomly assign comparable release slots to an announcement or an announcement with a short account of the song's inspiration. Keep artist, format, distribution support and timing comparable. For conversation, track seven-day comments and review themes with permission. For discovery, compare tagged listening clicks per 1,000 accounts reached. A click is a sign of interest. Streaming data would be needed to verify listening.

The artist decides what to share. For discovery, also track total listening clicks per assigned post, including zeros. This checks whether a better rate among reached accounts hides a fall in overall discovery. Agree a worthwhile gain and a manageable moderation load before testing. No test was run.

## Reproduce

Use Python 3 with pandas 2.2.3 and NumPy 2.2.6. From this folder run `python test_audience.py` for [five synthetic tests](test_audience.py). Run `python audience.py "path/to/Grammy_IG_posts_v2.csv"` on the original semicolon-delimited file. The [analysis](audience.py) checks the snapshot, calculates paired differences and tests sensitivity to content format and sample size. All five tests passed. The source run reproduced the matched comparisons and concentration with pandas 2.2.3 and NumPy 2.2.6.

Andrea Pérez López, Tomás Baviera and Marta Fernández-Diego (2026), [Grammy-awarded music artists Instagram dataset for engagement research](https://zenodo.org/records/18965670), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Post metrics aggregated by artist, month and video status.

[All decisions](../README.md)
