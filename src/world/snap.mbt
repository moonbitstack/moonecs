///|
/// Deferred structural edit queued on a world and applied during `flush`.
pub(all) enum Command {
  SetComponent(@spec.Entity, @spec.ComponentId, String)
  RemoveComponent(@spec.Entity, @spec.ComponentId)
  Despawn(@spec.Entity)
  DespawnRecursive(@spec.Entity)
  AddPair(@spec.Entity, @spec.Pair)
  RemovePair(@spec.Entity, @spec.Pair)
}

///|
/// Per-system deferred command buffer merged deterministically after a wave.
pub struct CommandQueue {
  items : Array[Command]
}

///|
/// Create an empty command queue.
pub fn CommandQueue::new() -> CommandQueue {
  { items: [], }
}

///|
/// Append a command to this queue.
pub fn CommandQueue::push(self : CommandQueue, cmd : Command) -> Unit {
  self.items.push(cmd)
}

///|
/// Number of queued commands pending flush.
pub fn CommandQueue::length(self : CommandQueue) -> Int32 {
  self.items.length()
}

///|
/// Queue a structural command onto the world's command buffer.
pub fn World::queue(self : World, cmd : Command) -> Unit {
  self.commands.push(cmd)
}

///|
/// Merge a worker `CommandQueue` into the world in deterministic FIFO order.
pub fn World::merge_queue(self : World, q : CommandQueue) -> Unit {
  for cmd in q.items {
    self.commands.push(cmd)
  }
  q.items.clear()
}

///|
/// Apply all queued commands in FIFO order and clear the buffer.
pub fn World::flush(self : World) -> Unit {
  let pending : Array[Command] = []
  for c in self.commands {
    pending.push(c)
  }
  self.commands.clear()
  for c in pending {
    match c {
      SetComponent(e, cid, v) => self.insert(e, cid, v)
      RemoveComponent(e, cid) => self.remove(e, cid)
      Despawn(e) => self.despawn(e)
      DespawnRecursive(e) => self.despawn_recursive(e)
      AddPair(e, pair) => self.add_pair(e, pair)
      RemovePair(e, pair) => self.remove_pair(e, pair)
    }
  }
}

///|
fn write_str(buf : @buffer.Buffer, s : String) -> Unit {
  let bytes = @utf8.encode(s)
  @fixed.write_i32(buf, bytes.length(), order=Little)
  buf.write_bytesview(bytes[:])
}

///|
fn read_str(cur : @slice.Cursor) -> String raise @slice.Refused {
  let len = cur.read_i32(order=Little)
  let view = cur.read_bytes(len)
  @utf8.decode_lossy(view)
}

///|
/// Deterministic binary snapshot encoded via `@moonvar` for rollback sync.
pub fn World::snapshot(self : World) -> Bytes {
  let buf = Buffer()
  @fixed.write_i32(buf, self.tick, order=Little)
  @fixed.write_i32(buf, self.frame, order=Little)
  // Entity slots in index order
  @fixed.write_i32(buf, self.alive.length(), order=Little)
  for i = 0; i < self.alive.length(); i = i + 1 {
    @fixed.write_u8(buf, if self.alive[i] { 1 } else { 0 })
    @fixed.write_i32(buf, self.generations[i], order=Little)
  }
  // Components in canonical (ComponentId, EntityIndex) order
  @fixed.write_i32(buf, self.components.length(), order=Little)
  for cid = 0; cid < self.components.length(); cid = cid + 1 {
    let entries : Array[(Int32, String)] = []
    let comp_id : @spec.ComponentId = { id: cid, }
    for idx = 0; idx < self.alive.length(); idx = idx + 1 {
      if self.alive[idx] {
        let e : @spec.Entity = {
          index: idx,
          generation: self.generations[idx],
        }
        match self.get(e, comp_id) {
          Some(v) => entries.push((idx, v))
          None => ()
        }
      }
    }
    @fixed.write_i32(buf, entries.length(), order=Little)
    for pair in entries {
      @fixed.write_i32(buf, pair.0, order=Little)
      write_str(buf, pair.1)
    }
  }
  // Relations in canonical (RelationId, SourceIndex) order
  @fixed.write_i32(buf, self.relations.length(), order=Little)
  for rid = 0; rid < self.relations.length(); rid = rid + 1 {
    let edges : Array[(Int32, Int32, Int32)] = []
    match self.rel_out.get(rid) {
      Some(out_map) =>
        for sidx = 0; sidx < self.alive.length(); sidx = sidx + 1 {
          match out_map.get(sidx) {
            Some(targets) =>
              for t in targets {
                edges.push((sidx, t.index, t.generation))
              }
            None => ()
          }
        }
      None => ()
    }
    @fixed.write_i32(buf, edges.length(), order=Little)
    for edge in edges {
      @fixed.write_i32(buf, edge.0, order=Little)
      @fixed.write_i32(buf, edge.1, order=Little)
      @fixed.write_i32(buf, edge.2, order=Little)
    }
  }
  buf.to_bytes()
}

///|
/// Restore entity slots, components, and relations from a `World::snapshot` blob.
pub fn World::restore(self : World, data : Bytes) -> Unit raise @slice.Refused {
  let cur = @slice.Cursor::of(data[:])
  self.tick = cur.read_i32(order=Little)
  self.frame = cur.read_i32(order=Little)
  let slot_count = cur.read_i32(order=Little)
  self.alive.clear()
  self.generations.clear()
  self.free_list.clear()
  self.masks.clear()
  self.entity_arch.clear()
  self.archetypes.clear()
  self.archetype_by_key.clear()
  let empty_mask = @seq.BitSet::new()
  self.archetypes.push(Archetype::new(0, empty_mask))
  self.archetype_by_key[mask_key(empty_mask)] = 0
  for cid = 0; cid < self.components.length(); cid = cid + 1 {
    match self.components[cid].storage {
      Sparse => self.sparse[cid] = SparseSet::new()
      Table => ()
    }
  }
  for i = 0; i < slot_count; i = i + 1 {
    let is_live = cur.read_u8() != 0
    let gen = cur.read_i32(order=Little)
    self.alive.push(is_live)
    self.generations.push(gen)
    if is_live {
      self.masks[i] = @seq.BitSet::new()
      ignore(self.archetypes[0].push_row(i, Map([])))
      self.entity_arch[i] = 0
    } else {
      self.free_list.push(i)
    }
  }
  let comp_count = cur.read_i32(order=Little)
  for cid = 0; cid < comp_count; cid = cid + 1 {
    let entry_count = cur.read_i32(order=Little)
    for k = 0; k < entry_count; k = k + 1 {
      let idx = cur.read_i32(order=Little)
      let val = read_str(cur)
      if cid < self.components.length() &&
        idx >= 0 &&
        idx < self.alive.length() &&
        self.alive[idx] {
        let mask = self.masks.get(idx).unwrap_or(@seq.BitSet::new())
        ignore(mask.insert(cid))
        self.masks[idx] = mask
        match self.components[cid].storage {
          Sparse => {
            let store = self.sparse.get(cid).unwrap_or(SparseSet::new())
            ignore(store.insert(idx, val))
            self.sparse[cid] = store
          }
          Table => self.move_to_archetype(idx, mask, cid, Some(val))
        }
      }
    }
  }
  for rid = 0; rid < self.relations.length(); rid = rid + 1 {
    self.rel_out[rid] = Map([])
    self.rel_in[rid] = Map([])
  }
  let rel_count = cur.read_i32(order=Little)
  for rid = 0; rid < rel_count; rid = rid + 1 {
    let edge_count = cur.read_i32(order=Little)
    for k = 0; k < edge_count; k = k + 1 {
      let sidx = cur.read_i32(order=Little)
      let tidx = cur.read_i32(order=Little)
      let tgen = cur.read_i32(order=Little)
      if rid < self.relations.length() &&
        sidx >= 0 &&
        sidx < self.alive.length() &&
        self.alive[sidx] {
        let src : @spec.Entity = {
          index: sidx,
          generation: self.generations[sidx],
        }
        let tgt : @spec.Entity = { index: tidx, generation: tgen, }
        self.link_one(rid, src, tgt)
      }
    }
  }
}
