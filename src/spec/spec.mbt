///|
#derive(Eq, Compare, Hash, Debug)
pub(all) struct Entity {
  index : Int32
  generation : Int32
}

///|
#derive(Eq, Compare, Hash, Debug)
pub(all) struct ComponentId {
  id : Int32
}

///|
#derive(Eq, Debug)
pub(all) enum StorageKind {
  Table
  Sparse
}

///|
#derive(Eq, Debug)
pub(all) struct ComponentMeta {
  id : ComponentId
  name : String
  storage : StorageKind
  required : Array[ComponentId]
  default_val : String
}

///|
#derive(Eq, Debug)
pub(all) enum HookEvent {
  OnAdd
  OnInsert
  OnReplace
  OnRemove
}

///|
#derive(Eq, Debug)
pub(all) struct Trigger {
  entity : Entity
  event : HookEvent
  component : ComponentId
}

///|
#derive(Eq, Debug)
pub(all) struct AccessSet {
  reads : Array[ComponentId]
  writes : Array[ComponentId]
}

///|
pub fn AccessSet::new(
  reads~ : Array[ComponentId] = [],
  writes~ : Array[ComponentId] = [],
) -> AccessSet {
  { reads, writes, }
}

///|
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
  false
}

///|
pub(open) trait Plugin {
  fn name(Self) -> String
  fn build(Self, Array[String]) -> Unit
}
