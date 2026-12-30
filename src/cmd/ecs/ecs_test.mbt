///|
test "scan and emit #ecs.{component,system,event} via moonast" {
  let src =
    #|#ecs.component(storage=Table, require=[Transform], default="0,0")
    #|pub struct Sprite {
    #|  id : Int32
    #|}
    #|
    #|#ecs.component(storage=Sparse, default="0")
    #|pub struct Transform {
    #|  x : Double
    #|}
    #|
    #|#ecs.component(storage=Table, default="1,0")
    #|pub struct Velocity {
    #|  dx : Double
    #|}
    #|
    #|#ecs.event(name="Hit")
    #|pub struct HitEvent {
    #|  damage : Int32
    #|}
    #|
    #|#ecs.system()
    #|pub fn input_sys(v : Read[Velocity]) -> Unit {
    #|  ignore(v)
    #|}
    #|
    #|#ecs.system()
    #|pub fn move_sys(t : Write[Transform], v : Read[Velocity], sc : ResMut[Score]) -> Unit {
    #|  ignore(t)
    #|  ignore(v)
    #|  ignore(sc)
    #|}
    #|
    #|#ecs.system(after=[move_sys])
    #|pub fn render_sys(s : Query[Sprite], t : Read[Transform], tm : Res[Time]) -> Unit {
    #|  ignore(s)
    #|  ignore(t)
    #|  ignore(tm)
    #|}
    #|
  let mod = match @ecs.scan("game.mbt", src) {
    Ok(m) => m
    Err(msg) => fail("scan failed: \{msg}")
  }
  assert_eq(mod.components.length(), 3)
  assert_eq(mod.events.length(), 1)
  assert_eq(mod.events[0].name, "Hit")
  assert_eq(mod.systems.length(), 3)
  assert_eq(mod.systems[0].reads, ["Velocity"])
  assert_eq(mod.systems[1].writes, ["Transform"])
  assert_eq(mod.systems[1].reads, ["Velocity"])
  assert_eq(mod.systems[1].res_writes, ["Score"])
  assert_eq(mod.systems[2].reads, ["Sprite", "Transform"])
  assert_eq(mod.systems[2].res_reads, ["Time"])
  assert_eq(mod.systems[2].after, ["move_sys"])

  // Dual-frontend equivalence: ComponentMeta matches hand-written World::register_component
  let metas = match @ecs.component_metas(mod) {
    Ok(xs) => xs
    Err(msg) => fail("component_metas failed: \{msg}")
  }
  let world = @world.World::new()
  let t_id = world.register_component(
    "Transform",
    storage=@spec.StorageKind::Sparse,
    default_val="0",
  )
  let s_id = world.register_component(
    "Sprite",
    storage=@spec.StorageKind::Table,
    required=[t_id],
    default_val="0,0",
  )
  let v_id = world.register_component(
    "Velocity",
    storage=@spec.StorageKind::Table,
    default_val="1,0",
  )
  assert_eq(metas.length(), 3)
  assert_eq(metas[0], world.components[t_id.id])
  assert_eq(metas[1], world.components[s_id.id])
  assert_eq(metas[2], world.components[v_id.id])

  // Dual-frontend equivalence: Schedule::build_waves matches hand-written Schedule::add_system
  let comp_ids : Map[String, @spec.ComponentId] = Map([])
  for m in metas {
    comp_ids[m.name] = m.id
  }
  let res_ids : Map[String, @spec.ResourceId] = Map([])
  res_ids["Time"] = world.register_resource("Time")
  res_ids["Score"] = world.register_resource("Score")

  let gen_sched = @sched.Schedule::new()
  for s in mod.systems {
    let rs = s.reads.map(fn(n) { comp_ids.get(n).unwrap() })
    let ws = s.writes.map(fn(n) { comp_ids.get(n).unwrap() })
    let rrs = s.res_reads.map(fn(n) { res_ids.get(n).unwrap() })
    let rws = s.res_writes.map(fn(n) { res_ids.get(n).unwrap() })
    gen_sched.add_system(
      s.name,
      @spec.AccessSet::new(reads=rs, writes=ws, res_reads=rrs, res_writes=rws),
      fn(_) { () },
      after=s.after,
    )
  }
  let hand_sched = @sched.Schedule::new()
  hand_sched.add_system("input_sys", @spec.AccessSet::new(reads=[v_id]), fn(_) {
    ()
  })
  hand_sched.add_system(
    "move_sys",
    @spec.AccessSet::new(reads=[v_id], writes=[t_id], res_writes=[
      res_ids.get("Score").unwrap(),
    ]),
    fn(_) { () },
  )
  hand_sched.add_system(
    "render_sys",
    @spec.AccessSet::new(reads=[s_id, t_id], res_reads=[
      res_ids.get("Time").unwrap(),
    ]),
    fn(_) { () },
    after=["move_sys"],
  )
  let gen_waves = gen_sched.build_waves()
  let hand_waves = hand_sched.build_waves()
  assert_eq(gen_waves, hand_waves)

  // Emitted code contains key declarations and ordered registration
  let code = match @ecs.emit_mbt("game.mbt", src) {
    Ok(c) => c
    Err(msg) => fail("emit_mbt failed: \{msg}")
  }
  assert_true(code.contains("pub struct EcsIds"))
  assert_true(code.contains("pub fn register_ecs_components"))
  assert_true(code.contains("pub fn build_ecs_schedule"))
  assert_true(code.contains("pub fn ecs_events"))
  assert_true(code.contains("required=[transform]"))
  assert_true(code.contains("storage=@spec.StorageKind::Sparse"))
  assert_true(code.contains("after=[\"move_sys\"]"))
  assert_true(code.contains("[\"Hit\"]"))
}

///|
test "scan and emit reject invalid storage and cyclic require" {
  let bad_storage =
    #|#ecs.component(storage=Unknown)
    #|pub struct Bad {
    #|  x : Int32
    #|}
    #|
  assert_true(@ecs.scan("bad.mbt", bad_storage) is Err(_))

  let cyclic =
    #|#ecs.component(require=[B])
    #|pub struct A {
    #|  x : Int32
    #|}
    #|
    #|#ecs.component(require=[A])
    #|pub struct B {
    #|  y : Int32
    #|}
    #|
  let cyc_mod = match @ecs.scan("cyc.mbt", cyclic) {
    Ok(m) => m
    Err(msg) => fail("scan cyclic failed: \{msg}")
  }
  assert_true(@ecs.component_metas(cyc_mod) is Err(_))
  assert_true(@ecs.emit_module(cyc_mod) is Err(_))
}
