///|
/// The text a raw line writes and the second `@kith.instant` reads are each
/// other's inverse, whatever the day the second falls on.
test "utc_text writes the second instant reads" {
  for
    text in [
      "2026-12-11T01:38:52Z", "2026-01-01T00:00:00Z", "2026-12-31T23:59:59Z", "1970-01-01T00:00:00Z",
      "2024-02-29T12:00:00Z",
    ] {
    let (_, second) = @kith.instant(text).unwrap()
    assert_eq(utc_text(second), text)
  }
}

///|
/// The offset is how far the clocks here are ahead of UTC: a day's midnight
/// here, moved by the offset at that second, is 00:00 of that day on a clock
/// that keeps UTC. A sign the other way round fails this wherever the clocks
/// are not UTC's.
test "midnight here plus the offset is that day's 00:00" {
  for day in [(2026, 12, 11), (2026, 7, 1), (2024, 2, 29)] {
    let (year, month, date) = day
    let midnight = local_midnight(year, month, date)
    let shifted = midnight + utc_offset_at(midnight).to_int64()
    assert_eq(
      utc_text(shifted),
      "\{year}-\{month.to_string().pad_start(2, '0')}-\{date.to_string().pad_start(2, '0')}T00:00:00Z",
    )
  }
}

///|
/// Walking upward stops at the filesystem root on both POSIX and Windows paths.
test "parent_dir walks up both POSIX and Windows paths" {
  assert_eq(parent_dir(""), None)
  assert_eq(parent_dir("relative"), None)
  assert_eq(parent_dir("/a/b/c"), Some("/a/b"))
  assert_eq(parent_dir("/a"), Some("/"))
  assert_eq(parent_dir("/"), None)
  assert_eq(
    parent_dir("C:\\Users\\demo\\ledger\\people"),
    Some("C:\\Users\\demo\\ledger"),
  )
  assert_eq(parent_dir("C:\\Users/demo"), Some("C:\\Users"))
  assert_eq(parent_dir("C:/Users\\demo"), Some("C:/Users"))
  assert_eq(parent_dir("C:\\Users"), Some("C:\\"))
  assert_eq(parent_dir("C:\\"), None)
  assert_eq(parent_dir("C:/"), None)
}
