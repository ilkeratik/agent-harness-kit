# Deep Modules & Seam Discipline

Distilled from John Ousterhout (*A Philosophy of Software Design*), Michael Feathers (*Working Effectively with Legacy Code*), and Matt Pocock (`codebase-design`).

## Core Vocabulary
- **Module**: Any unit with an interface and an implementation (function, class, package, or service slice).
- **Interface**: Everything a caller must know to use the module safely—types, invariants, ordering rules, error semantics, and performance bounds.
- **Depth (Leverage)**: Behavior delivered per unit of interface complexity.
  - **Deep Module (Goal)**: Small, obvious interface hiding substantial internal logic.
  - **Shallow Module (Avoid)**: Wide parameter lists, leaky config objects, or thin pass-through wrappers whose interface is nearly as complex as the body.
- **Seam**: Place where behavior can be varied or tested via an adapter without editing callers.

## 4 Rules Before Extracting a Module or Interface
1. **The Two-Adapter Rule**: One concrete implementation means a hypothetical seam—keep it direct. Two real implementations (e.g., Postgres adapter + fast in-memory fake, or two real providers) justify an interface seam.
2. **The Deletion Test**: Imagine deleting the module and inlining it. If total complexity shrinks, it was a shallow pass-through—delete it. If complexity explodes across `N` callers, the module earns its keep.
3. **The Interface Is the Test Surface**: Callers and tests must cross the exact same public seam. If testing requires poking private state or mocking 6 internal helpers, redesign the seam:
   - *Accept dependencies* (pass collaborators/clock/IO at boundary) instead of instantiating globals inside.
   - *Separate pure decisions from side effects* (Functional Core, Imperative Shell): compute a pure plan/value first, test it exhaustively without mocks, then execute thin IO wiring.
4. **Pull Complexity Downward**: It is better for one module implementation to handle tricky defaults/retries internally than to force every caller to pass 5 coordination flags.
