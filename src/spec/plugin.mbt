///|
/// Runtime capacity and diagnostic limits resolved via `@moonknob`.
#derive(Eq, Debug)
pub(all) struct EcsConfig {
  max_entities : Int32
  max_components : Int32
  max_relation_depth : Int32
  max_command_queue : Int32
  check_ambiguities : Bool
}

///|
/// Return the default ECS configuration limits.
pub fn EcsConfig::defaults() -> EcsConfig {
  {
    max_entities: 1000000,
    max_components: 4096,
    max_relation_depth: 128,
    max_command_queue: 262144,
    check_ambiguities: false,
  }
}

///|
pub impl @moonknob.Mergeable for EcsConfig with fn merge_into(
  self,
  extra,
  m,
  prefix,
) {
  let k = fn(name : String) -> String {
    @moonknob.Merge::scoped_name(prefix, name)
  }
  {
    max_entities: m.pick(
      k("max_entities"),
      self.max_entities,
      Some(extra.max_entities),
    ),
    max_components: m.pick(
      k("max_components"),
      self.max_components,
      Some(extra.max_components),
    ),
    max_relation_depth: m.pick(
      k("max_relation_depth"),
      self.max_relation_depth,
      Some(extra.max_relation_depth),
    ),
    max_command_queue: m.pick(
      k("max_command_queue"),
      self.max_command_queue,
      Some(extra.max_command_queue),
    ),
    check_ambiguities: m.pick(
      k("check_ambiguities"),
      self.check_ambiguities,
      Some(extra.check_ambiguities),
    ),
  }
}

///|
/// Resolve ECS configuration with `Preset < Config < Flat` precedence.
pub fn EcsConfig::resolve(
  config? : EcsConfig,
  max_entities? : Int32,
  max_components? : Int32,
  max_relation_depth? : Int32,
  max_command_queue? : Int32,
  check_ambiguities? : Bool,
  wins~ : @moonknob.Wins = Extra,
) -> EcsConfig {
  let m = @moonknob.Merge::new(wins)
  let base = EcsConfig::defaults()
  let mid = match config {
    Some(c) => m.combine(base, c)
    None => base
  }
  {
    max_entities: m.pick("max_entities", mid.max_entities, max_entities),
    max_components: m.pick("max_components", mid.max_components, max_components),
    max_relation_depth: m.pick(
      "max_relation_depth",
      mid.max_relation_depth,
      max_relation_depth,
    ),
    max_command_queue: m.pick(
      "max_command_queue",
      mid.max_command_queue,
      max_command_queue,
    ),
    check_ambiguities: m.pick(
      "check_ambiguities",
      mid.check_ambiguities,
      check_ambiguities,
    ),
  }
}

///|
/// Open plugin trait for external subsystems contributing names during setup.
pub(open) trait Plugin {
  fn name(Self) -> String
  fn build(Self, Array[String]) -> Unit
}

///|
/// Open builder contract passed to modular app plugins.
pub(open) trait AppBuilder {
  fn register_name(Self, String) -> Unit
  fn has_plugin(Self, String) -> Bool
}

///|
/// Open extension point for schedule transformation or validation passes.
pub(open) trait SchedulePass {
  fn pass_name(Self) -> String
  fn apply(Self, Array[Array[String]]) -> Array[Array[String]]
}
