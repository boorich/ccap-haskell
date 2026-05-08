# ccap

A Haskell formalization of **C_cap**, the capability category underlying DCAP
(Capability Categories in DCAP). It models typed tool-chaining pipelines as a
cost-enriched category and verifies the category laws with QuickCheck.

---

## Motivation

DCAP treats AI tools and data-transformation steps as **morphisms** in a
category whose **objects** are capability types (`Text`, `Image`, `JSON`, …).
Composing two tools is only valid when the output type of the first matches the
input type of the second, and every composition has an additive **cost** in ℕ.

This library makes that structure precise:

| Concept | Haskell |
|---|---|
| Objects | `CapType` |
| Morphisms | `Capability` (name, source, target, cost) |
| Identity | `capId :: CapType -> Capability` (cost = 0) |
| Composition | `capCompose :: Capability -> Capability -> Maybe Capability` |
| Cost enrichment | costs add under composition: cost(g ∘ f) = cost(f) + cost(g) |

Morphisms carry **metadata** (types + cost), not real Haskell functions. This
sidesteps function-equality undecidability and makes all five category laws
mechanically checkable.

---

## Quick start

```bash
cabal build
cabal test
```

---

## Usage

```haskell
import Ccap

-- Objects
-- CapType: Text | Image | JSON | URL | HTML | Binary | Summary | FilePath | Audio | Model3D | Bool

-- Build a morphism manually
summarize :: Capability
summarize = Capability
  { capName   = "summarize_text"
  , capSource = Text
  , capTarget = Summary
  , capCost   = 5
  }

-- Identity: id_Text : Text → Text, cost 0
idText :: Capability
idText = capId Text

-- Compose:  parse_url . summarize  ← only succeeds when types align
pipeline :: Maybe Capability
pipeline = capCompose summarize (Capability "to_json" Summary JSON 2)
-- Just (Capability { capName = "to_json . summarize_text"
--                  , capSource = Text, capTarget = JSON, capCost = 7 })

-- Types don't match → Nothing
bad :: Maybe Capability
bad = capCompose summarize (Capability "parse_url" Text URL 1)
-- Nothing

-- Pre-built examples from the DCAP domain
examples :: [Capability]
examples = exampleCaps
-- [ Capability "summarize_text"    Text    Summary 5
-- , Capability "remove_background" Image   Image   10
-- , Capability "url_to_html"       URL     HTML    3
-- , Capability "html_to_text"      HTML    Text    2
-- , Capability "text_to_json"      Text    JSON    4
-- , Capability "parse_url"         Text    URL     1
-- , Capability "json_to_text"      JSON    Text    1
-- ]
```

---

## Module overview

### `Ccap`

| Export | Description |
|---|---|
| `CapType` | Enumeration of object types |
| `Capability` | Morphism record (name, source, target, cost) |
| `capId` | Identity morphism, cost 0 |
| `capCompose` | Partial composition, `Nothing` on type mismatch |
| `cost` | Accessor for `capCost` |
| `checkLeftIdentity` | Verifies `id_B ∘ f ≡ f` |
| `checkRightIdentity` | Verifies `f ∘ id_A ≡ f` |
| `checkAssociativity` | Verifies `h ∘ (g ∘ f) ≡ (h ∘ g) ∘ f` |
| `checkCostIdentity` | Verifies `cost(id_A) = 0` |
| `checkCostComposition` | Verifies `cost(g ∘ f) = cost(f) + cost(g)` |
| `exampleCaps` | Sample DCAP capabilities |

Law-checking functions use **structural equality** (same source, target, and
cost) rather than name equality, since names are just labels.

---

## Tests

The `ccap-laws` test suite runs nine QuickCheck properties against randomly
generated morphisms:

```
============================================
C_cap Category Law Verification
============================================

--- Identity Laws ---
Left identity (id_B . f = f):       +++ OK, passed 100 tests.
Right identity (f . id_A = f):      +++ OK, passed 100 tests.
Identity idempotent (id . id = id): +++ OK, passed 100 tests.

--- Associativity ---
h . (g . f) = (h . g) . f:          +++ OK, passed 100 tests.

--- Cost Enrichment Laws ---
cost(id_A) = 0:                     +++ OK, passed 100 tests.
cost(g . f) = cost(f) + cost(g):    +++ OK, passed 100 tests.

--- Structural Properties ---
Composition preserves source:       +++ OK, passed 100 tests.
Composition preserves target:       +++ OK, passed 100 tests.
Composition is type-safe:           +++ OK, passed 100 tests.

============================================
All properties checked.
============================================
```

Run with:

```bash
cabal test
```

---

## Design notes

**Morphisms as structure, not functions.** `Capability` is a plain record
rather than a wrapped Haskell function. This is intentional: function equality
is undecidable in general, so the category laws cannot be QuickCheck-tested on
real functions. The metadata model is sufficient for planning, cost accounting,
and type-safety analysis—the actual execution can be layered on top.

**Partial composition.** `capCompose` returns `Maybe Capability` rather than
throwing an error. A `Nothing` result is the library's way of saying "these two
tools are not compatible"—the caller decides how to handle it.

**Cost enrichment over (ℕ, +, 0).** Costs are stored as `Int` but constrained
to non-negative values by the `Arbitrary` instance and by construction (identity
has cost 0, composition adds costs). A future version may use a `Natural` type
to make this invariant statically enforced.

---

## Dependencies

| Package | Version |
|---|---|
| `base` | `>= 4.14 && < 5` |
| `QuickCheck` | `>= 2.14` |

`QuickCheck` is a library dependency (not test-only) because `Arbitrary`
instances for `CapType` and `Capability` are defined in `Ccap` itself, making
them available to downstream users who want to generate random capability chains.

---

## License

MIT — see the `license` field in `ccap.cabal`.
