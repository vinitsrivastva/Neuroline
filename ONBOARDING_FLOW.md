# Neuroline Onboarding Flow

**A premium 5-screen onboarding experience with fluidic Memory OS design**

---

## Overview

The onboarding flow introduces new users to Neuroline's core features through an animated, emotionally warm, and App Store-quality experience. It appears after the splash screen only on first launch.

---

## User Flow

```
App Launch
    ↓
Splash Screen (LaunchLandingView)
    ↓
First Launch? → YES → Onboarding (5 screens)
              ↓ NO  → Main App
    ↓
Onboarding Complete
    ↓
Main App
```

### State Management

**Persistent Flag:** `hasCompletedOnboarding`
- Stored in `@AppStorage` with key: `"hasCompletedOnboarding"`
- Default: `false`
- Set to `true` when onboarding completes
- Never resets automatically (unless user deletes/reinstalls app)

**Debug Reset:**
```swift
#if DEBUG
OnboardingView.resetOnboarding()
#endif
```

---

## 5 Onboarding Screens

### Screen 1: Private Memory Layer

**Purpose:** Explain what Neuroline is

**Title:**
```
Your private memory layer
```

**Subtitle:**
```
Capture thoughts, ideas, reminders, and reflections before they disappear.
```

**Visual:** `MemoryOrbVisual`
- Large animated fluidic memory orb
- Soft lavender/blue gradients
- 6 orbiting memory nodes
- Gentle breathing pulse (3s cycle)
- Nodes rotate slowly (40s cycle)
- Central orb 160pt diameter
- Background glow 280pt with blur

**Animation:**
- Orb pulses: scale 1.0 → 1.05
- Glow pulses: scale 1.0 → 1.1
- Nodes orbit continuously
- All disabled with Reduce Motion

**CTA:** Continue

---

### Screen 2: Capture by Voice or Text

**Purpose:** Explain capture functionality

**Title:**
```
Speak or type what's on your mind
```

**Subtitle:**
```
Turn fleeting thoughts into searchable memories with voice or text capture.
```

**Visual:** `VoiceCaptureVisual`
- Central microphone orb (120pt)
- 3 expanding listening rings
- 5 animated waveform bars
- Transcript card slides in after 1s

**Transcript Example:**
```
"I felt clearer after my morning walk."

🔒 Processed privately on this device
```

**Animation:**
- Listening rings pulse outward
- Rings opacity: 0.5 → 0.2
- Rings scale: 1.0 → 1.0-1.3 (staggered)
- Waveform bars animate with sine wave
- Transcript card slides from bottom with spring

**CTA:** Continue

---

### Screen 3: Ask Your Memory

**Purpose:** Explain semantic recall

**Title:**
```
Ask your memory anything
```

**Subtitle:**
```
Neuroline recalls related thoughts by meaning, not just exact words.
```

**Visual:** `RecallPreviewVisual`
- Search query card appears first
- Answer card fades in below
- 3 memory chips connect with animation

**Content:**

Query:
```
🔍 When did I feel clear?
```

Answer:
```
✨ ANSWER

A quiet morning and your walk both connected with feeling lighter.
```

Memory Chips:
```
🔵 morning walk
🔵 quiet morning
🔵 clarity
```

**Animation:**
- Query appears: fade + slide from top (0s)
- Answer appears: fade + slide from bottom (0.6s delay)
- Chips appear: scale + fade (1.2s delay)
- Answer has gradient violet→blue border
- Violet glow shadow

**CTA:** Continue

---

### Screen 4: Notice Patterns

**Purpose:** Explain reflection insights

**Title:**
```
Notice what keeps coming back
```

**Subtitle:**
```
Private reflections help you see patterns across your thoughts over time.
```

**Visual:** `ReflectionPreviewVisual`
- Connected thread path in background
- 2 insight cards appear with stagger

**Insight Cards:**

Card 1:
```
🔄 RECURRING PATTERN

Rest keeps returning

Several related thoughts point toward slowing down and needing more space.
```

Card 2:
```
🔄 RECURRING PATTERN

Quiet moments bring clarity

A few memories connect walking or calm mornings with feeling clearer.
```

**Animation:**
- Thread path draws with trim animation (1.5s)
- Cards stagger in: fade + slide from bottom
- Card 1: 0.3s delay
- Card 2: 0.4s delay (0.1s after card 1)
- Dashed gradient thread (violet → blue → violet)

**CTA:** Continue

---

### Screen 5: Private by Design

**Purpose:** Explain privacy and trust

**Title:**
```
Private by design
```

**Subtitle:**
```
Your memories stay on your iPhone. Voice, recall, and reflections run on device.
```

**Visual:** `PrivacyVisual`
- Phone-shaped glass container (180x240pt)
- 7 memory nodes inside phone
- Lock shield icon above phone
- 3 trust chips below

**Trust Chips:**
```
🚫 No account required
💻 On-device AI
📤 Export or delete anytime
```

**Animation:**
- Memory nodes appear with scale + fade (0s)
- Lock icon appears with scale + fade (0.3s delay)
- Lock has violet glow and shadow
- Trust chips stagger in: fade + slide from bottom (0.8s delay)
- Each chip 0.05s delay

**CTA:** Start using Neuroline

**Secondary:** Skip

---

## Navigation & Interaction

### Page Indicator

**Design:** Premium tappable indicator (not tiny dots)

**Layout:**
- 5 buttons in horizontal capsule
- Glass background with ultra thin material
- Adaptive border
- Elevated shadow

**Each Button:**
- Icon (screen-specific)
- Label (short screen name)
- Active state: violet color, larger size, background circle
- Inactive state: tertiary color, smaller size
- 44pt tap target

**Screens:**
1. ✨ Memory
2. 🎤 Capture
3. 🔍 Recall
4. 📈 Patterns
5. 🔒 Private

**Interaction:**
- Tap any button to jump to that screen
- Scale animation on press
- Spring animation on state change

### Button Controls

**Continue Button:**
- Appears on screens 1-4
- Gradient violet→blue fill
- White text
- White inner border gradient
- Violet shadow glow
- Full width
- 16pt vertical padding
- Advances to next screen

**Start Using Neuroline Button:**
- Appears only on screen 5
- Same styling as Continue
- Completes onboarding
- Shows main app

**Skip Button:**
- Top-right of all screens
- Tertiary text style
- Small padding
- Completes onboarding
- Shows main app

### Gestures

**Horizontal Swipe:**
- Swipe left → next screen (if available)
- Swipe right → previous screen (if available)
- Threshold: 50pt horizontal
- Must be mostly horizontal (not vertical)
- Spring animation

**Tap on Page Indicator:**
- Jump to any screen directly

---

## Animation & Motion

### Page Transitions

**When changing pages:**
1. Current content fades out (0.2s)
2. New visual fades in (0.4s) with 0.3s delay
3. New title fades in (0.3s) with 0.4s total delay
4. New subtitle fades in (0.3s) with 0.5s total delay

**Stagger creates smooth flow:**
- Visual → Title → Subtitle
- Each layer appears before next starts

### Individual Screen Animations

**Memory Orb (Screen 1):**
- Breathing pulse: 3.0s ease-in-out repeat
- Node orbit: 40.0s linear repeat
- Scale and opacity changes

**Voice Capture (Screen 2):**
- Listening rings: 2.0s ease-in-out repeat
- Waveform: 1.5s linear repeat with sine wave
- Transcript: 0.6s spring delay

**Recall Preview (Screen 3):**
- Query: immediate
- Answer: 0.6s spring delay
- Chips: 1.2s spring delay

**Reflection Preview (Screen 4):**
- Thread draws: 1.5s ease-out
- Cards stagger: 0.3s + 0.4s

**Privacy Visual (Screen 5):**
- Nodes: immediate
- Lock: 0.3s spring delay
- Chips: 0.8s base + 0.05s each

### Reduce Motion

**When enabled:**
- All decorative animations disabled
- Breathing, pulsing, orbiting removed
- Simple opacity fades only
- Core transitions preserved
- Content appears immediately

---

## Design System Integration

### Colors

**Light Mode:**
- Canvas: Warm pearl
- Surfaces: Frosted white glass
- Text: Deep graphite
- Accents: Neural violet, Memory blue
- Borders: Subtle gray

**Dark Mode:**
- Canvas: Deep graphite
- Surfaces: Dark glass
- Text: Warm off-white
- Accents: Same violet/blue
- Borders: Dark subtle

**Uses:** `NeurolineMemoryOS.Colors.*`

### Typography

- **Title:** `NeurolineMemoryOS.Typography.largeTitle()` (24pt Bold Manrope)
- **Subtitle:** `NeurolineMemoryOS.Typography.body()` (14pt Regular Manrope)
- **Button:** `NeurolineMemoryOS.Typography.buttonLabel()` (15pt SemiBold Manrope)
- **Micro Labels:** `NeurolineMemoryOS.Typography.micro()` (10pt SemiBold uppercase)
- **Caption:** `NeurolineMemoryOS.Typography.caption()` (12pt Medium)

### Spacing

- Top safe area: `NeurolineMemoryOS.Spacing.xxl` (48pt)
- Horizontal padding: `NeurolineMemoryOS.Spacing.xl` (24pt)
- Between elements: `NeurolineMemoryOS.Spacing.md` (16pt)
- Bottom padding: `NeurolineMemoryOS.Spacing.xl` (24pt)

### Radius

- Buttons: `NeurolineMemoryOS.Radius.xl` (24pt)
- Cards: `NeurolineMemoryOS.Radius.lg` (20pt)
- Small cards: `NeurolineMemoryOS.Radius.md` (16pt)

### Shadows

- Primary button: Violet 30% opacity, 16pt radius, 6pt Y
- Cards: `NeurolineMemoryOS.Elevation.card()` (standard elevation)
- Page indicator: 12pt radius, 4pt Y

---

## Files Created

### Core Files

1. **`OnboardingView.swift`**
   - Main onboarding container
   - Page state management
   - Navigation logic
   - Button controls
   - Swipe gestures
   - Completion callback

2. **`OnboardingVisuals.swift`**
   - `MemoryOrbVisual` - Screen 1 visual
   - `VoiceCaptureVisual` - Screen 2 visual
   - `RecallPreviewVisual` - Screen 3 visual
   - `ReflectionPreviewVisual` - Screen 4 visual
   - `PrivacyVisual` - Screen 5 visual

3. **`OnboardingPageIndicator.swift`**
   - Premium tappable page indicator
   - 5 buttons with icons + labels
   - Active/inactive states
   - Glass styling

4. **`OnboardingStateStore.swift`**
   - State management enum
   - AppStorage key: `"hasCompletedOnboarding"`

### Integration Files

5. **`LaunchLandingView.swift`** (existing, uses onboarding)
   - `AppLaunchRootView` - Root coordinator
   - Splash → Onboarding → Main App flow

6. **`SceneDelegate.swift`** (existing, uses root)
   - Sets `AppLaunchRootView` as root view

---

## Accessibility

### VoiceOver

**All interactive elements announce:**
- Skip button: "Skip, button"
- Continue button: "Continue, button"
- Start button: "Start using Neuroline, button"
- Page indicators: "[Screen name], button, [selected/not selected]"

**Content announcements:**
- Titles, subtitles, and visual content descriptions

### Tap Targets

**All buttons meet 44x44pt minimum:**
- Skip button: Generous padding
- Continue/Start button: Full width, 16pt vertical
- Page indicator buttons: 44pt width each

### Dynamic Type

- All text uses scalable fonts
- Layout adapts to larger text sizes
- Content remains readable at all sizes

### Reduce Motion

- All decorative animations disabled
- Breathing, pulsing, orbiting removed
- Only essential opacity fades
- No disorienting motion
- Core functionality preserved

### Contrast

**Light Mode:**
- Text on pearl: Excellent
- Violet on white: Passes WCAG AA

**Dark Mode:**
- Off-white on graphite: Excellent
- Violet on dark: Passes WCAG AA

**Active indicators:**
- Violet vs tertiary: Clear difference
- Easy to identify current screen

---

## Edge Cases

### Small Screens

- Content scales gracefully
- Minimum font sizes
- Spacing adjusts
- Visuals fit within constraints
- No clipping under home indicator

### Large Screens

- Content centered
- Maximum width constraints
- Proper spacing maintained
- Visuals scale proportionally

### Landscape

- Content adapts to available space
- Visuals may scale down
- Text remains readable
- Controls accessible

### Interrupted Flow

**If user closes app mid-onboarding:**
- Onboarding state persists
- Will resume on next launch
- Can skip anytime
- No data loss

**If user skips:**
- Onboarding immediately completes
- Goes directly to main app
- Never shows again
- Can't undo (unless app reinstalled)

---

## Debug & Testing

### Reset Onboarding (Debug Only)

```swift
#if DEBUG
OnboardingView.resetOnboarding()
#endif
```

This resets the `hasCompletedOnboarding` flag to `false` so onboarding shows again on next launch.

### Testing Checklist

**Functionality:**
- [ ] Shows after splash on first launch
- [ ] Does not show on subsequent launches
- [ ] Skip button completes onboarding
- [ ] Continue advances to next screen
- [ ] Start button completes onboarding
- [ ] Page indicator buttons jump to screens
- [ ] Swipe left advances (when available)
- [ ] Swipe right goes back (when available)
- [ ] Cannot swipe past first/last screen
- [ ] Completion sets persistent flag
- [ ] Debug reset works

**Visuals:**
- [ ] Memory orb breathes and orbits
- [ ] Voice capture shows waveform + transcript
- [ ] Recall preview shows query → answer → chips
- [ ] Reflection preview draws thread + cards
- [ ] Privacy visual shows lock + nodes + chips
- [ ] All animations smooth
- [ ] Light mode looks premium
- [ ] Dark mode looks premium

**Page Indicator:**
- [ ] 5 buttons visible with icons + labels
- [ ] Active screen highlighted (violet, larger)
- [ ] Inactive screens tertiary (smaller)
- [ ] Tap any button switches screens
- [ ] Glass background visible
- [ ] Shadow/elevation present

**Animation:**
- [ ] Page transitions stagger nicely
- [ ] Visual fades in first
- [ ] Title fades in second
- [ ] Subtitle fades in third
- [ ] Reduce Motion disables decorative animations
- [ ] Reduce Motion preserves content
- [ ] No jarring transitions

**Accessibility:**
- [ ] VoiceOver announces all elements
- [ ] All buttons meet 44pt tap target
- [ ] Text scales with Dynamic Type
- [ ] Reduce Motion respected
- [ ] Contrast excellent in both modes
- [ ] Page indicator announces selection state

**Edge Cases:**
- [ ] Works on small iPhones (SE)
- [ ] Works on large iPhones (Pro Max)
- [ ] Landscape mode acceptable
- [ ] No content clipping
- [ ] Safe areas respected
- [ ] Interrupted flow recovers gracefully

---

## Copy Tone & Voice

**Principles:**
- Warm and calm
- Premium but approachable
- Clear and emotionally resonant
- Not technical or jargon-heavy

**What to avoid:**
- Model names (Whisper, LLaMA, SmolLM)
- Technical terms (embeddings, vectors, quantization)
- AI buzzwords (RAG, transformers)
- Medical/diagnosis claims
- Productivity guilt language

**What to use:**
- Memory, thoughts, reflections
- Private, on-device, local
- Recall, patterns, connections
- Your mind, your memories
- Capture, understand, notice

---

## Performance

### Optimization

**Animations:**
- Native SwiftUI animations only
- No heavy third-party libraries
- Respects Reduce Motion
- Efficient state updates

**Visuals:**
- Lightweight components
- No heavy images or assets
- SF Symbols for icons
- Gradient fills (no images)

**Memory:**
- Single StateObject for appearance
- Local @State for page
- No retained heavy objects
- Efficient animation cleanup

**Battery:**
- Animations pause when not visible
- No continuous high-CPU tasks
- Respects system preferences
- Light rendering load

---

## Summary

**What Was Built:**
- 5-screen premium onboarding flow
- Animated fluidic visuals for each screen
- Premium tappable page indicator
- Full-screen immersive design
- Light and dark mode support
- Complete accessibility support
- Swipe and tap navigation
- Persistent state management
- Debug reset capability

**User Experience:**
- First launch only
- Can skip anytime
- Can swipe or tap to navigate
- Beautiful animations
- App Store-quality polish
- Emotionally warm introduction
- Clear feature explanation
- Trust-building final screen

**Integration:**
- Works with existing splash
- Preserves all app functionality
- Uses Memory OS design system
- No breaking changes
- Clean architecture
- Easy to maintain

---

**End of Onboarding Flow Documentation**
