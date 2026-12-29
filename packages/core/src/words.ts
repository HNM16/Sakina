import { readFileSync } from "node:fs";
import { DomainError } from "./errors.js";

/**
 * Words that names may not contain: a person's name, an @name, and the title of
 * a channel that has a public name. The list is a file kept outside the
 * repository; with no file there is no list.
 *
 * Words are compared whole, after NFKC and lowercasing. Everything that is not a
 * letter or a digit separates them, and a word inside a longer word is not a
 * match, because ordinary names contain others.
 */
export interface BlockedWords {
  /** How many words and phrases are listed. */
  readonly count: number;
  allows(name: string): boolean;
  /** Refuses a name or a title with a listed word in it. */
  assertAllowed(name: string): void;
}

/** Marks and characters that draw nothing are not compared. */
function wordsOf(text: string): string[] {
  return text
    .normalize("NFKC")
    .toLowerCase()
    .replace(/[\p{M}\p{Cf}\p{Default_Ignorable_Code_Point}]/gu, "")
    .split(/[^\p{L}\p{N}]+/u)
    .filter(Boolean);
}

/** One word or phrase per line; `#` starts a comment. */
export function parseBlockedWords(text: string): BlockedWords {
  const listed = new Set<string>();
  let longest = 0;
  for (const line of text.split(/\r?\n/)) {
    const words = wordsOf(line.replace(/#.*/, ""));
    if (words.length === 0) continue;
    listed.add(words.join(" "));
    longest = Math.max(longest, words.length);
  }

  const allows = (name: string): boolean => {
    const words = wordsOf(name);
    for (let from = 0; from < words.length; from++) {
      for (let to = from + 1; to <= Math.min(words.length, from + longest); to++) {
        if (listed.has(words.slice(from, to).join(" "))) return false;
      }
    }
    return true;
  };

  return {
    count: listed.size,
    allows,
    assertAllowed(name) {
      if (!allows(name)) throw new DomainError("bad_request", "this name cannot be used");
    },
  };
}

/**
 * The list in `path`, or an empty one when no path is set. A path that cannot be
 * read as UTF-8 text throws, naming the setting.
 */
export function loadBlockedWords(path: string | undefined): BlockedWords {
  if (!path) return parseBlockedWords("");
  try {
    return parseBlockedWords(new TextDecoder("utf-8", { fatal: true }).decode(readFileSync(path)));
  } catch (err) {
    throw new Error(`BLOCKED_WORDS_FILE cannot be read: ${(err as Error).message}`);
  }
}
