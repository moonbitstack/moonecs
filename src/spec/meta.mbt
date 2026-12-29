///|
/// Storage layout selected for a component at registration time.
#derive(Eq, Debug)
pub(all) enum StorageKind {
  Table
  Sparse
}

///|
/// Registration metadata describing a component's identity, layout, and defaults.
#derive(Eq, Debug)
pub(all) struct ComponentMeta {
  id : ComponentId
  name : String
  storage : StorageKind
  required : Array[ComponentId]
  default_val : String
}

///|
/// Behavioural flags governing a first-class relation kind.
#derive(Eq, Debug)
pub(all) struct RelationFlags {
  exclusive : Bool
  symmetric : Bool
  transitive : Bool
  cascade : Bool
}

///|
/// Default relation flags with no extra constraints enabled.
pub fn RelationFlags::none() -> RelationFlags {
  { exclusive: false, symmetric: false, transitive: false, cascade: false, }
}

///|
/// Built-in hierarchy flags: single parent per child and cascading despawn.
pub fn RelationFlags::child_of() -> RelationFlags {
  { exclusive: true, symmetric: false, transitive: true, cascade: true, }
}

///|
/// Lifecycle event delivered to component hooks and observers.
#derive(Eq, Debug)
pub(all) enum HookEvent {
  OnAdd
  OnInsert
  OnReplace
  OnRemove
}

///|
/// Observer trigger payload identifying the entity, event, and component.
#derive(Eq, Debug)
pub(all) struct Trigger {
  entity : Entity
  event : HookEvent
  component : ComponentId
}

///|
/// Declared component and resource reads/writes for static conflict analysis.
#derive(Eq, Debug)
pub(all) struct AccessSet {
  reads : Array[ComponentId]
  writes : Array[ComponentId]
  res_reads : Array[ResourceId]
  res_writes : Array[ResourceId]
}

///|
/// Build an access set from optional component and resource read/write lists.
pub fn AccessSet::new(
  reads~ : Array[ComponentId] = [],
  writes~ : Array[ComponentId] = [],
  res_reads~ : Array[ResourceId] = [],
  res_writes~ : Array[ResourceId] = [],
) -> AccessSet {
  { reads, writes, res_reads, res_writes, }
}

///|
/// Return true if either access set writes a component or resource the other touches.
pub fn AccessSet::conflicts_with(self : AccessSet, other : AccessSet) -> Bool {
  for w in self.writes {
    if other.writes.contains(w) || other.reads.contains(w) {
      return true
    }
  }
  for w in other.writes {
    if self.reads.contains(w) {
      return true
    }
  }
  for w in self.res_writes {
    if other.res_writes.contains(w) || other.res_reads.contains(w) {
      return true
    }
  }
  for w in other.res_writes {
    if self.res_reads.contains(w) {
      return true
    }
  }
  false
}

///|
/// Return a combined access set covering both `self` and `other`.
pub fn AccessSet::merge(self : AccessSet, other : AccessSet) -> AccessSet {
  let reads : Array[ComponentId] = []
  let writes : Array[ComponentId] = []
  let res_reads : Array[ResourceId] = []
  let res_writes : Array[ResourceId] = []
  for r in self.reads {
    if !reads.contains(r) {
      reads.push(r)
    }
  }
  for r in other.reads {
    if !reads.contains(r) {
      reads.push(r)
    }
  }
  for w in self.writes {
    if !writes.contains(w) {
      writes.push(w)
    }
  }
  for w in other.writes {
    if !writes.contains(w) {
      writes.push(w)
    }
  }
  for r in self.res_reads {
    if !res_reads.contains(r) {
      res_reads.push(r)
    }
  }
  for r in other.res_reads {
    if !res_reads.contains(r) {
      res_reads.push(r)
    }
  }
  for w in self.res_writes {
    if !res_writes.contains(w) {
      res_writes.push(w)
    }
  }
  for w in other.res_writes {
    if !res_writes.contains(w) {
      res_writes.push(w)
    }
  }
  { reads, writes, res_reads, res_writes, }
}

///|
/// Structured errors raised on invalid dependencies, cycles, or capacity limits.
#derive(Eq, Debug)
pub(all) suberror EcsError {
  CyclicRequire(component~ : String)
  CycleInRelation(child~ : Entity, parent~ : Entity)
  LimitExceeded(kind~ : String, limit~ : Int32)
  StaleEntity(entity~ : Entity)
}
