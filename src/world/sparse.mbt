///|
/// Paged sparse set providing O(1) entity lookup and dense swap-remove storage.
pub struct SparseSet[T] {
  page_size : Int32
  pages : Array[Array[Int32]]
  dense_entities : Array[Int32]
  dense_values : Array[T]
}

///|
/// Create an empty paged sparse set with an optional page size.
pub fn[T] SparseSet::new(page_size~ : Int32 = 64) -> SparseSet[T] {
  let size = if page_size > 0 { page_size } else { 64 }
  { page_size: size, pages: [], dense_entities: [], dense_values: [], }
}

///|
/// Number of active elements stored densely.
pub fn[T] SparseSet::length(self : SparseSet[T]) -> Int32 {
  self.dense_entities.length()
}

///|
fn[T] SparseSet::ensure_page(self : SparseSet[T], page_idx : Int32) -> Unit {
  while self.pages.length() <= page_idx {
    let page : Array[Int32] = []
    for i = 0; i < self.page_size; i = i + 1 {
      page.push(-1)
    }
    self.pages.push(page)
  }
}

///|
fn[T] SparseSet::slot_of(self : SparseSet[T], entity_idx : Int32) -> Int32 {
  if entity_idx < 0 {
    return -1
  }
  let page_idx = entity_idx / self.page_size
  if page_idx >= self.pages.length() {
    return -1
  }
  let offset = entity_idx % self.page_size
  self.pages[page_idx][offset]
}

///|
/// Return true when the entity slot is present in this sparse set.
pub fn[T] SparseSet::contains(self : SparseSet[T], entity_idx : Int32) -> Bool {
  self.slot_of(entity_idx) >= 0
}

///|
/// Read the value associated with an entity slot.
pub fn[T] SparseSet::get(self : SparseSet[T], entity_idx : Int32) -> T? {
  let dense_idx = self.slot_of(entity_idx)
  if dense_idx < 0 || dense_idx >= self.dense_values.length() {
    None
  } else {
    Some(self.dense_values[dense_idx])
  }
}

///|
/// Insert or overwrite the value for an entity slot in O(1) time.
pub fn[T] SparseSet::insert(
  self : SparseSet[T],
  entity_idx : Int32,
  value : T,
) -> Bool {
  if entity_idx < 0 {
    return false
  }
  let page_idx = entity_idx / self.page_size
  let offset = entity_idx % self.page_size
  self.ensure_page(page_idx)
  let existing = self.pages[page_idx][offset]
  if existing >= 0 {
    self.dense_values[existing] = value
    false
  } else {
    let dense_idx = self.dense_entities.length()
    self.dense_entities.push(entity_idx)
    self.dense_values.push(value)
    self.pages[page_idx][offset] = dense_idx
    true
  }
}

///|
/// Remove an entity slot via swap-remove, keeping the dense array packed.
pub fn[T] SparseSet::remove(self : SparseSet[T], entity_idx : Int32) -> T? {
  let dense_idx = self.slot_of(entity_idx)
  if dense_idx < 0 {
    return None
  }
  let last = self.dense_entities.length() - 1
  let removed = self.dense_values[dense_idx]
  if dense_idx != last {
    let moved_entity = self.dense_entities[last]
    self.dense_entities[dense_idx] = moved_entity
    self.dense_values[dense_idx] = self.dense_values[last]
    let m_page = moved_entity / self.page_size
    let m_off = moved_entity % self.page_size
    self.pages[m_page][m_off] = dense_idx
  }
  ignore(self.dense_entities.pop())
  ignore(self.dense_values.pop())
  let page_idx = entity_idx / self.page_size
  let offset = entity_idx % self.page_size
  self.pages[page_idx][offset] = -1
  Some(removed)
}

///|
/// Borrow a contiguous slice view over the packed dense values.
pub fn[T] SparseSet::values(self : SparseSet[T]) -> ArrayView[T] {
  self.dense_values[:]
}

///|
/// Borrow a contiguous slice view over the packed entity slot indices.
pub fn[T] SparseSet::entities(self : SparseSet[T]) -> ArrayView[Int32] {
  self.dense_entities[:]
}
