///|
/// Logical execution phase label for organizing schedules.
#derive(Eq, Compare, Hash, Debug)
pub(all) enum ScheduleLabel {
  Startup
  FixedUpdate
  Update
  PostUpdate
  Custom(String)
}

///|
/// One registered system entry with declared access set and ordering edges.
pub struct SystemEntry {
  name : String
  access : @spec.AccessSet
  after : Array[String]
  run_fn : (@world.World) -> Unit
  condition : ((@world.World) -> Bool)?
  set_name : String?
}

///|
/// Conflict-checked execution plan compiling systems into topological waves.
pub struct Schedule {
  systems : Array[SystemEntry]
  set_deps : Map[String, Array[String]]
  passes : Array[&@spec.SchedulePass]
}

///|
/// Create an empty schedule.
pub fn Schedule::new() -> Schedule {
  { systems: [], set_deps: Map([]), passes: [], }
}

///|
/// Register a system by name with its declared access set and optional `after` edges.
pub fn Schedule::add_system(
  self : Schedule,
  name : String,
  access : @spec.AccessSet,
  run_fn : (@world.World) -> Unit,
  after~ : Array[String] = [],
) -> Unit {
  self.systems.push({
    name,
    access,
    after,
    run_fn,
    condition: None,
    set_name: None,
  })
}

///|
/// Register a system guarded by a runtime predicate (`run_if`).
pub fn Schedule::add_system_if(
  self : Schedule,
  name : String,
  access : @spec.AccessSet,
  condition : (@world.World) -> Bool,
  run_fn : (@world.World) -> Unit,
  after~ : Array[String] = [],
  set_name? : String,
) -> Unit {
  self.systems.push({
    name,
    access,
    after,
    run_fn,
    condition: Some(condition),
    set_name,
  })
}

///|
/// Declare that every system in `set` must execute after every system in `after_set`.
pub fn Schedule::order_set_after(
  self : Schedule,
  set : String,
  after_set : String,
) -> Unit {
  let list = self.set_deps.get(set).unwrap_or([])
  if !list.contains(after_set) {
    list.push(after_set)
  }
  self.set_deps[set] = list
}

///|
/// Register an open `SchedulePass` applied to the computed wave layout.
pub fn Schedule::add_pass(self : Schedule, pass : &@spec.SchedulePass) -> Unit {
  self.passes.push(pass)
}

///|
/// Return pairs of system names with write-write conflicts lacking explicit `after` order.
pub fn Schedule::check_ambiguities(self : Schedule) -> Array[(String, String)] {
  let out : Array[(String, String)] = []
  for i = 0; i < self.systems.length(); i = i + 1 {
    for j = i + 1; j < self.systems.length(); j = j + 1 {
      let a = self.systems[i]
      let b = self.systems[j]
      let ordered = a.after.contains(b.name) || b.after.contains(a.name)
      if ordered {
        continue
      }
      let mut ww = false
      for w in a.access.writes {
        if b.access.writes.contains(w) {
          ww = true
          break
        }
      }
      if !ww {
        for w in a.access.res_writes {
          if b.access.res_writes.contains(w) {
            ww = true
            break
          }
        }
      }
      if ww {
        out.push((a.name, b.name))
      }
    }
  }
  out
}

///|
/// Build the conflict graph and return its topological waves; raises on cycles.
pub fn Schedule::build_waves(
  self : Schedule,
) -> Array[Array[String]] raise @moongraph.Refused {
  let g : @moongraph.Graph[String, Unit] = @moongraph.Graph::new(directed=true)
  let ids : Map[String, Int32] = Map([])
  for i = 0; i < self.systems.length(); i = i + 1 {
    let nid = g.add_node(self.systems[i].name)
    ids[self.systems[i].name] = nid
  }
  for i = 0; i < self.systems.length(); i = i + 1 {
    for dep in self.systems[i].after {
      match ids.get(dep) {
        Some(dep_id) => ignore(g.add_edge(dep_id, i, ()))
        None => ()
      }
    }
    match self.systems[i].set_name {
      Some(sname) =>
        match self.set_deps.get(sname) {
          Some(deps) =>
            for j = 0; j < self.systems.length(); j = j + 1 {
              if j == i {
                continue
              }
              match self.systems[j].set_name {
                Some(other_set) =>
                  if deps.contains(other_set) {
                    ignore(g.add_edge(j, i, ()))
                  }
                None => ()
              }
            }
          None => ()
        }
      None => ()
    }
    for j = i + 1; j < self.systems.length(); j = j + 1 {
      if self.systems[i].access.conflicts_with(self.systems[j].access) {
        ignore(g.add_edge(i, j, ()))
      }
    }
  }
  let gens = @dag.topological_generations(g)
  let mut waves = gens.map(fn(wave) {
    wave.map(fn(idx) { self.systems[idx].name })
  })
  for pass in self.passes {
    waves = pass.apply(waves)
  }
  waves
}

///|
/// Build waves and execute each eligible system sequentially, returning the waves.
pub fn Schedule::run(
  self : Schedule,
  world : @world.World,
) -> Array[Array[String]] raise @moongraph.Refused {
  let waves = self.build_waves()
  let by_name : Map[String, SystemEntry] = Map([])
  for s in self.systems {
    by_name[s.name] = s
  }
  for wave in waves {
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
  }
  waves
}
