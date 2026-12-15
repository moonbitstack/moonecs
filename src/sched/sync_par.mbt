///|
/// Execute conflict-free DAG waves in parallel via `@par.par_for`.
/// Returns the wave execution order, matching `Schedule::run`.
pub fn Schedule::run_parallel(
  self : Schedule,
  world : @world.World,
  schedule~ : @par.ParSchedule = WorkStealing,
  grain~ : Int32 = 1,
) -> Array[Array[String]] raise @moongraph.Refused {
  let waves = self.build_waves()
  let by_name : Map[String, (@world.World) -> Unit] = Map([])
  for s in self.systems {
    by_name[s.name] = s.run_fn
  }
  for wave in waves {
    if wave.length() <= 1 {
      for name in wave {
        match by_name.get(name) {
          Some(f) => f(world)
          None => ()
        }
      }
    } else {
      @par.par_for(wave.length(), schedule~, grain~, idx => {
        match by_name.get(wave[idx]) {
          Some(f) => f(world)
          None => ()
        }
      })
    }
  }
  waves
}
