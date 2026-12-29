///|
/// Return true if the component was added at or after `since_tick`.
pub fn World::added_since(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
  since_tick : Int32,
) -> Bool {
  if !self.has(e, comp) {
    return false
  }
  match self.added_tick.get(comp.id) {
    Some(at) => at.get(e.index).unwrap_or(0) >= since_tick
    None => false
  }
}

///|
/// Return true if the component was inserted or replaced at or after `since_tick`.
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
/// Return true if the component was removed from the entity at or after `since_tick`.
pub fn World::removed_since(
  self : World,
  e : @spec.Entity,
  comp : @spec.ComponentId,
  since_tick : Int32,
) -> Bool {
  match self.removed_tick.get(comp.id) {
    Some(rt) => rt.get(e.index).unwrap_or(0) >= since_tick
    None => false
  }
}

///|
/// Filter descriptor matching entities with required and excluded components.
#derive(Eq, Debug)
pub(all) struct QueryFilter {
  with_comps : Array[@spec.ComponentId]
  without_comps : Array[@spec.ComponentId]
  changed_after : Int32
}

///|
/// Construct a query filter matching required and excluded components.
pub fn QueryFilter::new(
  with_comps~ : Array[@spec.ComponentId] = [],
  without_comps~ : Array[@spec.ComponentId] = [],
  changed_after~ : Int32 = 0,
) -> QueryFilter {
  { with_comps, without_comps, changed_after, }
}

///|
/// Return all live entities matching a single component.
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

///|
/// Return all live entities satisfying a multi-component `QueryFilter`.
pub fn World::query(self : World, filter : QueryFilter) -> Array[@spec.Entity] {
  let out : Array[@spec.Entity] = []
  for idx = 0; idx < self.alive.length(); idx = idx + 1 {
    if !self.alive[idx] {
      continue
    }
    let e : @spec.Entity = { index: idx, generation: self.generations[idx], }
    let mut ok = true
    for c in filter.with_comps {
      if !self.has(e, c) {
        ok = false
        break
      }
      if filter.changed_after > 0 &&
        !self.changed_since(e, c, filter.changed_after) {
        ok = false
        break
      }
    }
    if ok {
      for c in filter.without_comps {
        if self.has(e, c) {
          ok = false
          break
        }
      }
    }
    if ok {
      out.push(e)
    }
  }
  out
}

///|
/// Register a singleton resource slot and return its `ResourceId`.
pub fn World::register_resource(
  self : World,
  name : String,
  initial? : String,
) -> @spec.ResourceId {
  let id = self.res_names.length()
  self.res_names.push(name)
  match initial {
    Some(v) => {
      self.resources[id] = v
      self.res_tick[id] = self.tick
    }
    None => ()
  }
  { id, }
}

///|
/// Insert or overwrite a singleton resource value.
pub fn World::insert_resource(
  self : World,
  res : @spec.ResourceId,
  value : String,
) -> Unit {
  self.resources[res.id] = value
  self.res_tick[res.id] = self.tick
}

///|
/// Read a singleton resource value, if present.
pub fn World::get_resource(self : World, res : @spec.ResourceId) -> String? {
  self.resources.get(res.id)
}

///|
/// Return true when a singleton resource value is currently inserted.
pub fn World::has_resource(self : World, res : @spec.ResourceId) -> Bool {
  self.resources.contains(res.id)
}

///|
/// Remove a singleton resource value.
pub fn World::remove_resource(self : World, res : @spec.ResourceId) -> Unit {
  self.resources.remove(res.id)
}

///|
/// Return true if a resource was inserted or updated at or after `since_tick`.
pub fn World::resource_changed_since(
  self : World,
  res : @spec.ResourceId,
  since_tick : Int32,
) -> Bool {
  self.res_tick.get(res.id).unwrap_or(0) >= since_tick
}

///|
/// Append a frame event to the current double-buffered event channel.
pub fn World::send_event(
  self : World,
  channel : String,
  payload : String,
) -> Unit {
  let list = self.ev_curr.get(channel).unwrap_or([])
  list.push(payload)
  self.ev_curr[channel] = list
}

///|
/// Read all events retained in the two-frame window `[frame - 1, frame]`.
pub fn World::read_events(self : World, channel : String) -> Array[String] {
  let out : Array[String] = []
  match self.ev_prev.get(channel) {
    Some(list) =>
      for item in list {
        out.push(item)
      }
    None => ()
  }
  match self.ev_curr.get(channel) {
    Some(list) =>
      for item in list {
        out.push(item)
      }
    None => ()
  }
  out
}

///|
/// Advance the double-buffered event bus by one frame, retiring events older than 2 frames.
pub fn World::update_events(self : World) -> Unit {
  self.ev_prev = self.ev_curr
  self.ev_curr = Map([])
  self.frame = self.frame + 1
}
