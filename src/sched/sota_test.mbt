///|
struct ReverseWavePass {}

///|
impl @spec.SchedulePass for ReverseWavePass with fn pass_name(self) {
  ignore(self)
  "reverse"
}

///|
impl @spec.SchedulePass for ReverseWavePass with fn apply(self, waves) {
  ignore(self)
  waves.map(fn(w) { w.copy() })
}

///|
test "resource conflicts split systems into separate waves" {
  let w = @world.World::new()
  let score = w.register_resource("Score", initial="0")
  let s = @sched.Schedule::new()
  s.add_system("writer", @spec.AccessSet::new(res_writes=[score]), fn(_) { () })
  s.add_system("reader", @spec.AccessSet::new(res_reads=[score]), fn(_) { () })
  let waves = try! s.build_waves()
  assert_eq(waves, [["writer"], ["reader"]])
}

///|
test "run_if, SystemSet ordering, check_ambiguities, and SchedulePass" {
  let w = @world.World::new()
  let pos = w.register_component("Pos")
  let vel = w.register_component("Vel")
  let s = @sched.Schedule::new()
  let log : Array[String] = []
  s.add_system_if(
    "skip_me",
    @spec.AccessSet::new(writes=[pos]),
    fn(_) { false },
    fn(_) { log.push("skip") },
    set_name="physics",
  )
  s.add_system_if(
    "run_me",
    @spec.AccessSet::new(writes=[vel]),
    fn(_) { true },
    fn(_) { log.push("run") },
    set_name="input",
  )
  s.order_set_after("physics", "input")
  s.add_pass(ReverseWavePass::{ })
  let waves = try! s.run(w)
  assert_eq(waves, [["run_me"], ["skip_me"]])
  assert_eq(log, ["run"])

  let amb = @sched.Schedule::new()
  amb.add_system("w1", @spec.AccessSet::new(writes=[pos]), fn(_) { () })
  amb.add_system("w2", @spec.AccessSet::new(writes=[pos]), fn(_) { () })
  assert_eq(amb.check_ambiguities(), [("w1", "w2")])
}

///|
test "PipeStage merges access sets and executes sequentially" {
  let w = @world.World::new()
  let a = w.register_component("A")
  let b = w.register_component("B")
  let order : Array[String] = []
  let p1 = @sched.PipeStage::new("s1", @spec.AccessSet::new(reads=[a]), fn(_) {
    order.push("s1")
  })
  let p2 = @sched.PipeStage::new("s2", @spec.AccessSet::new(writes=[b]), fn(_) {
    order.push("s2")
  })
  let merged = p1.pipe(p2)
  assert_eq(merged.access.reads, [a])
  assert_eq(merged.access.writes, [b])
  let s = @sched.Schedule::new()
  s.add_pipe(merged)
  let waves = try! s.run(w)
  assert_eq(waves, [["s1->s2"]])
  assert_eq(order, ["s1", "s2"])
}
