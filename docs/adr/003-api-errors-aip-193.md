# 003. API errors follow Google AIP-193

Status: Accepted
Date: 2026-12-23

## Context

The bot and the web frontend must react differently to different errors, for example ask for consent or show which field is wrong. Reading the text of a message is fragile: texts change and get translated.

## Decision

Every error has the shape described in [AIP-193](https://google.aip.dev/193):

```json
{
  "error": {
    "code": 400,
    "status": "FAILED_PRECONDITION",
    "message": "Consent to data processing is required.",
    "details": [
      {
        "@type": "type.googleapis.com/google.rpc.ErrorInfo",
        "reason": "CONSENT_REQUIRED",
        "domain": "core"
      }
    ]
  }
}
```

- Clients branch on `status` and `reason`, never on `message`.
- Validation errors also carry `google.rpc.BadRequest` with `fieldViolations` (`field`, `reason`, `description`).
- All `reason` values are an enum in OpenAPI.
- One Go helper builds every error.

| Status | HTTP |
|---|---|
| `INVALID_ARGUMENT` | 400 |
| `FAILED_PRECONDITION` | 400 |
| `UNAUTHENTICATED` | 401 |
| `PERMISSION_DENIED` | 403 |
| `NOT_FOUND` | 404 |
| `ALREADY_EXISTS` | 409 |
| `RESOURCE_EXHAUSTED` | 429 |

The value of `domain` in the example is a placeholder. The final value is set in the OpenAPI contract.

## Alternatives

- **Our own format.** We would have to design and document the same things ourselves.
- **RFC 9457 (Problem Details).** A good standard, but it leaves the machine-readable reason and the field errors to extensions.

## Consequences

- Generated clients get typed errors.
- A new `reason` is a contract change: OpenAPI first, then code.
- The body is larger than a plain message.
