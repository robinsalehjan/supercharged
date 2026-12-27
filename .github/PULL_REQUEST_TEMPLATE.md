## Summary

<!-- What changed and why? Mention any setup, upgrade or rollback steps users need. -->

## Verification

<!-- Report the results or any gaps. Remove checklist items that do not apply. -->

- [ ] Ran `npm run lint` and `npm run scan:secrets`.
- [ ] For script changes, ran `npm test` and covered new behavior with BATS.
- [ ] For logging changes, used `log_with_level`.
- [ ] For dotfile changes, used portable paths such as `$HOME`.
- [ ] For user-facing changes, updated the README or `docs/REFERENCE.md`.

<!-- Keep credentials, machine-specific details and private paths out of the PR.
See AGENTS.md for the review checklist and SECURITY.md for private reporting. -->
