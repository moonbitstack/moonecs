///|
test "formal laws hold on concrete examples" {
  assert_true(@laws.law_entity_gen_monotone(0))
  assert_true(@laws.law_entity_gen_monotone(42))
  assert_true(@laws.law_slot_reuse_distinct(0, 1))
  assert_true(@laws.law_archetype_count_nonneg(5, 2))
  assert_true(@laws.law_swap_remove_bounds(4, 1))
  assert_true(@laws.law_conflict_symmetric(true, false, false, true))
  assert_true(@laws.law_wave_disjoint_writes(false, true, false, true))
  assert_true(@laws.law_schedule_wave_bound(4, 2))
  assert_true(@laws.law_insert_hook_before_obs(0, 1, 2))
  assert_true(@laws.law_remove_obs_before_hook(0, 1))
  assert_true(@laws.law_exclusive_outdegree_one(1))
  assert_true(@laws.law_relation_parent_not_self(1, 2))
  assert_true(@laws.law_slot_index_valid(0, 8))
  assert_true(@laws.law_event_window_retention(10, 11))
  assert_true(@laws.law_event_window_retention(10, 12))
}
