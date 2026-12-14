///|
pub fn world() -> @world.World {
  @world.World::new()
}

///|
pub fn schedule() -> @sched.Schedule {
  @sched.Schedule::new()
}

///|
pub fn access(
  reads~ : Array[@spec.ComponentId] = [],
  writes~ : Array[@spec.ComponentId] = [],
) -> @spec.AccessSet {
  @spec.AccessSet::new(reads~, writes~)
}
