/**
 * What is taken out of text a person typed, before it is stored or shown.
 */

/** Control characters, and the marks that reorder text on screen. */
const CONTROLS_AND_MARKS = /[\u0000-\u001f\u007f-\u009f\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069]/g;

/** The same, except the line break. */
const CONTROLS_AND_MARKS_IN_LINES =
  /[\u0000-\u0009\u000b-\u001f\u007f-\u009f\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069]/g;

/** A letter, a digit or a symbol that draws something. */
const VISIBLE = /(?!\p{Default_Ignorable_Code_Point}|\u2800)[\p{L}\p{N}\p{S}]/u;

/** The same, or a mark of punctuation. */
const DRAWN = /(?!\p{Default_Ignorable_Code_Point}|\u2800)[\p{L}\p{N}\p{S}\p{P}]/u;

/** Takes out NUL and lone surrogates, which the database cannot hold. */
export function dropUnstorable(value: string): string {
  return value.replace(/\u0000|\p{Surrogate}/gu, "");
}

export function dropControls(value: string): string {
  return value.replace(CONTROLS_AND_MARKS, "");
}

function oneLine(value: string): string {
  return dropUnstorable(dropControls(value.replace(/[\s\u0085]+/g, " ")))
    .replace(/ {2,}/g, " ")
    .trim();
}

/** A person's name on one line, or "" when it has no letter, digit or symbol. */
export function cleanName(value: string): string {
  const line = oneLine(value);
  return VISIBLE.test(line) ? line : "";
}

/** The title of a room on one line, or "" when nothing in it can be seen. */
export function cleanTitle(value: string): string {
  const line = oneLine(value);
  return DRAWN.test(line) ? line : "";
}

/** Far more than the name of any phone. */
const DEVICE_NAME_MAX_LENGTH = 40;

/** What a phone calls itself, on one line and cut short; "unknown" when it says nothing. */
export function cleanDeviceName(value: string): string {
  return [...cleanName(value)].slice(0, DEVICE_NAME_MAX_LENGTH).join("").trim() || "unknown";
}

/** A few lines about a person or a room, or null when nothing is left. */
export function cleanAbout(value: string): string | null {
  const lines = value.replace(/\r\n|[\r\u0085\u2028\u2029]/g, "\n").replace(/\t/g, " ");
  return dropUnstorable(lines.replace(CONTROLS_AND_MARKS_IN_LINES, "")).trim() || null;
}
