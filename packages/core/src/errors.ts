export type DomainErrorCode =
  | "unauthorized"
  | "forbidden"
  | "not_found"
  | "conflict"
  | "rate_limited"
  /** Refused until a fresh emailed code is given with the request. */
  | "code_required"
  /** The time in which this could be done is over. */
  | "too_late"
  | "bad_request"
  | "internal";

export class DomainError extends Error {
  constructor(
    readonly code: DomainErrorCode,
    message: string,
    /** Further fields the API puts in `error`, beside the code and message. */
    readonly extra?: Readonly<Record<string, string | number | null>>,
  ) {
    super(message);
    this.name = "DomainError";
  }
}

export const HTTP_STATUS: Record<DomainErrorCode, number> = {
  unauthorized: 401,
  forbidden: 403,
  not_found: 404,
  conflict: 409,
  rate_limited: 429,
  code_required: 403,
  too_late: 403,
  bad_request: 400,
  internal: 500,
};
