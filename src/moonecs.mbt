///|
/// Create an empty ECS world with default configuration limits.
pub fn world() -> @world.World {
  @world.World::new()
}

///|
/// Create an empty conflict-checked DAG schedule.
pub fn schedule() -> @sched.Schedule {
  @sched.Schedule::new()
}

///|
/// Build an `AccessSet` from optional component and resource read/write lists.
pub fn access(
  reads~ : Array[@spec.ComponentId] = [],
  writes~ : Array[@spec.ComponentId] = [],
  res_reads~ : Array[@spec.ResourceId] = [],
  res_writes~ : Array[@spec.ResourceId] = [],
) -> @spec.AccessSet {
  @spec.AccessSet::new(reads~, writes~, res_reads~, res_writes~)
}

///|
/// Construct a first-class relation pair `(relation, target)`.
pub fn pair(relation : @spec.RelationId, target : @spec.Entity) -> @spec.Pair {
  @spec.Pair::new(relation, target)
}
