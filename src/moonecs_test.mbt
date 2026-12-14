///|
test "generational entity, required components, hook/observer order and relations" {
  let w = @moonecs.world()
  let global_tf = w.register_component("GlobalTransform", default_val="id")
  let tf = w.register_component(
    "Transform",
    required=[global_tf],
    default_val="0,0",
  )
  let sprite = w.register_component("Sprite", required=[tf], default_val="rect")

  w.on_hook(sprite, fn(_, _) { () })
  w.observe("watch_sprite", fn(_) { () })

  let e1 = w.spawn()
  w.insert(e1, sprite, "hero")
  assert_true(w.has(e1, global_tf))
  assert_true(w.has(e1, tf))
  assert_eq(w.get(e1, sprite), Some("hero"))

  // Verify Hook runs before Observer on insert
  let insert_idx = w.event_log.search("hook:OnInsert").unwrap()
  let obs_idx = w.event_log.search("observer:watch_sprite").unwrap()
  assert_true(insert_idx < obs_idx)

  let parent = w.spawn()
  w.set_parent(e1, parent)
  assert_eq(w.parent_of(e1), Some(parent))
  assert_eq(w.children_of(parent), [e1])

  w.despawn(e1)
  assert_false(w.is_alive(e1))
  assert_eq(w.children_of(parent), [])
  let e2 = w.spawn()
  assert_eq(e2.index, e1.index)
  assert_eq(e2.generation, 1)
  assert_false(w.is_alive(e1))
}

///|
test "conflict-free dag schedule waves and deferred commands" {
  let w = @moonecs.world()
  let pos = w.register_component("Pos", default_val="0")
  let vel = w.register_component("Vel", default_val="1")
  let e = w.spawn()
  w.insert(e, pos, "0")
  w.insert(e, vel, "1")

  let sched = @moonecs.schedule()
  sched.add_system("move_a", @moonecs.access(writes=[pos]), fn(world) {
    world.insert(e, pos, "10")
  })
  sched.add_system("move_b", @moonecs.access(writes=[pos]), fn(world) {
    world.insert(e, pos, "20")
  })
  sched.add_system("read_vel", @moonecs.access(reads=[vel]), fn(_) { () })

  let waves = sched.run(w)
  assert_eq(waves.length(), 2)
  assert_eq(w.get(e, pos), Some("20"))
}
