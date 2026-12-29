///|
/// Runtime entity storage holding generational slots, archetype tables, sparse
/// sets, relation indexes, hooks, observers, resources, events, and commands.
pub struct World {
  config : @spec.EcsConfig
  generations : Array[Int32]
  alive : Array[Bool]
  free_list : Array[Int32]
  components : Array[@spec.ComponentMeta]
  masks : Map[Int32, @seq.BitSet]
  archetypes : Array[Archetype]
  archetype_by_key : Map[String, Int32]
  entity_arch : Map[Int32, Int32]
  sparse : Map[Int32, SparseSet[String]]
  added_tick : Map[Int32, Map[Int32, Int32]]
  changed_tick : Map[Int32, Map[Int32, Int32]]
  removed_tick : Map[Int32, Map[Int32, Int32]]
  relations : Array[@spec.RelationFlags]
  relation_names : Array[String]
  rel_out : Map[Int32, Map[Int32, Array[@spec.Entity]]]
  rel_in : Map[Int32, Map[Int32, Array[@spec.Entity]]]
  child_of_id : @spec.RelationId
  hooks : Map[Int32, Array[(@spec.Entity, @spec.HookEvent) -> Unit]]
  observers : Array[(String, (@spec.Trigger) -> Unit)]
  comp_observers : Map[Int32, Array[(String, (@spec.Trigger) -> Unit)]]
  entity_observers : Map[Int32, Array[(String, (@spec.Trigger) -> Unit)]]
  resources : Map[Int32, String]
  res_tick : Map[Int32, Int32]
  res_names : Array[String]
  mut ev_curr : Map[String, Array[String]]
  mut ev_prev : Map[String, Array[String]]
  commands : Array[Command]
  event_log : Array[String]
  mut tick : Int32
  mut frame : Int32
}

///|
/// Create an empty world using the default ECS configuration.
pub fn World::new() -> World {
  World::with_config(@spec.EcsConfig::defaults())
}

///|
/// Create an empty world governed by the given resolved configuration.
pub fn World::with_config(config : @spec.EcsConfig) -> World {
  let child_of_id : @spec.RelationId = { id: 0, }
  let empty_mask = @seq.BitSet::new()
  let empty_arch = Archetype::new(0, empty_mask)
  let arch_key = mask_key(empty_mask)
  let archetype_by_key : Map[String, Int32] = Map([])
  archetype_by_key[arch_key] = 0
  let rel_out : Map[Int32, Map[Int32, Array[@spec.Entity]]] = Map([])
  rel_out[0] = Map([])
  let rel_in : Map[Int32, Map[Int32, Array[@spec.Entity]]] = Map([])
  rel_in[0] = Map([])
  {
    config,
    generations: [],
    alive: [],
    free_list: [],
    components: [],
    masks: Map([]),
    archetypes: [empty_arch],
    archetype_by_key,
    entity_arch: Map([]),
    sparse: Map([]),
    added_tick: Map([]),
    changed_tick: Map([]),
    removed_tick: Map([]),
    relations: [@spec.RelationFlags::child_of()],
    relation_names: ["ChildOf"],
    rel_out,
    rel_in,
    child_of_id,
    hooks: Map([]),
    observers: [],
    comp_observers: Map([]),
    entity_observers: Map([]),
    resources: Map([]),
    res_tick: Map([]),
    res_names: [],
    ev_curr: Map([]),
    ev_prev: Map([]),
    commands: [],
    event_log: [],
    tick: 1,
    frame: 0,
  }
}

///|
/// Advance the monotonic change-detection tick and return the new tick.
pub fn World::advance_tick(self : World) -> Int32 {
  self.tick = self.tick + 1
  self.tick
}

///|
/// Register a component with storage layout, required dependencies, and default value.
pub fn World::register_component(
  self : World,
  name : String,
  storage~ : @spec.StorageKind = @spec.StorageKind::Table,
  required~ : Array[@spec.ComponentId] = [],
  default_val~ : String = "",
) -> @spec.ComponentId {
  let id : @spec.ComponentId = { id: self.components.length(), }
  self.components.push({ id, name, storage, required, default_val, })
  match storage {
    Sparse => self.sparse[id.id] = SparseSet::new()
    Table => ()
  }
  self.added_tick[id.id] = Map([])
  self.changed_tick[id.id] = Map([])
  self.removed_tick[id.id] = Map([])
  id
}

///|
fn World::ensure_archetype(self : World, mask : @seq.BitSet) -> Int32 {
  let key = mask_key(mask)
  match self.archetype_by_key.get(key) {
    Some(id) => id
    None => {
      let id = self.archetypes.length()
      self.archetypes.push(Archetype::new(id, mask.copy()))
      self.archetype_by_key[key] = id
      id
    }
  }
}

///|
fn World::move_to_archetype(
  self : World,
  entity_idx : Int32,
  new_mask : @seq.BitSet,
  extra_comp : Int32,
  extra_val : String?,
) -> Unit {
  let old_id = self.entity_arch.get(entity_idx).unwrap_or(0)
  let vals = self.archetypes[old_id].swap_remove_row(entity_idx)
  match extra_val {
    Some(v) => vals[extra_comp] = v
    None => vals.remove(extra_comp)
  }
  let target_id = self.ensure_archetype(new_mask)
  ignore(self.archetypes[target_id].push_row(entity_idx, vals))
  self.entity_arch[entity_idx] = target_id
}

///|
/// Spawn a live entity, reusing a despawned slot with its bumped generation.
#callsite(autofill(loc))
pub fn World::spawn(self : World, loc~ : SourceLoc) -> @spec.Entity {
  ignore(loc)
  let e : @spec.Entity = match self.free_list.pop() {
    Some(idx) => {
      self.alive[idx] = true
      self.masks[idx] = @seq.BitSet::new()
      { index: idx, generation: self.generations[idx], }
    }
    None => {
      let idx = self.generations.length()
      self.generations.push(0)
      self.alive.push(true)
      self.masks[idx] = @seq.BitSet::new()
      { index: idx, generation: 0, }
    }
  }
  ignore(self.archetypes[0].push_row(e.index, Map([])))
  self.entity_arch[e.index] = 0
  e
}

///|
/// Spawn a live entity, raising `LimitExceeded` when `max_entities` is reached.
#callsite(autofill(loc))
pub fn World::spawn_checked(
  self : World,
  loc~ : SourceLoc,
) -> @spec.Entity raise @spec.EcsError {
  ignore(loc)
  let mut live_count : Int32 = 0
  for a in self.alive {
    if a {
      live_count = live_count + 1
    }
  }
  if live_count >= self.config.max_entities {
    raise @spec.EcsError::LimitExceeded(
      kind="entities",
      limit=self.config.max_entities,
    )
  }
  self.spawn()
}

///|
/// Return true when the entity handle is alive and its generation matches.
pub fn World::is_alive(self : World, e : @spec.Entity) -> Bool {
  if e.index < 0 || e.index >= self.alive.length() {
    return false
  }
  self.alive[e.index] && self.generations[e.index] == e.generation
}

///|
/// Return true when the live entity currently carries the given component.
pub fn World::has(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
) -> Bool {
  if !self.is_alive(e) {
    return false
  }
  match self.masks.get(e.index) {
    Some(mask) => mask.contains(comp.id)
    None => false
  }
}

///|
/// Insert or replace a component value, recursively filling missing requirements.
pub fn World::insert(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
  val : String,
) -> Unit {
  if !self.is_alive(e) || comp.id < 0 || comp.id >= self.components.length() {
    return
  }
  let meta = self.components[comp.id]
  for req_id in meta.required {
    if !self.has(e, req_id) {
      let req_meta = self.components[req_id.id]
      self.insert(e, req_id, req_meta.default_val)
    }
  }
  let had = self.has(e, comp)
  let mask = self.masks.get(e.index).unwrap_or(@seq.BitSet::new())
  ignore(mask.insert(comp.id))
  self.masks[e.index] = mask
  match meta.storage {
    Sparse => {
      let store = self.sparse.get(comp.id).unwrap_or(SparseSet::new())
      ignore(store.insert(e.index, val))
      self.sparse[comp.id] = store
    }
    Table =>
      if had {
        let aid = self.entity_arch.get(e.index).unwrap_or(0)
        ignore(self.archetypes[aid].set_value(e.index, comp.id, val))
      } else {
        self.move_to_archetype(e.index, mask, comp.id, Some(val))
      }
  }
  if !had {
    let at = self.added_tick.get(comp.id).unwrap_or(Map([]))
    at[e.index] = self.tick
    self.added_tick[comp.id] = at
  }
  let ct = self.changed_tick.get(comp.id).unwrap_or(Map([]))
  ct[e.index] = self.tick
  self.changed_tick[comp.id] = ct
  if had {
    self.fire_hooks(e, comp, @spec.HookEvent::OnReplace)
  } else {
    self.fire_hooks(e, comp, @spec.HookEvent::OnAdd)
  }
  self.fire_hooks(e, comp, @spec.HookEvent::OnInsert)
  self.fire_observers(e, comp, @spec.HookEvent::OnInsert)
}

///|
/// Read a component value from its backing archetype column or sparse set.
pub fn World::get(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
) -> String? {
  if !self.has(e, comp) || comp.id < 0 || comp.id >= self.components.length() {
    return None
  }
  match self.components[comp.id].storage {
    Sparse =>
      match self.sparse.get(comp.id) {
        Some(store) => store.get(e.index)
        None => None
      }
    Table => {
      let aid = self.entity_arch.get(e.index).unwrap_or(0)
      self.archetypes[aid].get_value(e.index, comp.id)
    }
  }
}

///|
/// Bracket read alias `world[(entity, component)]`.
#alias("_[_]")
pub fn World::get_at(
  self : World,
  key : (@spec.Entity, @spec.ComponentId),
) -> String? {
  self.get(key.0, key.1)
}

///|
/// Bracket write alias `world[(entity, component)] = value`.
#alias("_[_]=_")
pub fn World::set_at(
  self : World,
  key : (@spec.Entity, @spec.ComponentId),
  value : String,
) -> Unit {
  self.insert(key.0, key.1, value)
}

///|
/// Remove a component, firing observers before hooks and updating tombstones.
pub fn World::remove(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
) -> Unit {
  if !self.has(e, comp) {
    return
  }
  self.fire_observers(e, comp, @spec.HookEvent::OnRemove)
  self.fire_hooks(e, comp, @spec.HookEvent::OnRemove)
  let rt = self.removed_tick.get(comp.id).unwrap_or(Map([]))
  rt[e.index] = self.tick
  self.removed_tick[comp.id] = rt
  let new_mask = self.masks.get(e.index).unwrap_or(@seq.BitSet::new()).copy()
  ignore(new_mask.remove(comp.id))
  self.masks[e.index] = new_mask
  match self.components[comp.id].storage {
    Sparse =>
      match self.sparse.get(comp.id) {
        Some(store) => ignore(store.remove(e.index))
        None => ()
      }
    Table => self.move_to_archetype(e.index, new_mask, comp.id, None)
  }
}

///|
/// Despawn an entity, detach all relation links, remove components, and bump generation.
pub fn World::despawn(self : World, e : @spec.Entity) -> Unit {
  if !self.is_alive(e) {
    return
  }
  self.detach_all_relations(e)
  for i = 0; i < self.components.length(); i = i + 1 {
    let cid : @spec.ComponentId = { id: i, }
    if self.has(e, cid) {
      self.remove(e, cid)
    }
  }
  let aid = self.entity_arch.get(e.index).unwrap_or(0)
  ignore(self.archetypes[aid].swap_remove_row(e.index))
  self.entity_arch.remove(e.index)
  self.alive[e.index] = false
  self.generations[e.index] = self.generations[e.index] + 1
  self.free_list.push(e.index)
}
