# Neuroline Mobile UI — Cursor Build Spec

> A single, copy-paste-ready Markdown spec for building the **Neuroline mobile app UI** in Cursor.
> Source of truth: the existing **Neuroline web theme** (do not invent a new visual system).

---

## 1. Goal

Build the Neuroline mobile app UI as a clean, premium, **personal thought and private memory app**.

It must visually feel like it lives inside the **iPhone mockup shown on the current Neuroline website hero section**.

It must **not** look like:
- a project management tool
- a productivity dashboard
- a work / business app

---

## 2. Source-of-Truth: Reuse the Web Theme

Do **not** create a new visual style or palette. Derive every token from the existing Neuroline web app:

- File: `src/index.css` (CSS custom properties on `:root`)
- File: `tailwind.config.ts` (font families, font sizes, semantic colors, shadows, radii, animations)
- Font import: Manrope (primary), Instrument Serif (accent — NOT used inside the mobile app)

Use these existing tokens (already defined in the web app):

### Colors (HSL semantic tokens)
| Token | Use in mobile app |
|---|---|
| `--background` (250 40% 98%) | App canvas / outermost background behind screens |
| `--card` (0 0% 100%) | White screen surface inside phone frame |
| `--surface-inset` (245 30% 95%) | Memory rows, soft inset blocks |
| `--surface-panel` (248 40% 97%) | Subtle panels, query input |
| `--border-subtle` (245 30% 94%) | Hairline borders on cards |
| `--border` / `--border-strong` | Pager dot inactive color |
| `--primary` (248 80% 62%) | Accent: tag chips, accent dots, active pager dot tint |
| `--accent` (268 78% 64%) | Secondary accent: linked-memory dots, gradient mid-stop |
| `--accent-cyan` (196 90% 65%) | Tertiary accent: pattern detection, gradient end-stop |
| `--accent-glow` (252 90% 72%) | Glow halos behind mic + ambient atmosphere |
| `--text-primary` / `--foreground` | Thought text, headings |
| `--text-secondary` | Body copy |
| `--text-muted` | Labels, meta lines |
| `--text-faint` | Timestamps |

### Gradients
- `--gradient-hero` → microphone fill, accent timeline node, tag-chip subtle backgrounds, bar-chart fill
- `--gradient-ambient` → soft top glow above the screen
- `--gradient-mesh` → optional ultra-faint atmosphere behind the phone (outside the screen)

### Shadows
- `--shadow-xs` → cards inside the screen
- `--shadow-sm` → soft elevation
- `--shadow-glow` → microphone halo
- `--shadow-device-hero` → outer phone device frame (only if rendering inside a device mockup)

### Radii
- `--radius-2xl` (1.5rem) → cards, theme card, AI answer card
- `--radius-xl` (1.25rem) → memory rows
- `--radius-pill` → tag chips, pager dots active state

### Motion
- Easing: `--ease-out-expo` (`cubic-bezier(0.16, 1, 0.3, 1)`)
- Durations: `--duration-fast` 150ms, `--duration-normal` 250ms, `--duration-slow` 400ms
- Existing keyframes to reuse: `wave-pulse`, `node-pulse`, `glow-pulse`, `fade-in`, `reveal-up`

### Typography
- Primary: **Manrope** (already imported globally)
- **Do not** use Instrument Serif anywhere inside the mobile app screens
- Weights in use: 400 body, 500 meta, 600 emphasis, 700 headings
- Letter spacing: `-0.012em` body, `-0.028em` headings, `0.18em` for small uppercase labels

---

## 3. Product Positioning (content tone)

Neuroline is a **private, voice-first thought and memory app**.

It helps users:
- capture personal thoughts by voice
- save private reflections
- remember ideas
- revisit meaningful moments
- ask their memory questions
- notice recurring patterns
- understand their own thinking over time

**Use language around:** thoughts, reflection, memory, voice notes, energy, clarity, family, walking, rest, inner patterns, private space, slowing down, personal decisions.

**Avoid language around:** projects, teams, pricing, product strategy, growth, retention, funnels, business metrics, dashboards, OKRs, sales, investor conversations, startup planning.

---

## 4. Core UI Requirement

One single mobile interface with **horizontal swipe paging** between **4 screens**:

1. **Voice Capture**
2. **Memory Timeline**
3. **Semantic Recall**
4. **Reflection**

**Do NOT:**
- create separate routed pages
- add a bottom tab bar
- add login, signup, onboarding, settings, or dashboard screens

The whole app should feel like **one continuous private memory space**.

---

## 5. Visual Style

The mobile UI should feel: clean, calm, premium, soft, minimal, personal, private, reflective, fluidic, Apple-like, emotionally safe.

Match the website's:
- soft lavender + pearl atmosphere
- clean **white** mobile screens
- subtle purple accents
- rounded cards
- soft shadows
- fine 1px borders
- generous whitespace
- small uppercase labels
- minimal pager dots
- no clutter

**Avoid:** harsh black backgrounds inside the app, heavy gradients, loud colors, too many cards, dashboard widgets, complex navigation, business-style charts, productivity UI patterns.

---

## 6. Navigation

- **Horizontal swipe paging** between the 4 screens
- Bottom-center pager: **4 dots**
  - inactive: small soft dot, color `hsl(var(--border-strong))`, `1.5px × 6px`
  - active: dark elongated pill, color `hsl(var(--foreground))`, `6px × 24px`
  - transition: 500ms `ease-out-expo`
- Pager position: fixed at bottom-center of each screen, `pb-6`
- **No bottom navigation bar.** Pager dots are the only navigation affordance.

---

## 7. Screen Specs

> All screens use white card surface (`hsl(var(--card))`), padding `px-6 pt-12 pb-20`, content max-width = phone width.

### Screen 1 — Voice Capture

**Label (top):** `LISTENING`

**Main thought text (exact):**
```
"I don't know why, but I keep thinking about taking a break.
Maybe I'm more tired than I admit..."
```
- Style: `text-[17px] leading-relaxed text-foreground/90 font-medium`
- Generous top spacing below the label.

**Waveform**
- 28–32 vertical rounded bars, width `3px`, gap `3px`, height `~64px`
- Fill: `bg-gradient-to-t from-primary to-accent`
- Animation: `wave-pulse 1.2s ease-in-out infinite`, staggered 55ms per bar

**Tag chips (exact):**
```
#reflection   #energy   #rest
```
- Component: `<TagChip>` (see §8)

**Microphone button**
- Component: `<MicrophoneButton>` (see §8)
- Centered horizontally, sits above the pager dots
- Glow halo using `--shadow-glow` and an outer `animate-ping` ring

**Pager dots:** active = index 0

**DO NOT include on this screen:** recording timer, save button, cancel button, bottom tab bar, complex controls.

---

### Screen 2 — Memory Timeline

**Label (top):** `THIS WEEK`

**Timeline entries (exact):**

| Time | Thought | Tag |
|---|---|---|
| 2h ago | I felt lighter after saying this out loud. | #reflection |
| Yesterday | I should call mom this weekend. | #reminder |
| 3 days | I felt more focused after my morning walk. | #pattern |
| Last week | I want more time for things that give me energy. | #thought |

**Layout (vertical timeline):**
- Left rail: `2.5px × 2.5px` accent node filled with `--gradient-hero`, `--shadow-glow`
- Connecting line below node: `1px` width, `bg-gradient-to-b from-primary/30 to-transparent`
- Row spacing: `pb-5` per entry
- Time: `text-[10px] text-text-faint uppercase tracking-[0.1em]`
- Body: `text-[14px] text-foreground font-medium leading-snug mt-1`
- Tag: `text-[11px] text-primary/70 mt-1`

**Pager dots:** active = index 1

**DO NOT make it look like:** a task timeline, project timeline, checklist, productivity planner. No checkboxes. No status badges.

---

### Screen 3 — Semantic Recall

**Label (top):** `ASK NEUROLINE`

**Query field (exact):**
```
"When did I last feel really clear?"
```
- Container: `<SoftCard tone="white">`, rounded `--radius-2xl`, border `--border-subtle`, shadow `--shadow-xs`
- Text: `text-[13px] text-foreground`

**AI answer card (exact text):**
```
On last Sunday, you wrote that you felt clearest after a long
walk and a quiet morning to yourself...
```
- Container: `<SoftCard tone="tint">` (gradient `from-primary/[0.06] to-accent/[0.06]`, border `border-primary/10`)
- Bold the phrase **`last Sunday`**
- Text: `text-[12px] leading-relaxed text-foreground/90`

**Section label:** `Linked memories` — `text-[11px] text-text-muted font-medium`

**Linked memory rows (exact, in order):**
```
Sunday walk reflection
Quiet morning · Mar 8
Things I keep postponing
```
- Component: `<MemoryRow>`
- Each row: `bg-surface-inset` background, `rounded-xl`, `border border-border-subtle/60`, `px-3 py-2.5`
- Small `1.5px` accent dot (`bg-accent`) on the left
- Vertical spacing between rows: `space-y-2`

**Pager dots:** active = index 2

---

### Screen 4 — Reflection

**Label (top):** `THIS MONTH`

**Top theme card:**
- Component: `<InsightCard label="Top theme" title="Inner clarity" meta="28 thoughts · 5 reflections" />`
- White card, `rounded-2xl`, `--shadow-xs`, `border-border-subtle`

**Recurring pattern card:**
- Container: `<SoftCard tone="tint">`
- Small label: `Recurring pattern` (uppercase tracked)
- Insight (exact):
  ```
  "You often feel most clear after walking or writing."
  ```
- **Bar chart:** exactly **8 vertical rounded bars**
  - Heights (in %): `[40, 60, 45, 75, 55, 80, 65, 90]`
  - Each bar: `flex-1 rounded-t bg-gradient-to-t from-primary/60 to-accent/40`
  - Container height: `h-12`, gap `1px`
  - Subtle reveal animation on mount (`fade-in`, staggered 40ms per bar)

**Reflection note (exact):**
```
"I keep coming back to the same question: what do I actually want more time for?"
```
- Style: `text-[12px] text-text-faint italic leading-relaxed`
- Aligned left, ample top spacing

**Vertical stack order:**
1. Screen label
2. Top theme card
3. Recurring pattern card
4. Reflection note
5. Pager dots

**Pager dots:** active = index 3

---

## 8. Shared Components

Create these reusable components. Keep all styling centralized — pull only from web theme tokens.

```
src/components/mobile-app/
├── NeurolineMobileApp.tsx       // top-level export
├── MobileAppShell.tsx           // outer device-frame + screen container
├── SwipePager.tsx               // horizontal swipe + page state
├── PagerDots.tsx                // bottom dots indicator
├── ScreenLabel.tsx              // small uppercase tracked label
├── SoftCard.tsx                 // white | tint | inset variants
├── InsightCard.tsx              // label + title + meta
├── TagChip.tsx                  // #tag pill
├── Waveform.tsx                 // animated voice bars
├── TimelineEntry.tsx            // node + line + time + body + tag
├── MemoryRow.tsx                // accent dot + title + meta row
├── MicrophoneButton.tsx         // glowing gradient mic
└── screens/
    ├── VoiceCaptureScreen.tsx
    ├── MemoryTimelineScreen.tsx
    ├── SemanticRecallScreen.tsx
    └── ReflectionScreen.tsx
```

### Component contracts

```ts
// ScreenLabel.tsx
export const ScreenLabel: FC<{ children: ReactNode }>;
// → text-[10px] uppercase tracking-[0.18em] font-semibold text-text-muted

// SoftCard.tsx
type SoftCardProps = {
  tone?: 'white' | 'tint' | 'inset';
  className?: string;
  children: ReactNode;
};
// white  → bg-white, border-border-subtle, shadow-xs
// tint   → bg-gradient-to-br from-primary/[0.06] to-accent/[0.06], border-primary/10
// inset  → bg-surface-inset, border-border-subtle

// InsightCard.tsx
type InsightCardProps = {
  label: string;
  title: ReactNode;
  meta?: string;
};

// TagChip.tsx
export const TagChip: FC<{ children: ReactNode }>;
// → bg-primary/10 text-primary text-[11px] px-2.5 py-1 rounded-pill font-medium

// Waveform.tsx
type WaveformProps = { bars?: number };           // default 28
// uses keyframes: wave-pulse 1.2s ease-in-out infinite

// MicrophoneButton.tsx
// 64×64, rounded-full, bg-gradient-hero, shadow-glow
// includes inner Mic icon + outer animate-ping halo + faint 1px ring at -inset-3

// TimelineEntry.tsx
type TimelineEntryProps = {
  time: string;
  text: string;
  tag: string;
  isLast?: boolean;
};

// MemoryRow.tsx
type MemoryRowProps = { title: string; meta?: string };

// PagerDots.tsx
type PagerDotsProps = {
  count: number;
  active: number;
  onSelect?: (i: number) => void;
};

// SwipePager.tsx
type SwipePagerProps = {
  active: number;
  onChange: (i: number) => void;
  children: ReactNode[];   // one per screen
};
// horizontal swipe (touch + drag) with 400ms ease-out-expo translate-x transition

// MobileAppShell.tsx
type MobileAppShellProps = { children: ReactNode };
// optional outer device-frame-hero (only when rendered standalone, not inside the website mockup)
```

### Centralization rule

**No raw color, shadow, radius, or spacing values inside individual screen components.**
All visual values must come from:
- Tailwind semantic classes (e.g. `bg-card`, `text-foreground`, `border-border-subtle`)
- CSS custom properties from `src/index.css`
- The shared components above

---

## 9. Motion Guidelines

**Allowed:**
- Horizontal swipe page transition (400ms `ease-out-expo`, translate-x)
- Soft page fade between screens (`opacity` 250ms)
- Waveform bar pulse (`wave-pulse 1.2s infinite`, staggered)
- Microphone glow pulse (`animate-ping` halo + `shadow-glow`)
- Smooth pager dot expand/collapse (500ms `ease-out-expo`)
- Gentle card entrance (`reveal-up 600ms ease-out-expo` on screen mount)
- Soft bar chart reveal (staggered `fade-in`, 40ms per bar)

**Avoid:**
- Bouncy / playful spring overshoot
- Heavy parallax
- Noisy particle systems inside the screen
- Flashy gradients or color cycling inside the screen
- Dramatic motion, distracting micro-interactions

Motion should feel **calm and intentional** — a private, slow product.

---

## 10. Responsive Requirements

Support these mobile widths:
- 375px (iPhone SE / mini)
- 390px (iPhone 13/14)
- 393px (iPhone 15 / Pixel)
- 430px (iPhone Pro Max)

Rules:
- Content must never touch screen edges → horizontal padding `px-6` minimum
- No horizontal overflow at any width
- Text wraps naturally (no fixed line widths)
- Pager dots remain centered at bottom (`absolute bottom-6 left-1/2 -translate-x-1/2`)
- Microphone button remains centered horizontally
- Timeline remains readable; left rail stays at fixed width
- All cards resize gracefully (use `flex` / `w-full`, not fixed pixel widths)

---

## 11. Non-Negotiables (build checklist)

- [ ] Use the existing Neuroline web theme as the design source
- [ ] All tokens derived from `src/index.css` + `tailwind.config.ts`
- [ ] One swipeable mobile interface, **not** multiple routes
- [ ] Horizontal paging between 4 screens
- [ ] No bottom tab bar
- [ ] No login / signup / onboarding / settings
- [ ] No generic dashboard widgets
- [ ] No business / project-management examples
- [ ] Personal, private, reflective tone everywhere
- [ ] Matches the website hero phone UI as closely as possible
- [ ] Clean, premium, minimal — no clutter

---

## 12. Final Quality Bar

The finished mobile UI must feel like:
- a **private space to think out loud**
- a **voice-first reflection app**
- a **calm personal memory companion**
- a **private AI memory layer**
- a **premium mobile-first product**
- something that belongs **directly inside the current Neuroline website phone mockup**

The user should feel like they can open the app, **speak a thought**, and **trust that it will be remembered privately**.
