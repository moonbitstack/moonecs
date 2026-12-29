///|
test "paged SparseSet handles cross-page insert, update, swap_remove" {
  let ss : @world.SparseSet[Int32] = @world.SparseSet::new(page_size=4)
  assert_true(ss.insert(0, 10))
  assert_true(ss.insert(5, 50))
  assert_true(ss.insert(11, 110))
  assert_false(ss.insert(5, 55))
  assert_eq(ss.length(), 3)
  assert_eq(ss.get(5), Some(55))
  assert_eq(ss.remove(0), Some(10))
  assert_eq(ss.length(), 2)
  assert_false(ss.contains(0))
  assert_eq(ss.get(11), Some(110))
  assert_eq(ss.get(5), Some(55))
}

///|
test "Table and Sparse storage stay identical under mixed operations" {
  let w = @world.World::new()
  let t = w.register_component("Tab", storage=@spec.StorageKind::Table)
  let s = w.register_component("Spr", storage=@spec.StorageKind::Sparse)
  let es : Array[@spec.Entity] = []
  for i = 0; i < 12; i = i + 1 {
    let e = w.spawn()
    es.push(e)
    w.insert(e, t, i.to_string())
    w.insert(e, s, i.to_string())
  }
  for i = 0; i < 12; i = i + 3 {
    w.remove(es[i], t)
    w.remove(es[i], s)
  }
  for i = 1; i < 12; i = i + 2 {
    let v = (i * 10).to_string()
    w.insert(es[i], t, v)
    w.insert(es[i], s, v)
  }
  for e in es {
    assert_eq(w.get(e, t), w.get(e, s))
  }
  assert_eq(w.query1(t), w.query1(s))
}

///|
test "EcsConfig resolves via moonknob and checked spawn enforces limit" {
  let cfg = @spec.EcsConfig::resolve(max_entities=2, max_components=3)
  assert_eq(cfg.max_entities, 2)
  assert_eq(cfg.max_components, 3)
  let w = @world.World::with_config(cfg)
  ignore(try! w.spawn_checked())
  ignore(try! w.spawn_checked())
  let over = try {
    ignore(w.spawn_checked())
    false
  } catch {
    @spec.EcsError::LimitExceeded(kind="entities", limit=2) => true
    _ => false
  }
  assert_true(over)
}

///|
test "indexed component and entity observers trigger selectively" {
  let w = @world.World::new()
  let a = w.register_component("A")
  let b = w.register_component("B")
  let e1 = w.spawn()
  let e2 = w.spawn()
  let hits : Array[String] = []
  w.observe_component(a, "only_a", fn(t) {
    hits.push("a:" + t.entity.index.to_string())
  })
  w.observe_entity(e1, "only_e1", fn(t) {
    hits.push("e1:" + t.component.id.to_string())
  })
  w.insert(e2, b, "x")
  assert_eq(hits.length(), 0)
  w.insert(e1, a, "y")
  assert_eq(hits, ["a:0", "e1:0"])
}

///|
test "first-class Pair relations, symmetry, cycle check, and cascade despawn" {
  let w = @world.World::new()
  let root = w.spawn()
  let mid = w.spawn()
  let leaf = w.spawn()
  try! w.set_parent_checked(mid, root)
  try! w.set_parent_checked(leaf, mid)
  assert_eq(w.ancestors_of(leaf).length(), 2)
  assert_eq(w.descendants_of(root).length(), 2)
  let cyc = try {
    w.set_parent_checked(root, leaf)
    false
  } catch {
    @spec.EcsError::CycleInRelation(..) => true
    _ => false
  }
  assert_true(cyc)
  let ally = w.register_relation("Ally", flags={
    exclusive: false,
    symmetric: true,
    transitive: false,
    cascade: false,
  })
  w.add_pair(mid, @spec.Pair::new(ally, leaf))
  assert_eq(w.targets_of(leaf, ally), [mid])
  w.despawn_recursive(root)
  assert_false(w.is_alive(root))
  assert_false(w.is_alive(mid))
  assert_false(w.is_alive(leaf))
}

///|
test "added/changed/removed ticks, QueryFilter, resources, and double-buffered events" {
  let w = @world.World::new()
  let pos = w.register_component("Pos")
  let tag = w.register_component("Tag", storage=@spec.StorageKind::Sparse)
  let e1 = w.spawn()
  let e2 = w.spawn()
  w.insert(e1, pos, "1")
  w.insert(e2, pos, "2")
  w.insert(e2, tag, "static")
  let t2 = w.advance_tick()
  w.insert(e1, pos, "9")
  assert_false(w.added_since(e1, pos, t2))
  assert_true(w.changed_since(e1, pos, t2))
  assert_eq(
    w.query(@world.QueryFilter::new(with_comps=[pos], without_comps=[tag])),
    [e1],
  )
  w.remove(e2, tag)
  assert_true(w.removed_since(e2, tag, t2))

  let score = w.register_resource("Score", initial="10")
  assert_true(w.has_resource(score))
  assert_eq(w.get_resource(score), Some("10"))
  w.insert_resource(score, "25")
  assert_true(w.resource_changed_since(score, t2))
  w.remove_resource(score)
  assert_false(w.has_resource(score))

  w.send_event("hit", "e1")
  assert_eq(w.read_events("hit"), ["e1"])
  w.update_events()
  assert_eq(w.read_events("hit"), ["e1"])
  w.update_events()
  assert_eq(w.read_events("hit"), [])
}

///|
test "deterministic World snapshot and restore preserve state byte-for-byte" {
  let w = @world.World::new()
  let pos = w.register_component("Pos")
  let shield = w.register_component("Shield", storage=@spec.StorageKind::Sparse)
  let a = w.spawn()
  let b = w.spawn()
  w.insert(a, pos, "10,20")
  w.insert(b, pos, "30,40")
  w.insert(b, shield, "99")
  w.set_parent(b, a)
  let snap1 = w.snapshot()

  // Mutate world and then restore
  w.insert(a, pos, "999,999")
  w.despawn(b)
  let w2 = @world.World::new()
  ignore(w2.register_component("Pos"))
  ignore(w2.register_component("Shield", storage=@spec.StorageKind::Sparse))
  try! w2.restore(snap1)
  let snap2 = w2.snapshot()
  assert_eq(snap1, snap2)
  assert_eq(w2.get(a, pos), Some("10,20"))
  assert_eq(w2.get(b, shield), Some("99"))
  assert_eq(w2.parent_of(b), Some(a))
}
