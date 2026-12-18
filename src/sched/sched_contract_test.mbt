///|
test "conflicting systems split into waves while disjoint access shares one" {
  let w = @world.World::new()
  let pos = w.register_component("Pos", default_val="0")
  let vel = w.register_component("Vel", default_val="1")
  let sprite = w.register_component("Sprite", default_val="s")
  let s = @sched.Schedule::new()
  s.add_system("move", @spec.AccessSet::new(reads=[vel], writes=[pos]), fn(_) {
    ()
  })
  s.add_system(
    "animate",
    @spec.AccessSet::new(reads=[sprite], writes=[sprite]),
    fn(_) { () },
  )
  s.add_system("render", @spec.AccessSet::new(reads=[pos, sprite]), fn(_) { () })
  s.add_system("cleanup", @spec.AccessSet::new(writes=[pos]), fn(_) { () }, after=[
    "render",
  ])
  let waves = s.build_waves()
  assert_eq(waves.length(), 3)
  assert_eq(waves[0], ["move", "animate"])
  assert_eq(waves[1], ["render"])
  assert_eq(waves[2], ["cleanup"])
}

///|
test "run executes in wave order and returns the executed waves" {
  let w = @world.World::new()
  let pos = w.register_component("Pos", default_val="0")
  let log : Array[String] = []
  let s = @sched.Schedule::new()
  s.add_system("write", @spec.AccessSet::new(writes=[pos]), fn(_) {
    log.push("write")
  })
  s.add_system("read", @spec.AccessSet::new(reads=[pos]), fn(_) {
    log.push("read")
  })
  let waves = s.run(w)
  assert_eq(waves, [["write"], ["read"]])
  assert_eq(log, ["write", "read"])
}

///|
test "readers never conflict with each other" {
  let w = @world.World::new()
  let pos = w.register_component("Pos", default_val="0")
  let s = @sched.Schedule::new()
  s.add_system("left", @spec.AccessSet::new(reads=[pos]), fn(_) { () })
  s.add_system("right", @spec.AccessSet::new(reads=[pos]), fn(_) { () })
  let waves = s.build_waves()
  assert_eq(waves.length(), 1)
  assert_eq(waves[0], ["left", "right"])
}

///|
test "after names order systems without an access conflict" {
  let w = @world.World::new()
  let a = w.register_component("A", default_val="0")
  let b = w.register_component("B", default_val="0")
  let s = @sched.Schedule::new()
  s.add_system("first", @spec.AccessSet::new(writes=[a]), fn(_) { () })
  s.add_system("second", @spec.AccessSet::new(writes=[b]), fn(_) { () }, after=[
    "first",
  ])
  let waves = s.build_waves()
  assert_eq(waves, [["first"], ["second"]])
}

///|
test "parallel dispatch matches sequential waves" {
  let w = @world.World::new()
  let pos = w.register_component("Pos", default_val="0")
  let vel = w.register_component("Vel", default_val="1")
  let sprite = w.register_component("Sprite", default_val="s")
  let s = @sched.Schedule::new()
  s.add_system("move", @spec.AccessSet::new(reads=[vel], writes=[pos]), fn(_) {
    ()
  })
  s.add_system(
    "animate",
    @spec.AccessSet::new(reads=[sprite], writes=[sprite]),
    fn(_) { () },
  )
  s.add_system("render", @spec.AccessSet::new(reads=[pos, sprite]), fn(_) { () })
  let seq = s.build_waves()
  let par = s.run_parallel(w, grain=1)
  assert_eq(par, seq)
  assert_eq(par.length(), 2)
  assert_eq(par[0].length(), 2)
}
