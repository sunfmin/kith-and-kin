// This machine's clocks, read from where the platform keeps them, so no
// command is run to ask: `date` is not one every platform has.

///|
/// What the clocks here are at `second`, counted from 1970 in UTC: the seconds
/// they are ahead of it, `28800` for `+0800`. See `zone.c`.
#cfg(target="native")
extern "C" fn utc_offset_at(second : Int64) -> Int32 = "kith_utc_offset_at"

///|
/// The second the day `year-month-day` begins here, counted from 1970 in UTC,
/// daylight saving included. See `zone.c`.
#cfg(target="native")
extern "C" fn local_midnight(year : Int32, month : Int32, day : Int32) -> Int64 = "kith_local_midnight"

///|
/// Only a native build reads this machine's clocks: there is no ledger to keep
/// without one.
#cfg(not(target="native"))
fn utc_offset_at(_second : Int64) -> Int32 {
  panic()
}

///|
/// Only a native build reads this machine's clocks: there is no ledger to keep
/// without one.
#cfg(not(target="native"))
fn local_midnight(_year : Int32, _month : Int32, _day : Int32) -> Int64 {
  panic()
}

///|
/// The day `days` days after 1970-01-01, or before it when negative, as
/// `YYYY-MM-DD`.
fn day_text(days : Int32) -> String {
  // Howard Hinnant's `civil_from_days`: the calendar read back out of a day
  // count, exact for the calendar's whole range.
  let shifted = days + 719468
  let era = (if shifted >= 0 { shifted } else { shifted - 146096 }) / 146097
  let day_of_era = shifted - era * 146097
  let year_of_era = (
      day_of_era - day_of_era / 1460 + day_of_era / 36524 - day_of_era / 146096
    ) /
    365
  let year = year_of_era + era * 400
  let day_of_year = day_of_era -
    (365 * year_of_era + year_of_era / 4 - year_of_era / 100)
  let month_of_year = (5 * day_of_year + 2) / 153
  let day = day_of_year - (153 * month_of_year + 2) / 5 + 1
  let month = if month_of_year < 10 {
    month_of_year + 3
  } else {
    month_of_year - 9
  }
  let year = if month <= 2 { year + 1 } else { year }
  "\{year.to_string().pad_start(4, '0')}-\{month.to_string().pad_start(2, '0')}-\{day.to_string().pad_start(2, '0')}"
}

///|
/// The second `second`, counted from 1970 in UTC, as a raw line writes a time.
fn utc_text(second : Int64) -> String {
  let mut days = second / 86400L
  let mut of_day = second % 86400L
  // A second before 1970 divides upward: keep the day whole and the rest of it
  // the day's own.
  if of_day < 0L {
    days = days - 1L
    of_day = of_day + 86400L
  }
  let day = day_text(days.to_int())
  let hour = of_day / 3600L
  let minute = of_day % 3600L / 60L
  let rest = of_day % 60L
  "\{day}T\{hour.to_string().pad_start(2, '0')}:\{minute.to_string().pad_start(2, '0')}:\{rest.to_string().pad_start(2, '0')}Z"
}
