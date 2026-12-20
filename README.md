<p align="center">
  <img src="docs/assets/logo.svg" width="72" height="72" alt="moonecs logo">
</p>

# Entity Component System for MoonBit Stack

**moonecs** is a data-driven entity component system for MoonBit. It pairs generational entity handles with archetype tables and sparse-set storage, expands required components recursively, runs component hooks and observers in a deterministic order, keeps parent/child relations consistent in both directions, and derives conflict-free execution waves from each system's declared read and write sets.

<p>
  <a href="https://moonbitstack.github.io/moonecs/">Home</a> ·
  <a href="https://moonbitstack.github.io/moonecs/guide.html">Guide</a> ·
  <a href="https://moonbitstack.github.io/moonecs/api.html">API reference</a> ·
  <a href="https://mooncakes.io/docs/moonbitstack/moonecs">mooncakes</a>
</p>

## Highlights

- **Generational entities.** A handle is a slot `index` plus a `generation`; after despawn the slot is reused with the next generation, so stale handles fail `is_alive` instead of touching a new entity.
- **Dual storage.** Each component is registered as `StorageKind::Table` (archetype table, default) or `StorageKind::Sparse` (sparse set).
- **Required components.** `required=[...]` on `register_component` expands depth-first before the declared component is written.
- **Deterministic lifecycle.** Insert fires hooks (`OnAdd` or `OnReplace`, then `OnInsert`) before observers; remove fires observers before the `OnRemove` hook.
- **First-class relations.** `set_parent`, `parent_of` and `children_of` maintain both sides and clean up on reparent or despawn.
- **Conflict-free schedule.** Systems declare reads and writes through `@moonecs.access`; conflicting pairs become edges and topological generations become waves, executed sequentially by `run` or in parallel by `run_parallel`.
- **Deferred structural edits.** `queue` and `flush` apply `SetComponent` and `Despawn` commands after a system returns.
- **Open extension point.** Third-party subsystems implement the `pub(open) trait Plugin` without modifying the core.

## Install

```text
moon add moonbitstack/moonecs
```

The module supports all four compilation targets: `wasm`, `wasm-gc`, `js` and `native`.

## Quick start

```moonbit
test "readme_quick_start" {
  let w = @moonecs.world()
  let pos = w.register_component("Pos", default_val="0,0")
  let vel = w.register_component("Vel", default_val="1,0")
  let sprite = w.register_component("Sprite", required=[pos], default_val="hero")
  let e = w.spawn()
  w.insert(e, sprite, "player")
  assert_true(w.has(e, pos))
  assert_eq(w.get(e, pos), Some("0,0"))
  assert_eq(w.get(e, sprite), Some("player"))
}
```

A schedule turns declared access sets into waves:

```moonbit
test "readme_schedule" {
  let w = @moonecs.world()
  let pos = w.register_component("Pos", default_val="0")
  let vel = w.register_component("Vel", default_val="1")
  let sprite = w.register_component("Sprite", default_val="s")
  let sched = @moonecs.schedule()
  sched.add_system("move", @moonecs.access(reads=[vel], writes=[pos]), fn(_) { () })
  sched.add_system("animate", @moonecs.access(reads=[sprite], writes=[sprite]), fn(_) { () })
  sched.add_system("render", @moonecs.access(reads=[pos, sprite]), fn(_) { () })
  let waves = sched.run(w)
  assert_eq(waves.length(), 2)
  assert_eq(waves[0].length(), 2)
  assert_eq(waves[1], ["render"])
}
```

## Packages

| Package | Responsibility | Depends on |
|:--|:--|:--|
| `moonecs` | Root facade: `world()`, `schedule()` and `access()` | `spec`, `world`, `sched` |
| `moonecs/spec` | Contracts: `Entity`, `ComponentId`, `ComponentMeta`, `StorageKind`, `HookEvent`, `Trigger`, `AccessSet` and `Plugin` | MoonBit core |
| `moonecs/world` | Storage and runtime: slots, masks, columnar data, hooks, observers, relations and command queue | `spec`, `moonstl` |
| `moonecs/sched` | System entries, conflict graph, waves and parallel dispatch | `spec`, `world`, `moongraph`, `moonsync` |
| `moonecs/laws` | Pure propositions checked with `moon prove` | MoonBit core |

## Interface overview

| Area | Entry points |
|:--|:--|
| Constructors | `@moonecs.world()`, `@moonecs.schedule()`, `@moonecs.access(reads~, writes~)` |
| Registration | `World::register_component(name, storage~, required~, default_val~) -> ComponentId` |
| Spawning | `World::spawn() -> Entity`, `World::despawn(entity)`, `World::is_alive(entity) -> Bool` |
| Components | `World::insert(entity, component, value)`, `World::remove(entity, component)`, `World::has`, `World::get`, `World[(entity, component)] = value` |
| Queries and ticks | `World::query1(component) -> Array[Entity]`, `World::changed_since(entity, component, tick) -> Bool`, `World::advance_tick() -> Int32` |
| Lifecycle | `World::on_hook(component, callback)`, `World::observe(name, callback)` receiving `Trigger` |
| Relations | `World::set_parent(child, parent)`, `World::parent_of(entity) -> Entity?`, `World::children_of(entity) -> Array[Entity]` |
| Deferred edits | `World::queue(Command::SetComponent(..) | Command::Despawn(..))`, `World::flush()` |
| Scheduling | `Schedule::add_system(name, access, run_fn, after~)`, `Schedule::build_waves()`, `Schedule::run(world)`, `Schedule::run_parallel(world, schedule~, grain~)` |
| Access analysis | `AccessSet::new(reads~, writes~)`, `AccessSet::conflicts_with(other) -> Bool` |
| Extension | `pub(open) trait Plugin { fn name(Self) -> String; fn build(Self, Array[String]) -> Unit }` |

## Behaviour notes

- **`insert` order.** Missing required components are inserted first, recursively. Then hooks run: `OnAdd` for a new component or `OnReplace` for an existing one, followed by `OnInsert`. Observers receive `Trigger` for the insert last.
- **`remove` order.** Observers receive `OnRemove` first, then the component hook runs, then the stored value and mask bit are released.
- **`despawn`.** Both parent and children links are detached, every present component is removed, the slot generation is incremented and the slot returns to the free list. The next `spawn` reuses the slot with its new generation.
- **Schedule conflicts.** Two systems conflict when either writes a component the other writes or reads. `after` adds an explicit edge on top of conflicts. Waves with more than one system are dispatched through `@par.par_for` by `run_parallel`; single-system waves run inline.

## Example

The `01-ecs-world` example wires required components, an entity and a one-system schedule:

```text
moon run src/examples/01-ecs-world --target native
```

## Documentation

- [Home and interactive workbench](https://moonbitstack.github.io/moonecs/)
- [Progressive guide](https://moonbitstack.github.io/moonecs/guide.html)
- [Complete API reference](https://moonbitstack.github.io/moonecs/api.html)
- [Live workbench](https://moonbitstack.github.io/moonecs/bench.html)

## Conformance

CI verifies all targets on `ubuntu-26.04`, `macos-26`, and `windows-2025`, and runs a parallel `conformance` job covering `moon prove src/laws` formal invariants, `scripts/verify_ecs_ref.py`, `moon test` conformance suite.

## License

Apache-2.0. See [LICENSE](LICENSE).
