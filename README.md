# moonecs

Data-driven ECS in MoonBit: generational `Entity` handles, `BitSet` archetype/sparse storage, recursive required components, `ComponentHooks`, `Observer` triggers, bidirectional `ChildOf`/`Children` relations, and conflict-free DAG `Schedule`.

## Quick Start

```moonbit
test "readme_quick_start" {
  let w = @moonecs.world()
  let tf = w.register_component("Transform", default_val="0,0")
  let sprite = w.register_component("Sprite", required=[tf])
  let e = w.spawn()
  w.insert(e, sprite, "hero")
  assert_true(w.has(e, tf))
}
```

## Conformance

- Sparse-set / archetype query invariants, generational handles, and schedule DAG ordering proved in `src/laws` (`moon prove src/laws`) and checked via `scripts/verify_ecs_ref.py`.
