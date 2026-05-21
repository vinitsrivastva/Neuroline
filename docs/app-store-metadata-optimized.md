# Neuroline — Optimized App Store Metadata (US)

**App ID:** 6767237483  
**Apply in:** App Store Connect → App Information / Version → Localizable Information  
**Promotional Text:** can be updated without app review.

---

## Recommended metadata (primary)

### App Name (Title) — 30 characters max

```
Neuroline - AI Journal & Recall
```

**Character count:** 30/30  
**Indexed terms:** Neuroline (brand), AI, journal, recall

### Subtitle — 30 characters max

```
Voice Notes & Private Memory
```

**Character count:** 30/30  
**Indexed terms:** voice, notes, private, memory (no repeat of title words)

### Keywords — 100 characters max

Comma-separated, **no spaces** after commas, singular forms only:

```
diary,reflection,capture,thought,idea,semantic,search,archive,personal,organize,writer,creator,brain
```

**Character count:** 100/100

### Promotional Text — 170 characters max

```
Capture voice notes and journal entries on your iPhone. AI recall surfaces past thoughts when you need them—private memory for founders, writers, and creators.
```

**Character count:** 159/170

### Description — first 170 characters (above the fold)

Use as opening of full description:

```
Your thoughts scatter across notes, voice memos, and chats—and disappear. Neuroline is a private AI memory layer: capture by voice or text, recall with AI, and reflect over time.
```

---

## Alternative A — Voice-first positioning

| Field | Copy | Chars |
|-------|------|-------|
| Title | `Neuroline: Voice Journal & AI` | 29/30 |
| Subtitle | `Capture Thoughts. Recall Fast` | 30/30 |
| Keywords | `diary,reflection,memory,thought,idea,semantic,search,archive,personal,organize,writer,creator,founder` | 99/100 |

---

## Alternative B — Privacy-first positioning

| Field | Copy | Chars |
|-------|------|-------|
| Title | `Neuroline - Private AI Journal` | 30/30 |
| Subtitle | `Voice Notes, Recall & Reflect` | 29/30 |
| Keywords | `diary,capture,thought,idea,semantic,search,archive,personal,organize,writer,creator,brain,memory` | 99/100 — **remove `memory` if subtitle uses it** |

For Alternative B subtitle includes "Recall" — remove `recall` from any keyword field if added; use:

```
diary,capture,thought,idea,semantic,search,archive,personal,organize,writer,creator,brain,layer
```

---

## Keyword coverage matrix (recommended primary)

| Keyword | Title | Subtitle | Keyword field |
|---------|-------|----------|---------------|
| journal | ✓ | | |
| recall | ✓ | | |
| voice | | ✓ | |
| notes | | ✓ | |
| private | | ✓ | |
| memory | | ✓ | |
| diary | | | ✓ |
| reflection | | | ✓ |
| capture | | | ✓ |
| thought | | | ✓ |
| semantic / search | | | ✓ |
| brain | | | ✓ |
| writer / creator | | | ✓ |

---

## Description fixes (conversion + compliance)

1. Replace Terms URL in description with: `https://neuroline.app/terms-conditions`
2. Keep Privacy: `https://neuroline.app/privacy-policy`
3. Add one line of social proof when available: rating count or “Built for iOS 18”
4. Keep Neuroline Pro IAP names aligned with paywall: Weekly / Monthly / Yearly

---

## Before / after

| Field | Current (live) | Recommended |
|-------|----------------|-------------|
| Title | Neuroline | Neuroline - AI Journal & Recall |
| Subtitle | AI memory for your thoughts | Voice Notes & Private Memory |
| Keywords | (unknown in ASC) | See 100-char field above |
| Ratings | None displayed | Target prompts post-recall |

---

## Implementation checklist

- [ ] Update Title + Subtitle in App Store Connect (US English)
- [ ] Paste keyword field (no spaces after commas)
- [ ] Update Promotional Text (no binary required)
- [ ] Edit description opening + Terms URL
- [ ] Submit metadata-only version or wait for next binary
- [ ] Track rank for: `ai journal`, `voice journal`, `voice notes`, `private journal` (weekly)
