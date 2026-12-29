///|
/// Return the built-in `ChildOf` relation identifier.
pub fn World::child_of_relation(self : World) -> @spec.RelationId {
  self.child_of_id
}

///|
/// Register a custom first-class entity relation kind with behavioral flags.
pub fn World::register_relation(
  self : World,
  name : String,
  flags~ : @spec.RelationFlags = @spec.RelationFlags::none(),
) -> @spec.RelationId {
  let id = self.relations.length()
  self.relations.push(flags)
  self.relation_names.push(name)
  self.rel_out[id] = Map([])
  self.rel_in[id] = Map([])
  { id, }
}

///|
fn World::link_one(
  self : World,
  rid : Int32,
  source : @spec.Entity,
  target : @spec.Entity,
) -> Unit {
  let out_map = self.rel_out.get(rid).unwrap_or(Map([]))
  let targets = out_map.get(source.index).unwrap_or([])
  if !targets.contains(target) {
    targets.push(target)
  }
  out_map[source.index] = targets
  self.rel_out[rid] = out_map
  let in_map = self.rel_in.get(rid).unwrap_or(Map([]))
  let sources = in_map.get(target.index).unwrap_or([])
  if !sources.contains(source) {
    sources.push(source)
  }
  in_map[target.index] = sources
  self.rel_in[rid] = in_map
}

///|
fn World::unlink_one(
  self : World,
  rid : Int32,
  source : @spec.Entity,
  target : @spec.Entity,
) -> Unit {
  match self.rel_out.get(rid) {
    Some(out_map) =>
      match out_map.get(source.index) {
        Some(ts) => {
          let filtered = ts.filter(fn(t) { t.index != target.index })
          if filtered.is_empty() {
            out_map.remove(source.index)
          } else {
            out_map[source.index] = filtered
          }
        }
        None => ()
      }
    None => ()
  }
  match self.rel_in.get(rid) {
    Some(in_map) =>
      match in_map.get(target.index) {
        Some(ss) => {
          let filtered = ss.filter(fn(s) { s.index != source.index })
          if filtered.is_empty() {
            in_map.remove(target.index)
          } else {
            in_map[target.index] = filtered
          }
        }
        None => ()
      }
    None => ()
  }
}

///|
/// Attach a first-class relation pair `(relation, target)` to `source`.
pub fn World::add_pair(
  self : World,
  source : @spec.Entity,
  pair : @spec.Pair,
) -> Unit {
  let rid = pair.relation.id
  let target = pair.target
  if !self.is_alive(source) ||
    !self.is_alive(target) ||
    source.index == target.index ||
    rid < 0 ||
    rid >= self.relations.length() {
    return
  }
  let flags = self.relations[rid]
  if flags.exclusive {
    let existing = self.targets_of(source, pair.relation)
    for old_t in existing {
      self.unlink_one(rid, source, old_t)
      if flags.symmetric {
        self.unlink_one(rid, old_t, source)
      }
    }
  }
  self.link_one(rid, source, target)
  if flags.symmetric {
    self.link_one(rid, target, source)
  }
}

///|
/// Remove a first-class relation pair `(relation, target)` from `source`.
pub fn World::remove_pair(
  self : World,
  source : @spec.Entity,
  pair : @spec.Pair,
) -> Unit {
  let rid = pair.relation.id
  if rid < 0 || rid >= self.relations.length() {
    return
  }
  let flags = self.relations[rid]
  self.unlink_one(rid, source, pair.target)
  if flags.symmetric {
    self.unlink_one(rid, pair.target, source)
  }
}

///|
/// Return all live targets linked from `source` by `relation`.
pub fn World::targets_of(
  self : World,
  source : @spec.Entity,
  relation : @spec.RelationId,
) -> Array[@spec.Entity] {
  if !self.is_alive(source) {
    return []
  }
  match self.rel_out.get(relation.id) {
    Some(out_map) => out_map.get(source.index).unwrap_or([]).copy()
    None => []
  }
}

///|
/// Return all live sources linked to `target` by `relation`.
pub fn World::sources_of(
  self : World,
  target : @spec.Entity,
  relation : @spec.RelationId,
) -> Array[@spec.Entity] {
  if !self.is_alive(target) {
    return []
  }
  match self.rel_in.get(relation.id) {
    Some(in_map) => in_map.get(target.index).unwrap_or([]).copy()
    None => []
  }
}

///|
/// Traverse transitive outgoing targets starting from `entity`.
pub fn World::ancestors_of(
  self : World,
  entity : @spec.Entity,
  relation~ : @spec.RelationId = self.child_of_id,
) -> Array[@spec.Entity] {
  let out : Array[@spec.Entity] = []
  let seen : Map[Int32, Bool] = Map([])
  let stack = self.targets_of(entity, relation)
  while !stack.is_empty() && out.length() < self.config.max_relation_depth {
    match stack.pop() {
      None => ()
      Some(cur) => {
        if seen.get(cur.index).unwrap_or(false) || !self.is_alive(cur) {
          continue
        }
        seen[cur.index] = true
        out.push(cur)
        for next in self.targets_of(cur, relation) {
          stack.push(next)
        }
      }
    }
  }
  out
}

///|
/// Traverse transitive incoming sources pointing to `entity`.
pub fn World::descendants_of(
  self : World,
  entity : @spec.Entity,
  relation~ : @spec.RelationId = self.child_of_id,
) -> Array[@spec.Entity] {
  let out : Array[@spec.Entity] = []
  let seen : Map[Int32, Bool] = Map([])
  let stack = self.sources_of(entity, relation)
  while !stack.is_empty() {
    match stack.pop() {
      None => ()
      Some(cur) => {
        if seen.get(cur.index).unwrap_or(false) || !self.is_alive(cur) {
          continue
        }
        seen[cur.index] = true
        out.push(cur)
        for next in self.sources_of(cur, relation) {
          stack.push(next)
        }
      }
    }
  }
  out
}

///|
fn World::detach_all_relations(self : World, e : @spec.Entity) -> Unit {
  for rid = 0; rid < self.relations.length(); rid = rid + 1 {
    match self.rel_out.get(rid) {
      Some(out_map) =>
        match out_map.get(e.index) {
          Some(targets) =>
            for t in targets.copy() {
              self.unlink_one(rid, e, t)
            }
          None => ()
        }
      None => ()
    }
    match self.rel_in.get(rid) {
      Some(in_map) =>
        match in_map.get(e.index) {
          Some(sources) =>
            for s in sources.copy() {
              self.unlink_one(rid, s, e)
            }
          None => ()
        }
      None => ()
    }
  }
}

///|
/// Attach `child` under `parent` using the built-in exclusive `ChildOf` relation.
pub fn World::set_parent(
  self : World,
  child : @spec.Entity,
  parent : @spec.Entity,
) -> Unit {
  if !self.is_alive(child) ||
    !self.is_alive(parent) ||
    child.index == parent.index {
    return
  }
  self.add_pair(child, @spec.Pair::new(self.child_of_id, parent))
}

///|
/// Attach `child` under `parent`, raising `CycleInRelation` on ancestry cycles.
pub fn World::set_parent_checked(
  self : World,
  child : @spec.Entity,
  parent : @spec.Entity,
) -> Unit raise @spec.EcsError {
  if !self.is_alive(child) {
    raise @spec.EcsError::StaleEntity(entity=child)
  }
  if !self.is_alive(parent) {
    raise @spec.EcsError::StaleEntity(entity=parent)
  }
  if child.index == parent.index {
    raise @spec.EcsError::CycleInRelation(child~, parent~)
  }
  for anc in self.ancestors_of(parent) {
    if anc.index == child.index {
      raise @spec.EcsError::CycleInRelation(child~, parent~)
    }
  }
  self.add_pair(child, @spec.Pair::new(self.child_of_id, parent))
}

///|
/// Return the parent entity linked via `ChildOf`, if any.
pub fn World::parent_of(self : World, child : @spec.Entity) -> @spec.Entity? {
  let targets = self.targets_of(child, self.child_of_id)
  if targets.is_empty() {
    None
  } else {
    Some(targets[0])
  }
}

///|
/// Return direct children linked to `parent` via `ChildOf`.
pub fn World::children_of(
  self : World,
  parent : @spec.Entity,
) -> Array[@spec.Entity] {
  self.sources_of(parent, self.child_of_id)
}

///|
/// Recursively despawn an entity and all of its `ChildOf` descendants post-order.
pub fn World::despawn_recursive(self : World, root : @spec.Entity) -> Unit {
  if !self.is_alive(root) {
    return
  }
  let kids = self.children_of(root)
  for k in kids {
    self.despawn_recursive(k)
  }
  self.despawn(root)
}
