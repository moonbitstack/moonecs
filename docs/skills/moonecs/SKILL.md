---
name: moonecs
description: Data-driven ECS in MoonBit with generational entities, required components, hooks, observers, relations and DAG scheduling.
---

# moonecs

Use `@moonecs` for generational entities, component dependency expansion, hooks/observers, and conflict-free system waves.

```moonbit
test "skill_ecs_schedule" {
  let w = @moonecs.world()
  let pos = w.register_component("Pos")
  let s = @moonecs.schedule()
  s.add_system("sys_a", @moonecs.access(writes=[pos]), fn(_) { () })
  s.add_system("sys_b", @moonecs.access(writes=[pos]), fn(_) { () })
  let waves = s.run(w)
  assert_eq(waves.length(), 2)
}
```
