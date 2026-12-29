///|
/// Register an inherent lifecycle hook callback for a single component.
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
/// Register a global named observer triggered on component lifecycle events.
pub fn World::observe(
  self : World,
  name : String,
  f : (@spec.Trigger) -> Unit,
) -> Unit {
  self.observers.push((name, f))
}

///|
/// Register an observer indexed to a specific component id.
pub fn World::observe_component(
  self : World,
  comp : @spec.ComponentId,
  name : String,
  f : (@spec.Trigger) -> Unit,
) -> Unit {
  let list = self.comp_observers.get(comp.id).unwrap_or([])
  list.push((name, f))
  self.comp_observers[comp.id] = list
}

///|
/// Register an observer targeted at a single entity handle.
pub fn World::observe_entity(
  self : World,
  entity : @spec.Entity,
  name : String,
  f : (@spec.Trigger) -> Unit,
) -> Unit {
  let list = self.entity_observers.get(entity.index).unwrap_or([])
  list.push((name, f))
  self.entity_observers[entity.index] = list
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
  match self.comp_observers.get(comp.id) {
    Some(list) =>
      for pair in list {
        self.event_log.push("observer:" + pair.0)
        (pair.1)(trig)
      }
    None => ()
  }
  match self.entity_observers.get(e.index) {
    Some(list) =>
      for pair in list {
        self.event_log.push("observer:" + pair.0)
        (pair.1)(trig)
      }
    None => ()
  }
}

///|
/// Explicitly dispatch a lifecycle trigger event for a component on an entity.
pub fn World::trigger_targets(
  self : World,
  comp : @spec.ComponentId,
  ev : @spec.HookEvent,
  targets : Array[@spec.Entity],
) -> Unit {
  for e in targets {
    if self.is_alive(e) {
      self.fire_observers(e, comp, ev)
    }
  }
}
