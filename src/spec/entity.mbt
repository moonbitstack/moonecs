///|
/// Generational entity handle pairing a dense slot index with its generation.
#derive(Eq, Compare, Hash, Debug)
pub(all) struct Entity {
  index : Int32
  generation : Int32
}

///|
/// Dense identifier assigned to a registered component type.
#derive(Eq, Compare, Hash, Debug)
pub(all) struct ComponentId {
  id : Int32
}

///|
/// Dense identifier assigned to a world singleton resource.
#derive(Eq, Compare, Hash, Debug)
pub(all) struct ResourceId {
  id : Int32
}

///|
/// Dense identifier assigned to an entity relation kind.
#derive(Eq, Compare, Hash, Debug)
pub(all) struct RelationId {
  id : Int32
}

///|
/// First-class relation pair `(relation, target)` attached to a source entity.
#derive(Eq, Compare, Hash, Debug)
pub(all) struct Pair {
  relation : RelationId
  target : Entity
}

///|
/// Construct a relation pair from a relation id and target entity.
pub fn Pair::new(relation : RelationId, target : Entity) -> Pair {
  { relation, target, }
}
