# 003. API errors follow Google AIP-193

Status: Accepted
Date: 2026-12-23

## Context

The bot and the web frontend must react differently to different errors, for example ask for consent or show which field is wrong. Reading the text of a message is fragile, because texts change.

## Decision

Every error, including 5xx, has the shape described in [AIP-193](https://google.aip.dev/193):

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
        "domain": "core.kubik-campus"
      }
    ]
  }
}
```

A validation error carries `BadRequest` next to `ErrorInfo`:

```json
{
  "error": {
    "code": 400,
    "status": "INVALID_ARGUMENT",
    "message": "The score must be between 100 and 200.",
    "details": [
      {
        "@type": "type.googleapis.com/google.rpc.ErrorInfo",
        "reason": "VALIDATION_FAILED",
        "domain": "core.kubik-campus",
        "metadata": {"minScore": "100", "maxScore": "200"}
      },
      {
        "@type": "type.googleapis.com/google.rpc.BadRequest",
        "fieldViolations": [
          {
            "field": "scores.math",
            "reason": "SCORE_OUT_OF_RANGE",
            "description": "The score must be between 100 and 200."
          }
        ]
      }
    ]
  }
}
```

### Rules from AIP-193

- `ErrorInfo` is in every error. Each type appears in `details` at most once.
- The pair (`reason`, `domain`) identifies an error and does not change. `reason` is UPPER_SNAKE_CASE, at most 63 characters.
- `domain` is a globally unique name of the service. We use a name, not a network address, so it stays the same if the address changes. The value above is a proposal; the OpenAPI contract fixes it.
- Every value that varies in a message (a limit, an identifier) is also in `ErrorInfo.metadata`, as a string with a lowerCamelCase key. A key that was once returned stays.
- Permissions are checked before existence: without access the answer is `PERMISSION_DENIED`, whether or not the resource exists.

### Our own rules

- Clients branch on `status` and `reason`, never on `message`.
- `message` is English text for developers. Clients do not show it to users: they build the user's text in Ukrainian from `reason` and `metadata`. We do not use `LocalizedMessage`.
- All `reason` values are an enum in OpenAPI.
- One Go helper builds every error.
- Messages and `metadata` contain no personal data. A 5xx error says nothing about its internal cause; the cause goes to the log.

| Status | HTTP | When |
|---|---|---|
| `INVALID_ARGUMENT` | 400 | the request itself is wrong |
| `FAILED_PRECONDITION` | 400 | the request is fine, but the state does not allow it, for example no consent |
| `UNAUTHENTICATED` | 401 | no valid credentials |
| `PERMISSION_DENIED` | 403 | no access |
| `NOT_FOUND` | 404 | the caller has access, but the resource does not exist |
| `ALREADY_EXISTS` | 409 | the resource already exists |
| `RESOURCE_EXHAUSTED` | 429 | too many requests |
| `INTERNAL` | 500 | an unexpected error in the core |
| `UNAVAILABLE` | 503 | a temporary failure; the client may retry |

Other codes from [`google.rpc.Code`](https://github.com/googleapis/googleapis/blob/master/google/rpc/code.proto) are added to the contract when an endpoint needs them.

## Alternatives

- **Our own format.** We would have to design and document the same things ourselves.
- **RFC 9457 (Problem Details).** A good standard, but it leaves the machine-readable reason and the field errors to extensions.
- **Texts for users from the core (`LocalizedMessage`).** Every client would show the same text, but the core would then own the wording of dialogs, which belongs to the clients.

## Consequences

- Generated clients get typed errors.
- A new `reason` is a contract change: OpenAPI first, then code.
- Each client keeps its own texts for the `reason` values and needs a general text for an unknown one.
- The body is larger than a plain message.
