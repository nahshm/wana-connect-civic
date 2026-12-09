# Unified Feed Posts, Media, and Promotions

## Outcome
Create one resilient feed-card system and one coherent create/edit experience for civic posts, clips, and clearly distinguished promotions, while preserving the existing post-card visual design.

## Plan
1. **Set the shared feed contract.** Define explicit feed-item types and a shared card shell for discussion, issue, poll, event, guide, clip, paid sponsorship, and official promotion. Keep type-specific content modular; unknown or incomplete items must fail gracefully rather than break the feed.
2. **Standardize media behavior.**
   - Show a single photo directly; show multiple photos in an accessible carousel with position, previous/next controls, and stable sizing.
   - Preserve video source aspect ratio across portrait, square, and landscape media; constrain its display area without cropping. Keep playback centralized in the existing player and preserve seek, speed, captions, and clip-viewer behavior.
   - Audit upload compression and delivery, then define accepted formats, size/duration limits, and a truthful quality policy. Do not add a quality selector unless multiple playable renditions are actually available; adaptive streaming/transcoding remains out of scope unless the current service supports it.
3. **Unify creation and editing.** Provide one creation entry point with a post-type selector and fields that appear only for the selected type. Reuse the same validation and media handling when editing. Bring clip creation into this flow without removing clip-specific fields or the existing full clip viewer.
4. **Add distinct promotion items.** Represent paid sponsorships and official promotions as separate, typed feed items with unmistakable labels, while reusing the shared card shell and media rules. Keep promotion authoring restricted to authorized administrators in this first pass; do not imply that payment, targeting, or advertiser self-service exists.
5. **Verify end to end.** Add focused tests for feed-type mapping, media selection, and create/edit validation; verify database access rules for any new promotion data; then exercise the feed and composer at desktop and mobile sizes, including incomplete media and unknown item types.

## Technical decisions
- Preserve the existing post-card visual language; vary content regions rather than redesigning the card for each type.
- Keep organic posts and promotions distinct in their data and permissions, even though they share a renderer.
- Use the existing centralized video player and current storage/compression capabilities; avoid introducing a new media service or payment provider.
- No ad buying, billing, audience targeting, ad auction, or transcoding-provider integration is included.
