///|
/// Register a component while rejecting cyclic dependencies and capacity overflows.
pub fn World::register_component_checked(
  self : World,
  name : String,
  storage~ : @spec.StorageKind = @spec.StorageKind::Table,
  required~ : Array[@spec.ComponentId] = [],
  default_val~ : String = "",
) -> @spec.ComponentId raise @spec.EcsError {
  if self.components.length() >= self.config.max_components {
    raise @spec.EcsError::LimitExceeded(
      kind="components",
      limit=self.config.max_components,
    )
  }
  let next_id = self.components.length()
  for req in required {
    if req.id == next_id || self.has_req_path(req.id, next_id) {
      raise @spec.EcsError::CyclicRequire(component=name)
    }
  }
  self.register_component(name, storage~, required~, default_val~)
}

///|
fn World::has_req_path(self : World, start : Int32, target : Int32) -> Bool {
  let stack : Array[Int32] = [start]
  let visited : Map[Int32, Bool] = Map([])
  while !stack.is_empty() {
    match stack.pop() {
      None => ()
      Some(cur) => {
        if cur == target {
          return true
        }
        if visited.get(cur).unwrap_or(false) ||
          cur < 0 ||
          cur >= self.components.length() {
          continue
        }
        visited[cur] = true
        for req in self.components[cur].required {
          stack.push(req.id)
        }
      }
    }
  }
  false
}
