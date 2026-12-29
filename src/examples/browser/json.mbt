///|
/// JSON serialization helpers for the browser ECS workbench session.
fn Session::value_json(
  self : Session,
  e : @spec.Entity,
  comp : @spec.ComponentId,
) -> String {
  match self.world.get(e, comp) {
    Some(v) => "\"" + v + "\""
    None => "null"
  }
}

///|
fn Session::waves_json(self : Session) -> String {
  let waves = self.sched.build_waves() catch { _ => [] }
  let mut out = "["
  for i = 0; i < waves.length(); i = i + 1 {
    if i > 0 {
      out = out + ","
    }
    out = out + "["
    let wave = waves[i]
    for j = 0; j < wave.length(); j = j + 1 {
      if j > 0 {
        out = out + ","
      }
      out = out + "\"" + wave[j] + "\""
    }
    out = out + "]"
  }
  out + "]"
}

///|
fn Session::state_json(self : Session) -> String {
  let mut handles = "["
  let masks : Array[String] = []
  let groups : Array[Array[Int32]] = []
  for hid = 0; hid < self.entities.length(); hid = hid + 1 {
    let e = self.entities[hid]
    let alive = self.world.is_alive(e)
    let mask = self.mask(e)
    if hid > 0 {
      handles = handles + ","
    }
    handles = handles +
      "{\"id\":" +
      hid.to_string() +
      ",\"slot\":" +
      e.index.to_string() +
      ",\"gen\":" +
      e.generation.to_string() +
      ",\"alive\":" +
      (if alive { "true" } else { "false" }) +
      ",\"mask\":\"" +
      mask +
      "\",\"pos\":" +
      self.value_json(e, self.pos) +
      ",\"vel\":" +
      self.value_json(e, self.vel) +
      ",\"sprite\":" +
      self.value_json(e, self.sprite) +
      ",\"shield\":" +
      self.value_json(e, self.shield)
    let parent = match self.world.parent_of(e) {
      Some(p) => self.hid_of(p)
      None => -1
    }
    handles = handles + ",\"parent\":" + parent.to_string() + ",\"children\":["
    let kids = self.world.children_of(e)
    for k = 0; k < kids.length(); k = k + 1 {
      if k > 0 {
        handles = handles + ","
      }
      handles = handles + self.hid_of(kids[k]).to_string()
    }
    handles = handles + "]}"
    if alive {
      let mut found = -1
      for g = 0; g < masks.length(); g = g + 1 {
        if masks[g] == mask {
          found = g
        }
      }
      if found < 0 {
        masks.push(mask)
        groups.push([])
        found = masks.length() - 1
      }
      groups[found].push(hid)
    }
  }
  handles = handles + "]"
  let mut archetypes = "["
  for g = 0; g < masks.length(); g = g + 1 {
    if g > 0 {
      archetypes = archetypes + ","
    }
    archetypes = archetypes + "{\"mask\":\"" + masks[g] + "\",\"handles\":["
    let group = groups[g]
    for k = 0; k < group.length(); k = k + 1 {
      if k > 0 {
        archetypes = archetypes + ","
      }
      archetypes = archetypes + group[k].to_string()
    }
    archetypes = archetypes + "]}"
  }
  archetypes = archetypes + "]"
  let mut trace_json = "["
  let start = if self.trace.length() > 6 { self.trace.length() - 6 } else { 0 }
  for i = start; i < self.trace.length(); i = i + 1 {
    if i > start {
      trace_json = trace_json + ","
    }
    trace_json = trace_json + "\"" + self.trace[i] + "\""
  }
  trace_json = trace_json + "]"
  "{\"handles\":" +
  handles +
  ",\"archetypes\":" +
  archetypes +
  ",\"waves\":" +
  self.waves_json() +
  ",\"trace\":" +
  trace_json +
  ",\"last\":\"" +
  self.last +
  "\"}"
}
