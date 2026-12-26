///|
/// The answer in words, made to be read as it is: its fields, as
/// `@help.words` writes any JSON. Give a kind an arm of its own where a
/// sentence reads better, leaving out no field the reader needs next.
pub fn Answer::words(self : Answer) -> String {
  @help.words(ToJson::to_json(self))
}
