///|
pub(all) enum Command {
  SetComponent(@spec.Entity, @spec.ComponentId, String)
  Despawn(@spec.Entity)
}

///|
pub struct World {
  generations : Array[Int32]
  alive : Array[Bool]
  free_list : Array[Int32]
  components : Array[@spec.ComponentMeta]
  masks : Map[Int32, @seq.BitSet]
  data : Map[Int32, Map[Int32, String]]
  changed_tick : Map[Int32, Map[Int32, Int32]]
  parents : Map[Int32, @spec.Entity]
  children : Map[Int32, Array[@spec.Entity]]
  hooks : Map[Int32, Array[(@spec.Entity, @spec.HookEvent) -> Unit]]
  observers : Array[(String, (@spec.Trigger) -> Unit)]
  commands : Array[Command]
  event_log : Array[String]
  mut tick : Int32
}

///|
pub fn World::new() -> World {
  {
    generations: [],
    alive: [],
    free_list: [],
    components: [],
    masks: Map([]),
    data: Map([]),
    changed_tick: Map([]),
    parents: Map([]),
    children: Map([]),
    hooks: Map([]),
    observers: [],
    commands: [],
    event_log: [],
    tick: 1,
  }
}

///|
pub fn World::advance_tick(self : World) -> Int32 {
  self.tick = self.tick + 1
  self.tick
}

///|
pub fn World::register_component(
  self : World,
  name : String,
  storage~ : @spec.StorageKind = @spec.StorageKind::Table,
  required~ : Array[@spec.ComponentId] = [],
  default_val~ : String = "",
) -> @spec.ComponentId {
  let id : @spec.ComponentId = { id: self.components.length(), }
  self.components.push({ id, name, storage, required, default_val, })
  self.data[id.id] = Map([])
  self.changed_tick[id.id] = Map([])
  id
}

///|
#callsite(autofill(loc))
pub fn World::spawn(self : World, loc~ : SourceLoc) -> @spec.Entity {
  ignore(loc)
  match self.free_list.pop() {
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
}

///|
pub fn World::is_alive(self : World, e : @spec.Entity) -> Bool {
  if e.index < 0 || e.index >= self.alive.length() {
    return false
  }
  self.alive[e.index] && self.generations[e.index] == e.generation
}

///|
pub fn World::on_hook(
  self : World,
  comp : @spec.ComponentId,
  f : (@spec.Entity, @spec.HookEvent) -> Unit,
) -> Unit {
  let list = self.hooks.get(comp.id).unwrap_or([])
  list.push(f)
  self.hooks[comp.id] = list
}

///|
pub fn World::observe(
  self : World,
  name : String,
  f : (@spec.Trigger) -> Unit,
) -> Unit {
  self.observers.push((name, f))
}

///|
fn World::fire_hooks(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
  ev : @spec.HookEvent,
) -> Unit {
  let ev_name = match ev {
    OnAdd => "hook:OnAdd"
    OnInsert => "hook:OnInsert"
    OnReplace => "hook:OnReplace"
    OnRemove => "hook:OnRemove"
  }
  self.event_log.push(ev_name)
  match self.hooks.get(comp.id) {
    Some(fs) =>
      for f in fs {
        f(e, ev)
      }
    None => ()
  }
}

///|
fn World::fire_observers(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
  ev : @spec.HookEvent,
) -> Unit {
  let trig : @spec.Trigger = { entity: e, event: ev, component: comp, }
  for pair in self.observers {
    self.event_log.push("observer:" + pair.0)
    (pair.1)(trig)
  }
}

///|
pub fn World::insert(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
  val : String,
) -> Unit {
  if !self.is_alive(e) || comp.id < 0 || comp.id >= self.components.length() {
    return
  }
  // Ensure required components are inserted first (if missing)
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
  let store = self.data.get(comp.id).unwrap_or(Map([]))
  store[e.index] = val
  self.data[comp.id] = store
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
pub fn World::get(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
) -> String? {
  if !self.has(e, comp) {
    return None
  }
  match self.data.get(comp.id) {
    Some(store) => store.get(e.index)
    None => None
  }
}

///|
/// Bracket read `world[(entity, component)]`.
#alias("_[_]")
pub fn World::get_at(
  self : World,
  key : (@spec.Entity, @spec.ComponentId),
) -> String? {
  self.get(key.0, key.1)
}

///|
/// Bracket write `world[(entity, component)] = value`.
#alias("_[_]=_")
pub fn World::set_at(
  self : World,
  key : (@spec.Entity, @spec.ComponentId),
  value : String,
) -> Unit {
  self.insert(key.0, key.1, value)
}

///|
pub fn World::changed_since(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
  since_tick : Int32,
) -> Bool {
  if !self.has(e, comp) {
    return false
  }
  match self.changed_tick.get(comp.id) {
    Some(ct) => ct.get(e.index).unwrap_or(0) >= since_tick
    None => false
  }
}

///|
pub fn World::remove(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
) -> Unit {
  if !self.has(e, comp) {
    return
  }
  // On remove: Observer runs BEFORE Hook
  self.fire_observers(e, comp, @spec.HookEvent::OnRemove)
  self.fire_hooks(e, comp, @spec.HookEvent::OnRemove)
  match self.data.get(comp.id) {
    Some(store) => store.remove(e.index)
    None => ()
  }
  let mask = @seq.BitSet::new()
  for i = 0; i < self.components.length(); i = i + 1 {
    if i != comp.id {
      match self.masks.get(e.index) {
        Some(old_m) => if old_m.contains(i) { ignore(mask.insert(i)) }
        None => ()
      }
    }
  }
  self.masks[e.index] = mask
}

///|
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
  match self.parents.get(child.index) {
    Some(old_p) =>
      match self.children.get(old_p.index) {
        Some(cs) =>
          self.children[old_p.index] = cs.filter(fn(c) {
            c.index != child.index
          })
        None => ()
      }
    None => ()
  }
  self.parents[child.index] = parent
  let list = self.children.get(parent.index).unwrap_or([])
  if !list.contains(child) {
    list.push(child)
  }
  self.children[parent.index] = list
}

///|
pub fn World::parent_of(self : World, child : @spec.Entity) -> @spec.Entity? {
  if !self.is_alive(child) {
    return None
  }
  self.parents.get(child.index)
}

///|
pub fn World::children_of(
  self : World,
  parent : @spec.Entity,
) -> Array[@spec.Entity] {
  if !self.is_alive(parent) {
    return []
  }
  self.children.get(parent.index).unwrap_or([])
}

///|
pub fn World::despawn(self : World, e : @spec.Entity) -> Unit {
  if !self.is_alive(e) {
    return
  }
  // Detach from parent
  match self.parents.get(e.index) {
    Some(p) => {
      match self.children.get(p.index) {
        Some(cs) =>
          self.children[p.index] = cs.filter(fn(c) { c.index != e.index })
        None => ()
      }
      self.parents.remove(e.index)
    }
    None => ()
  }
  // Detach children
  match self.children.get(e.index) {
    Some(cs) => {
      for c in cs {
        self.parents.remove(c.index)
      }
      self.children.remove(e.index)
    }
    None => ()
  }
  for i = 0; i < self.components.length(); i = i + 1 {
    let cid : @spec.ComponentId = { id: i, }
    if self.has(e, cid) {
      self.remove(e, cid)
    }
  }
  self.alive[e.index] = false
  self.generations[e.index] = self.generations[e.index] + 1
  self.free_list.push(e.index)
}

///|
pub fn World::queue(self : World, cmd : Command) -> Unit {
  self.commands.push(cmd)
}

///|
pub fn World::flush(self : World) -> Unit {
  let pending : Array[Command] = []
  for c in self.commands {
    pending.push(c)
  }
  self.commands.clear()
  for c in pending {
    match c {
      SetComponent(e, cid, v) => self.insert(e, cid, v)
      Despawn(e) => self.despawn(e)
    }
  }
}

///|
pub fn World::query1(
  self : World,
  comp : @spec.ComponentId,
) -> Array[@spec.Entity] {
  let out : Array[@spec.Entity] = []
  for idx = 0; idx < self.alive.length(); idx = idx + 1 {
    if self.alive[idx] {
      let e : @spec.Entity = { index: idx, generation: self.generations[idx], }
      if self.has(e, comp) {
        out.push(e)
      }
    }
  }
  out
}
