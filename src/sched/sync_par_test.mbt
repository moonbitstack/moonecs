///|
test "Schedule::run_parallel matches Schedule::run across schedules" {
  let w_seq = @world.World::new()
  let a = w_seq.register_component("A", default_val="0")
  let b = w_seq.register_component("B", default_val="0")
  let c = w_seq.register_component("C", default_val="0")
  let e1 = w_seq.spawn()
  w_seq.insert(e1, a, "1")
  let build = (
    ent : @spec.Entity,
    ca : @spec.ComponentId,
    cb : @spec.ComponentId,
    cc : @spec.ComponentId,
  ) => {
    let s = @sched.Schedule::new()
    s.add_system("sys_a", @spec.AccessSet::new(writes=[ca]), w => {
      w.insert(ent, ca, "2")
    })
    s.add_system("sys_b", @spec.AccessSet::new(writes=[cb]), w => {
      w.insert(ent, cb, "3")
    })
    s.add_system(
      "sys_c",
      @spec.AccessSet::new(reads=[ca, cb], writes=[cc]),
      w => w.insert(ent, cc, "4"),
      after=["sys_a", "sys_b"],
    )
    s
  }
  let s_seq = build(e1, a, b, c)
  let waves_seq = try! s_seq.run(w_seq)
  for
    sched in [
      @par.ParSchedule::Static,
      @par.ParSchedule::WorkStealing,
      @par.ParSchedule::Guided,
    ] {
    let w = @world.World::new()
    let ca = w.register_component("A", default_val="0")
    let cb = w.register_component("B", default_val="0")
    let cc = w.register_component("C", default_val="0")
    let e = w.spawn()
    w.insert(e, ca, "1")
    let s_par = build(e, ca, cb, cc)
    let waves_par = try! s_par.run_parallel(w, schedule=sched)
    assert_eq(waves_par, waves_seq)
    assert_eq(w.get(e, ca), w_seq.get(e1, a))
    assert_eq(w.get(e, cb), w_seq.get(e1, b))
    assert_eq(w.get(e, cc), w_seq.get(e1, c))
  }
}
