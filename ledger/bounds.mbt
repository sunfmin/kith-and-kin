// The ledger's decisions on numbers, each proved by `moon prove` to be the
// one its contract states.

///|
/// Whether a line numbered `seq` may follow the line `last` of its chat, 0
/// before the first: no gap, no repeat.
fn follows(
  last : Int32,
  seq : Int32,
) -> Bool where {
  proof_require: 0 <= last,
  proof_ensure: result => !result || (1 <= seq && last < seq && seq <= last + 1),
} {
  seq == last + 1
}

///|
/// Whether a promise may be settled `after` days from the day it was made:
/// only while it is open, never before it was made.
fn settles(
  open : Bool,
  after : Int32,
) -> Bool where {
  proof_ensure: result => result == (open && 0 <= after),
} {
  open && after >= 0
}

///|
/// Whether a promise due `left` days from now is overdue: its day is past,
/// not today.
fn overdue(
  left : Int32,
) -> Bool where {
  proof_ensure: result => result == (left <= -1),
} {
  left < 0
}

///|
/// Whether someone last talked with `since` days ago is quiet, when `days`
/// without a word is what quiet means.
fn quiet(
  since : Int32,
  days : Int32,
) -> Bool where {
  proof_require: 1 <= days,
  proof_ensure: result => result == !(since < days),
} {
  since >= days
}

///|
/// Whether a file of `size` bytes goes into git, where `limit` MiB is the
/// most one may have.
pub fn fits_git(
  size : Int64,
  limit : Int64,
) -> Bool where {
  proof_require: 0L <= size && 1L <= limit && limit <= 999999999L,
  proof_ensure: result => result == !(size > limit * 1048576L),
} {
  size <= limit * 1048576L
}
