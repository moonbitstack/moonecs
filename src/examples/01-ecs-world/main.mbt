///|
fn main {
  let w = @moonecs.world()
  let tf = w.register_component("Transform", default_val="0,0")
  let sprite = w.register_component("Sprite", required=[tf], default_val="box")
  let e = w.spawn()
  w.insert(e, sprite, "player")
  let s = @moonecs.schedule()
  s.add_system("render", @moonecs.access(reads=[tf, sprite]), fn(_) { () })
  let waves = s.run(w) catch { _ => [] }
  println("01-ecs-world OK: has_tf=\{w.has(e, tf)}, waves=\{waves.length()}")
}
