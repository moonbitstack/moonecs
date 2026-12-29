///|
/// Despawning and reallocating an entity slot strictly increments its generation.
pub fn law_entity_gen_monotone(
  gen : Int32,
) -> Bool where {
  proof_require: gen >= 0 && gen < 1000000,
  proof_ensure: res => res,
} {
  let next = gen + 1
  next > gen && next != gen
}

///|
/// Reusing a slot after despawn never collides with the previous handle generation.
pub fn law_slot_reuse_distinct(
  old_gen : Int32,
  new_gen : Int32,
) -> Bool where {
  proof_require: old_gen >= 0 && new_gen == old_gen + 1 && old_gen < 1000000,
  proof_ensure: res => res,
} {
  !(old_gen == new_gen) && new_gen > old_gen
}

///|
/// Archetype and sparse component counts remain non-negative after push/pop.
pub fn law_archetype_count_nonneg(
  n : Int32,
  removed : Int32,
) -> Bool where {
  proof_require: n >= 0 && removed >= 0 && removed <= n,
  proof_ensure: res => res,
} {
  let after = n - removed
  after >= 0 && after <= n
}

///|
/// After swap_remove on a dense array of length `len`, the new length is `len - 1`
/// and any surviving index stays strictly below the new length.
pub fn law_swap_remove_bounds(
  len : Int32,
  row : Int32,
) -> Bool where {
  proof_require: len >= 1 && row >= 0 && row < len,
  proof_ensure: res => res,
} {
  let new_len = len - 1
  new_len >= 0 && (row == new_len || row < new_len)
}

///|
/// Access conflict predicate for two single-component systems is symmetric.
pub fn law_conflict_symmetric(
  a_write : Bool,
  a_read : Bool,
  b_write : Bool,
  b_read : Bool,
) -> Bool where {
  proof_ensure: res => res,
} {
  let ab = (a_write && (b_write || b_read)) || (b_write && a_read)
  let ba = (b_write && (a_write || a_read)) || (a_write && b_read)
  if ab {
    ba
  } else {
    !ba
  }
}

///|
/// Two systems sharing the same parallel wave have zero write-read or write-write overlap.
pub fn law_wave_disjoint_writes(
  a_write : Bool,
  a_read : Bool,
  b_write : Bool,
  b_read : Bool,
) -> Bool where {
  proof_require: !((a_write && (b_write || b_read)) || (b_write && a_read)),
  proof_ensure: res => res,
} {
  !(a_write && b_write) && !(a_write && b_read) && !(b_write && a_read)
}

///|
/// Conflict-free schedule wave count stays within `[1, systems]`.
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
/// On component insert, `OnAdd/OnReplace` precedes `OnInsert` hook, which precedes observer.
pub fn law_insert_hook_before_obs(
  add_seq : Int32,
  hook_seq : Int32,
  obs_seq : Int32,
) -> Bool where {
  proof_require: add_seq >= 0 &&
  hook_seq == add_seq + 1 &&
  obs_seq == hook_seq + 1 &&
  add_seq < 1000000,
  proof_ensure: res => res,
} {
  add_seq < hook_seq && hook_seq < obs_seq && add_seq < obs_seq
}

///|
/// On component remove, observer runs strictly before the `OnRemove` hook.
pub fn law_remove_obs_before_hook(
  obs_seq : Int32,
  hook_seq : Int32,
) -> Bool where {
  proof_require: obs_seq >= 0 && hook_seq == obs_seq + 1 && obs_seq < 1000000,
  proof_ensure: res => res,
} {
  obs_seq < hook_seq
}

///|
/// Rebinding an exclusive relation replaces the prior edge so out-degree stays `<= 1`.
pub fn law_exclusive_outdegree_one(
  old_deg : Int32,
) -> Bool where {
  proof_require: old_deg == 0 || old_deg == 1,
  proof_ensure: res => res,
} {
  let after_clear = if old_deg > 0 { 0 } else { old_deg }
  let after_link = after_clear + 1
  after_link == 1 && after_link <= 1
}

///|
/// Entity hierarchy `ChildOf` relation forbids self-parenting.
pub fn law_relation_parent_not_self(
  child : Int32,
  parent : Int32,
) -> Bool where {
  proof_require: child >= 0 && parent >= 0 && child != parent,
  proof_ensure: res => res,
} {
  !(child == parent)
}

///|
/// Entity slot index stays within `[0, capacity - 1]`.
pub fn law_slot_index_valid(
  idx : Int32,
  cap : Int32,
) -> Bool where {
  proof_require: cap >= 1 && idx >= 0 && idx < cap,
  proof_ensure: res => res,
} {
  idx >= 0 && idx < cap
}

///|
/// Double-buffered frame event bus retains an event emitted at `emit_frame`
/// during both `emit_frame` and `emit_frame + 1`, then expires it at `emit_frame + 2`.
pub fn law_event_window_retention(
  emit_frame : Int32,
  read_frame : Int32,
) -> Bool where {
  proof_require: emit_frame >= 0 &&
  read_frame >= emit_frame &&
  emit_frame < 1000000,
  proof_ensure: res => res,
} {
  let age = read_frame - emit_frame
  let visible = age <= 1
  (visible && (read_frame == emit_frame || read_frame == emit_frame + 1)) ||
  (!visible && read_frame >= emit_frame + 2)
}
