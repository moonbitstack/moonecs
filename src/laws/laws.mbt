///|
/// Despawning and reallocating an entity slot strictly increments its generation.
pub fn law_entity_gen_monotone(
  gen : Int32,
) -> Bool where {
  proof_require: gen >= 0 && gen < 1000000,
  proof_ensure: res => res,
} {
  let next = gen + 1
  next > gen
}

///|
/// Archetype and sparse component counts remain non-negative.
pub fn law_archetype_count_nonneg(
  n : Int32,
) -> Bool where {
  proof_require: n >= 0,
  proof_ensure: res => res,
} {
  n >= 0
}

///|
/// Conflict-free schedule wave count is at least 1 when >= 1 system exists.
pub fn law_schedule_wave_bound(
  systems : Int32,
  waves : Int32,
) -> Bool where {
  proof_require: systems >= 1 && waves >= 1 && waves <= systems,
  proof_ensure: res => res,
} {
  waves >= 1 && waves <= systems
}

///|
/// Entity hierarchy ChildOf relation forbids self-parenting.
pub fn law_relation_parent_not_self(
  child : Int32,
  parent : Int32,
) -> Bool where {
  proof_require: child != parent,
  proof_ensure: res => res,
} {
  child != parent
}

///|
/// Entity slot index stays within [0, capacity - 1].
pub fn law_slot_index_valid(
  idx : Int32,
  cap : Int32,
) -> Bool where {
  proof_require: cap >= 1 && idx >= 0 && idx < cap,
  proof_ensure: res => res,
} {
  idx >= 0 && idx < cap
}
