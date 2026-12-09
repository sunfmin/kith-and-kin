///|
/// A day of the calendar, from 0001-01-01 to 9999-12-31: `Date::parse` is the
/// only way to one, so no record holds a day there is not.
#derive(Eq, Compare, Debug)
pub struct Date {
  year : Int32
  month : Int32
  day : Int32
}

///|
/// Whether February of `year` has 29 days.
pub fn leap(
  year : Int32,
) -> Bool where {
  proof_require: 0 <= year && year <= 9999,
  proof_ensure: result => {
    result == ((year % 4 == 0 && year % 100 != 0) || year % 400 == 0)
  },
} {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
/// How many days `month` of `year` has.
pub fn days_in_month(
  year : Int32,
  month : Int32,
) -> Int32 where {
  proof_require: 0 <= year && year <= 9999 && 1 <= month && month <= 12,
  proof_ensure: result => {
    28 <= result && result <= 31 && (month != 2 || result <= 29)
  },
} {
  if month == 2 {
    if leap(year) {
      29
    } else {
      28
    }
  } else if month == 4 || month == 6 || month == 9 || month == 11 {
    30
  } else {
    31
  }
}

///|
/// The number written in the decimal digits `text`, at most 9 of them;
/// `None` when it is anything else.
fn digits(text : StringView) -> Int32? {
  guard 1 <= text.length() &&
    text.length() <= 9 &&
    text.all(c => c is ('0'..<='9')) else {
    None
  }
  Some(text.iter().fold(init=0, (n, c) => n * 10 + (c.to_int() - 48)))
}

///|
/// The day `text` writes as `YYYY-MM-DD`; `None` when it writes none.
pub fn Date::parse(text : StringView) -> Date? {
  guard text.split("-").to_array() is [y, m, d] &&
    (y.length(), m.length(), d.length()) == (4, 2, 2) &&
    digits(y) is Some(year) &&
    digits(m) is Some(month) &&
    digits(d) is Some(day) &&
    year >= 1 &&
    month >= 1 &&
    month <= 12 &&
    day >= 1 &&
    day <= days_in_month(year, month) else {
    None
  }
  Some({ year, month, day, })
}

///|
pub impl Show for Date with fn to_string(self) {
  "\{self.month_text()}-\{self.day.to_string().pad_start(2, '0')}"
}

///|
/// The day's month, `YYYY-MM`.
pub fn Date::month_text(self : Date) -> String {
  "\{self.year.to_string().pad_start(4, '0')}-\{self.month.to_string().pad_start(2, '0')}"
}

///|
/// The day `days` after this one, or before it when negative, held to the
/// calendar's first day and its last.
pub fn Date::plus(self : Date, days : Int32) -> Date {
  let mut year = self.year
  let mut month = self.month
  let mut day = self.day
  let mut left = days
  while left > 0 && (year, month, day) != (9999, 12, 31) {
    left -= 1
    day += 1
    if day > days_in_month(year, month) {
      day = 1
      month += 1
    }
    if month > 12 {
      month = 1
      year += 1
    }
  }
  while left < 0 && (year, month, day) != (1, 1, 1) {
    left += 1
    day -= 1
    if day < 1 {
      month -= 1
      if month < 1 {
        month = 12
        year -= 1
      }
      day = days_in_month(year, month)
    }
  }
  { year, month, day, }
}

///|
/// The days before 1 January of `year`, counted from 0001-01-01.
fn days_before_year(
  year : Int32,
) -> Int32 where {
  proof_require: 1 <= year && year <= 9999,
  proof_ensure: result => 0 <= result && result <= 3651695,
} {
  let y = year - 1
  y * 365 + y / 4 - y / 100 + y / 400
}

///|
/// The days from `earlier` to `self`: negative when `self` is before it.
pub fn Date::since(self : Date, earlier : Date) -> Int32 {
  fn count(date : Date) {
    for month = 1, days = days_before_year(date.year) + date.day; month <
       date.month; {
      continue month + 1, days + days_in_month(date.year, month)
    } nobreak {
      days
    }
  }
  count(self) - count(earlier)
}

///|
/// The time `text` writes, `YYYY-MM-DDThh:mm`, perhaps with its seconds, and
/// then `Z` or its offset, `+hh:mm`: the day it names, and its second, counted
/// from 1970 in UTC. `None` when it writes none.
pub fn instant(text : StringView) -> (Date, Int64)? {
  fn two(text : StringView, most : Int32) {
    digits(text).filter(n => text.length() == 2 && n <= most)
  }

  guard text.split_once("T") is Some((day, rest)) &&
    Date::parse(day) is Some(day) else {
    None
  }
  let (clock, sign, zone) = if rest.strip_suffix("Z") is Some(clock) {
    (clock, 1, "00:00"[:])
  } else if rest.split_once("+") is Some((clock, zone)) {
    (clock, 1, zone)
  } else if rest.split_once("-") is Some((clock, zone)) {
    (clock, -1, zone)
  } else {
    return None
  }
  guard zone.split(":").to_array() is [zone_hour, zone_minute] &&
    two(zone_hour, 23) is Some(zone_hour) &&
    two(zone_minute, 59) is Some(zone_minute) &&
    clock.split(":").to_array() is [hour, minute, .. rest] &&
    two(hour, 23) is Some(hour) &&
    two(minute, 59) is Some(minute) else {
    None
  }
  let second = match rest {
    [] => 0
    // A fraction of a second decides nothing here.
    [second] =>
      match two(second.split(".").next().unwrap(), 60) {
        Some(second) => second
        None => return None
      }
    _ => return None
  }
  let of_day = (hour - sign * zone_hour) * 3600 +
    (minute - sign * zone_minute) * 60 +
    second
  Some((day, day.since(epoch).to_int64() * 86400L + of_day.to_int64()))
}

///|
let epoch : Date = { year: 1970, month: 1, day: 1, }

///|
/// A moment: its second, counted from 1970 in UTC, and the day it is where the
/// tool runs.
pub(all) struct Now {
  second : Int64
  day : Date
}

///|
/// The moment of `second`, where clocks are `zone` seconds ahead of UTC.
pub fn Now::at(second : Int64, zone~ : Int32) -> Now {
  let days = (second + zone.to_int64()) / 86400L
  { second, day: epoch.plus(days.to_int()), }
}

///|
/// When a promise is due: by the end of a day, wherever it is read, or at a
/// time. It prints as it was written.
#derive(Eq, Debug)
pub struct Due {
  day : Date
  second : Int64?
  priv text : String
}

///|
/// What `text` writes, a day or a time with its offset; `None` for neither.
pub fn Due::parse(text : StringView) -> Due? {
  match Date::parse(text) {
    Some(day) => Some({ day, second: None, text: text.to_owned(), })
    None =>
      instant(text).map(at => {
        day: at.0,
        second: Some(at.1),
        text: text.to_owned(),
      })
  }
}

///|
pub impl Show for Due with fn to_string(self) {
  self.text
}

///|
/// Whether it is due by `now`: its day began, or its time is reached.
pub fn Due::came(self : Due, now : Now) -> Bool {
  match self.second {
    Some(second) => second <= now.second
    None => self.day <= now.day
  }
}

///|
/// Whether it is overdue at `now`: its day, or its time, is past.
pub fn Due::past(self : Due, now : Now) -> Bool {
  match self.second {
    Some(second) => second < now.second
    None => self.day < now.day
  }
}
