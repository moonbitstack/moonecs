///|
pub struct SystemEntry {
  name : String
  access : @spec.AccessSet
  after : Array[String]
  run_fn : (@world.World) -> Unit
}

///|
pub struct Schedule {
  systems : Array[SystemEntry]
}

///|
pub fn Schedule::new() -> Schedule {
  { systems: [], }
}

///|
pub fn Schedule::add_system(
  self : Schedule,
  name : String,
  access : @spec.AccessSet,
  run_fn : (@world.World) -> Unit,
  after~ : Array[String] = [],
) -> Unit {
  self.systems.push({ name, access, after, run_fn, })
}

///|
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
    for j = i + 1; j < self.systems.length(); j = j + 1 {
      if self.systems[i].access.conflicts_with(self.systems[j].access) {
        ignore(g.add_edge(i, j, ()))
      }
    }
  }
  let gens = @dag.topological_generations(g)
  gens.map(fn(wave) { wave.map(fn(idx) { self.systems[idx].name }) })
}

///|
pub fn Schedule::run(
  self : Schedule,
  world : @world.World,
) -> Array[Array[String]] raise @moongraph.Refused {
  let waves = self.build_waves()
  let by_name : Map[String, (@world.World) -> Unit] = Map([])
  for s in self.systems {
    by_name[s.name] = s.run_fn
  }
  for wave in waves {
    for name in wave {
      match by_name.get(name) {
        Some(f) => f(world)
        None => ()
      }
    }
  }
  waves
}
