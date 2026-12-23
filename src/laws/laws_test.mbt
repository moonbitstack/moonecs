// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "ecs law invariants" {
  assert_true(@laws.law_entity_gen_monotone(0))
  assert_true(@laws.law_archetype_count_nonneg(0))
  assert_true(@laws.law_schedule_wave_bound(4, 2))
  assert_true(@laws.law_relation_parent_not_self(1, 2))
  assert_true(@laws.law_slot_index_valid(0, 8))
}
