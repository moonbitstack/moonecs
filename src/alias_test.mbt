// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "World bracket component get/set and spawn callsite loc" {
  let w = @moonecs.world()
  let pos = w.register_component("Position")
  let e = w.spawn()
  w[(e, pos)] = "10,20"
  assert_eq(w[(e, pos)], Some("10,20"))
  w.remove(e, pos)
  assert_eq(w[(e, pos)], None)
}
