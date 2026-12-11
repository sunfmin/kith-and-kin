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
