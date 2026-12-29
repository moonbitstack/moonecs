///|
/// Composable system stage that can be piped with merged static access sets.
pub struct PipeStage {
  name : String
  access : @spec.AccessSet
  run_fn : (@world.World) -> Unit
}

///|
/// Construct a composable pipeline stage from a name, access set, and function.
pub fn PipeStage::new(
  name : String,
  access : @spec.AccessSet,
  run_fn : (@world.World) -> Unit,
) -> PipeStage {
  { name, access, run_fn, }
}

///|
/// Compose two stages sequentially, merging their declared read/write access sets.
pub fn PipeStage::pipe(self : PipeStage, next : PipeStage) -> PipeStage {
  let first = self.run_fn
  let second = next.run_fn
  {
    name: self.name + "->" + next.name,
    access: self.access.merge(next.access),
    run_fn: fn(w) {
      first(w)
      second(w)
    },
  }
}

///|
/// Register a composed `PipeStage` as a single system inside this schedule.
pub fn Schedule::add_pipe(
  self : Schedule,
  stage : PipeStage,
  after~ : Array[String] = [],
) -> Unit {
  self.add_system(stage.name, stage.access, stage.run_fn, after~)
}
