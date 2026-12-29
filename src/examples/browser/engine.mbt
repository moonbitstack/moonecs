///|
/// Browser glue for the live ECS workbench. Every value rendered on the page
/// is read back from the real World and Schedule; this package only formats
/// snapshots as JSON for the page script.

///|
priv struct Session {
  world : @world.World
  entities : Array[@spec.Entity]
  pos : @spec.ComponentId
  vel : @spec.ComponentId
  sprite : @spec.ComponentId
  shield : @spec.ComponentId
  sched : @sched.Schedule
  trace : Array[String]
  mut last : String
}

///|
fn event_name(ev : @spec.HookEvent) -> String {
  match ev {
    @spec.HookEvent::OnAdd => "OnAdd"
    @spec.HookEvent::OnInsert => "OnInsert"
    @spec.HookEvent::OnReplace => "OnReplace"
    @spec.HookEvent::OnRemove => "OnRemove"
  }
}

///|
fn comp_name(comp : Int32) -> String {
  match comp {
    0 => "Pos"
    1 => "Vel"
    2 => "Sprite"
    _ => "Shield"
  }
}

///|
fn comp_default(comp : Int32) -> String {
  match comp {
    0 => "0,0"
    1 => "1,0"
    2 => "hero"
    _ => "50"
  }
}

///|
fn Session::component(self : Session, comp : Int32) -> @spec.ComponentId {
  match comp {
    0 => self.pos
    1 => self.vel
    2 => self.sprite
    _ => self.shield
  }
}

///|
fn Session::new() -> Session {
  let trace : Array[String] = []
  let world = @moonecs.world()
  let pos = world.register_component("Pos", default_val="0,0")
  let vel = world.register_component("Vel", default_val="1,0")
  let sprite = world.register_component(
    "Sprite",
    required=[pos],
    default_val="hero",
  )
  let shield = world.register_component(
    "Shield",
    storage=@spec.StorageKind::Sparse,
    default_val="50",
  )
  world.on_hook(sprite, fn(_, ev) { trace.push("hook:" + event_name(ev)) })
  world.observe("audit", fn(trig) {
    trace.push("observer:" + event_name(trig.event))
  })
  let sched = @moonecs.schedule()
  sched.add_system("move", @moonecs.access(reads=[vel], writes=[pos]), fn(_) {
    ()
  })
  sched.add_system(
    "animate",
    @moonecs.access(reads=[sprite], writes=[sprite]),
    fn(_) { () },
  )
  sched.add_system("render", @moonecs.access(reads=[pos, sprite]), fn(_) { () })
  sched.add_system(
    "cleanup",
    @moonecs.access(reads=[shield], writes=[pos]),
    fn(_) { () },
    after=["render"],
  )
  let s : Session = {
    world,
    entities: [],
    pos,
    vel,
    sprite,
    shield,
    sched,
    trace,
    last: "seeded 4 entities",
  }
  seed(s)
  s
}

///|
fn seed(s : Session) -> Unit {
  let e0 = s.world.spawn()
  s.entities.push(e0)
  s.world.insert(e0, s.sprite, "hero")
  s.world.insert(e0, s.vel, "2,0")
  let e1 = s.world.spawn()
  s.entities.push(e1)
  s.world.insert(e1, s.sprite, "crate")
  s.world.set_parent(e1, e0)
  let e2 = s.world.spawn()
  s.entities.push(e2)
  s.world.insert(e2, s.pos, "7,7")
  s.world.insert(e2, s.shield, "80")
  let e3 = s.world.spawn()
  s.entities.push(e3)
  s.world.insert(e3, s.vel, "0,1")
}

///|
let session_box : Array[Session] = [Session::new()]

///|
fn session() -> Session {
  session_box[0]
}

///|
fn Session::mask(self : Session, e : @spec.Entity) -> String {
  let mut bits = ""
  bits = bits + (if self.world.has(e, self.pos) { "1" } else { "0" })
  bits = bits + (if self.world.has(e, self.vel) { "1" } else { "0" })
  bits = bits + (if self.world.has(e, self.sprite) { "1" } else { "0" })
  bits = bits + (if self.world.has(e, self.shield) { "1" } else { "0" })
  "0b" + bits
}

///|
fn Session::hid_of(self : Session, target : @spec.Entity) -> Int32 {
  for i = 0; i < self.entities.length(); i = i + 1 {
    let e = self.entities[i]
    if e.index == target.index && e.generation == target.generation {
      return i
    }
  }
  -1
}

///|
#export_name("mecs_reset")
pub fn mecs_reset() -> String {
  session_box[0] = Session::new()
  session().state_json()
}

///|
#export_name("mecs_state")
pub fn mecs_state() -> String {
  session().state_json()
}

///|
#export_name("mecs_spawn")
pub fn mecs_spawn() -> String {
  let s = session()
  let e = s.world.spawn()
  s.entities.push(e)
  s.last = "spawned slot " +
    e.index.to_string() +
    " gen " +
    e.generation.to_string() +
    " · " +
    s.mask(e)
  s.state_json()
}

///|
#export_name("mecs_despawn")
pub fn mecs_despawn(hid : Int32) -> String {
  let s = session()
  if hid < 0 || hid >= s.entities.length() {
    s.last = "unknown handle"
    return s.state_json()
  }
  let e = s.entities[hid]
  if !s.world.is_alive(e) {
    s.last = "stale handle e" + e.index.to_string() + " ignored"
    return s.state_json()
  }
  let slot = e.index
  let next_gen = e.generation + 1
  s.world.despawn(e)
  s.last = "despawned e" +
    slot.to_string() +
    " · gen " +
    e.generation.to_string() +
    " is stale · next spawn reuses slot as gen " +
    next_gen.to_string()
  s.state_json()
}

///|
#export_name("mecs_toggle")
pub fn mecs_toggle(hid : Int32, comp : Int32) -> String {
  let s = session()
  if hid < 0 || hid >= s.entities.length() {
    s.last = "unknown handle"
    return s.state_json()
  }
  let e = s.entities[hid]
  if !s.world.is_alive(e) {
    s.last = "stale handle e" + e.index.to_string() + " ignored"
    return s.state_json()
  }
  if comp < 0 || comp > 3 {
    s.last = "unknown component"
    return s.state_json()
  }
  let cid = s.component(comp)
  let name = comp_name(comp)
  let before = s.mask(e)
  let had_pos = s.world.has(e, s.pos)
  let mut verb = ""
  if s.world.has(e, cid) {
    s.world.remove(e, cid)
    verb = "removed"
  } else {
    s.world.insert(e, cid, comp_default(comp))
    verb = "inserted"
  }
  let after = s.mask(e)
  let mut note = ""
  if comp == 2 && !had_pos && s.world.has(e, s.pos) {
    note = " · Pos pulled in by required"
  }
  s.last = verb +
    " " +
    name +
    " on e" +
    e.index.to_string() +
    " · " +
    before +
    " → " +
    after +
    note
  s.state_json()
}

///|
#export_name("mecs_parent")
pub fn mecs_parent(child_hid : Int32, parent_hid : Int32) -> String {
  let s = session()
  if child_hid < 0 ||
    child_hid >= s.entities.length() ||
    parent_hid < 0 ||
    parent_hid >= s.entities.length() {
    s.last = "unknown handle"
    return s.state_json()
  }
  let child = s.entities[child_hid]
  let parent = s.entities[parent_hid]
  if !s.world.is_alive(child) || !s.world.is_alive(parent) {
    s.last = "stale handle cannot be related"
    return s.state_json()
  }
  if child_hid == parent_hid {
    s.last = "self-parenting refused"
    return s.state_json()
  }
  s.world.set_parent(child, parent)
  let kids = s.world.children_of(parent).length()
  s.last = "e" +
    child.index.to_string() +
    " ChildOf e" +
    parent.index.to_string() +
    " · children(e" +
    parent.index.to_string() +
    ") = " +
    kids.to_string()
  s.state_json()
}

///|
#export_name("mecs_run")
pub fn mecs_run() -> String {
  let s = session()
  let waves = s.sched.run(s.world) catch { _ => [] }
  let mut names = ""
  for i = 0; i < waves.length(); i = i + 1 {
    if i > 0 {
      names = names + " → "
    }
    names = names + "W" + (i + 1).to_string() + "["
    let wave = waves[i]
    for j = 0; j < wave.length(); j = j + 1 {
      if j > 0 {
        names = names + ","
      }
      names = names + wave[j]
    }
    names = names + "]"
  }
  s.last = "ran " + waves.length().to_string() + " waves: " + names
  s.state_json()
}
