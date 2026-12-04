# Manual security tests (not executed)
Use three disposable accounts A, B, C and separate sessions.
- A requests B; C cannot read or respond; A cannot accept; B accepts.
- Before acceptance neither can send. After acceptance both can send and read; C cannot read or send.
- Retry same message UUID: one row only. Reject blank and oversized messages.
- Direct INSERT/UPDATE/DELETE as authenticated and anonymous must fail.
- B blocks A using Phase 4 tools; both lose read access and cannot send or request. Unblock restores previous accepted conversation; verify this is desired before release.
- Test decline/cancel, reverse duplicate requests, self requests, sign-out and account switching, offline retry, account deletion cascade, simultaneous block/send and concurrent rate limit bypass (known hardening gaps).
