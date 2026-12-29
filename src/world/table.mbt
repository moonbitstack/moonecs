///|
/// Typed contiguous Structure-of-Arrays column storing one component type densely.
pub struct Col[T] {
  data : Array[T]
}

///|
/// Create an empty typed column.
pub fn[T] Col::new() -> Col[T] {
  { data: [], }
}

///|
/// Number of dense elements in the column.
pub fn[T] Col::length(self : Col[T]) -> Int32 {
  self.data.length()
}

///|
/// Append a value to the end of the column.
pub fn[T] Col::push(self : Col[T], value : T) -> Unit {
  self.data.push(value)
}

///|
/// Read the element at a dense row index.
pub fn[T] Col::get(self : Col[T], row : Int32) -> T? {
  if row < 0 || row >= self.data.length() {
    None
  } else {
    Some(self.data[row])
  }
}

///|
/// Overwrite the element at a dense row index if in range.
pub fn[T] Col::set(self : Col[T], row : Int32, value : T) -> Bool {
  if row < 0 || row >= self.data.length() {
    false
  } else {
    self.data[row] = value
    true
  }
}

///|
/// Remove a row by swapping it with the last row in O(1) time.
pub fn[T] Col::swap_remove(self : Col[T], row : Int32) -> T? {
  let len = self.data.length()
  if row < 0 || row >= len {
    return None
  }
  let last = len - 1
  let removed = self.data[row]
  if row != last {
    self.data[row] = self.data[last]
  }
  ignore(self.data.pop())
  Some(removed)
}

///|
/// Borrow a contiguous slice view over the dense column elements.
pub fn[T] Col::as_view(self : Col[T]) -> ArrayView[T] {
  self.data[:]
}

///|
/// Archetype table storing entities sharing an identical component mask.
pub struct Archetype {
  id : Int32
  mask : @seq.BitSet
  entities : Array[Int32]
  entity_rows : Map[Int32, Int32]
  cols : Map[Int32, Col[String]]
  add_edges : Map[Int32, Int32]
  remove_edges : Map[Int32, Int32]
}

///|
/// Create an archetype table for the given id and component bitmask.
pub fn Archetype::new(id : Int32, mask : @seq.BitSet) -> Archetype {
  {
    id,
    mask,
    entities: [],
    entity_rows: Map([]),
    cols: Map([]),
    add_edges: Map([]),
    remove_edges: Map([]),
  }
}

///|
/// Number of entities currently stored in this archetype.
pub fn Archetype::length(self : Archetype) -> Int32 {
  self.entities.length()
}

///|
/// Append an entity row and its component values to this archetype.
pub fn Archetype::push_row(
  self : Archetype,
  entity_idx : Int32,
  values : Map[Int32, String],
) -> Int32 {
  let row = self.entities.length()
  self.entities.push(entity_idx)
  self.entity_rows[entity_idx] = row
  for cid, val in values {
    let col = self.cols.get(cid).unwrap_or(Col::new())
    col.push(val)
    self.cols[cid] = col
  }
  row
}

///|
/// Read a component value for an entity stored in this archetype.
pub fn Archetype::get_value(
  self : Archetype,
  entity_idx : Int32,
  comp_id : Int32,
) -> String? {
  match self.entity_rows.get(entity_idx) {
    Some(row) =>
      match self.cols.get(comp_id) {
        Some(col) => col.get(row)
        None => None
      }
    None => None
  }
}

///|
/// Update a component value for an entity already stored in this archetype.
pub fn Archetype::set_value(
  self : Archetype,
  entity_idx : Int32,
  comp_id : Int32,
  val : String,
) -> Bool {
  match self.entity_rows.get(entity_idx) {
    Some(row) =>
      match self.cols.get(comp_id) {
        Some(col) => col.set(row, val)
        None => false
      }
    None => false
  }
}

///|
/// Swap-remove an entity row, returning its component values and any moved entity.
pub fn Archetype::swap_remove_row(
  self : Archetype,
  entity_idx : Int32,
) -> Map[Int32, String] {
  let extracted : Map[Int32, String] = Map([])
  match self.entity_rows.get(entity_idx) {
    None => extracted
    Some(row) => {
      let last = self.entities.length() - 1
      let moved_entity = if row != last {
        Some(self.entities[last])
      } else {
        None
      }
      for cid, col in self.cols {
        match col.swap_remove(row) {
          Some(v) => extracted[cid] = v
          None => ()
        }
      }
      if row != last {
        self.entities[row] = self.entities[last]
      }
      ignore(self.entities.pop())
      self.entity_rows.remove(entity_idx)
      match moved_entity {
        Some(m) => self.entity_rows[m] = row
        None => ()
      }
      extracted
    }
  }
}

///|
/// Return a canonical string key for a component bitmask.
pub fn mask_key(mask : @seq.BitSet) -> String {
  let ids = mask.to_array()
  let buf = StringBuilder()
  for i = 0; i < ids.length(); i = i + 1 {
    if i > 0 {
      buf.write_char(',')
    }
    buf.write_string(ids[i].to_string())
  }
  buf.to_string()
}
