# Contributing

Contributions to improve the VPS infrastructure examples are welcome.

## Before opening a pull request

- Keep examples generic; do not add real hostnames, IP addresses, credentials,
  internal service names, or private image references.
- Keep secrets in environment files that are ignored by Git. Update the
  corresponding `.env.example` when configuration changes.
- Explain operational effects for changes to bootstrap scripts, firewall
  rules, backup jobs, or deployment automation.
- Keep changes focused and include steps to validate behavior.

## Local validation

Run shell syntax checks for changed scripts:

```bash
bash -n server-config/scripts/*.sh services/*.sh services/*/backup.sh
```

If Docker Compose is available, validate changed Compose files with
`docker compose config` after setting any required environment variables.
Never use real production credentials during validation.

## Pull requests

Describe the motivation, affected components, and validation performed. For
security-sensitive changes, do not include exploit details in a public pull
request; report them privately as described in [SECURITY.md](SECURITY.md).
