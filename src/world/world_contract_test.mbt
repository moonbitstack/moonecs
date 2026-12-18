///|
test "required components expand depth-first with defaults" {
  let w = @world.World::new()
  let pos = w.register_component("Pos", default_val="0,0")
  let vel = w.register_component("Vel", default_val="1,0")
  let sprite = w.register_component(
    "Sprite",
    required=[pos, vel],
    default_val="hero",
  )
  let e = w.spawn()
  w.insert(e, sprite, "player")
  assert_true(w.has(e, pos))
  assert_true(w.has(e, vel))
  assert_eq(w.get(e, pos), Some("0,0"))
  assert_eq(w.get(e, vel), Some("1,0"))
  assert_eq(w.get(e, sprite), Some("player"))
}

///|
test "insert fires hooks before observers and remove reverses" {
  let w = @world.World::new()
  let pos = w.register_component("Pos", default_val="0,0")
  let e = w.spawn()
  w.insert(e, pos, "0,0")
  let trace : Array[String] = []
  w.on_hook(pos, fn(_, ev) {
    trace.push(
      match ev {
        @spec.HookEvent::OnAdd => "hook:add"
        @spec.HookEvent::OnInsert => "hook:insert"
        @spec.HookEvent::OnReplace => "hook:replace"
        @spec.HookEvent::OnRemove => "hook:remove"
      },
    )
  })
  w.observe("audit", fn(t) {
    trace.push(
      match t.event {
        @spec.HookEvent::OnAdd => "observer:add"
        @spec.HookEvent::OnInsert => "observer:insert"
        @spec.HookEvent::OnReplace => "observer:replace"
        @spec.HookEvent::OnRemove => "observer:remove"
      },
    )
  })
  w.insert(e, pos, "1,1")
  assert_eq(trace, ["hook:replace", "hook:insert", "observer:insert"])
  trace.clear()
  w.remove(e, pos)
  assert_eq(trace, ["observer:remove", "hook:remove"])
}

///|
test "despawn detaches relations and reuses the slot with the next generation" {
  let w = @world.World::new()
  let a = w.spawn()
  let b = w.spawn()
  let c = w.spawn()
  w.set_parent(b, a)
  w.set_parent(c, a)
  w.set_parent(b, c)
  assert_eq(w.children_of(a), [c])
  assert_eq(w.children_of(c), [b])
  assert_eq(w.parent_of(b), Some(c))
  w.set_parent(b, b)
  assert_eq(w.parent_of(b), Some(c))
  w.despawn(a)
  assert_false(w.is_alive(a))
  assert_eq(w.children_of(a).length(), 0)
  assert_eq(w.parent_of(c), None)
  let d = w.spawn()
  assert_eq(d.index, a.index)
  assert_eq(d.generation, a.generation + 1)
  assert_false(w.is_alive(a))
  assert_true(w.is_alive(d))
}

///|
test "changed_since follows ticks and sparse components remove cleanly" {
  let w = @world.World::new()
  let shield = w.register_component(
    "Shield",
    storage=@spec.StorageKind::Sparse,
    default_val="50",
  )
  let e = w.spawn()
  w.insert(e, shield, "50")
  let t = w.advance_tick()
  assert_false(w.changed_since(e, shield, t))
  w.insert(e, shield, "80")
  assert_true(w.changed_since(e, shield, t))
  w.remove(e, shield)
  assert_false(w.has(e, shield))
  assert_eq(w.get(e, shield), None)
  assert_eq(w.query1(shield).length(), 0)
}

///|
test "queued commands stay pending until flush" {
  let w = @world.World::new()
  let pos = w.register_component("Pos", default_val="0")
  let e = w.spawn()
  w.queue(SetComponent(e, pos, "5"))
  assert_false(w.has(e, pos))
  w.flush()
  assert_eq(w.get(e, pos), Some("5"))
  w.queue(Despawn(e))
  assert_true(w.is_alive(e))
  w.flush()
  assert_false(w.is_alive(e))
}
