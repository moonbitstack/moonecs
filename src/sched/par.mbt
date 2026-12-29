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
  let by_name : Map[String, SystemEntry] = Map([])
  for s in self.systems {
    by_name[s.name] = s
  }
  for wave in waves {
    if wave.length() <= 1 {
      for name in wave {
        match by_name.get(name) {
          Some(entry) => {
            let run_ok = match entry.condition {
              Some(cond) => cond(world)
              None => true
            }
            if run_ok {
              (entry.run_fn)(world)
            }
          }
          None => ()
        }
      }
    } else {
      @par.par_for(wave.length(), schedule~, grain~, idx => {
        match by_name.get(wave[idx]) {
          Some(entry) => {
            let run_ok = match entry.condition {
              Some(cond) => cond(world)
              None => true
            }
            if run_ok {
              (entry.run_fn)(world)
            }
          }
          None => ()
        }
      })
    }
  }
  waves
}
