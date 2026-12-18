# Security Policy

## Scope

This is a public portfolio and learning project that uses **synthetic data only**. It is not a production system and holds no real customer information.

## Practices in this repository

- **No secrets in Git.** Credentials and connection strings are read from environment variables (`.env`, ignored by Git). Only `.env.example` with placeholders is committed.
- **No real personal data.** See [docs/DATA_POLICY.md](docs/DATA_POLICY.md).
- **Database-level protection.** Constraints and transactional stored procedures enforce consent, opt-out and distribution rules for every client.
- **Least privilege (Phase 3).** The API will connect with a dedicated SQL login that can only `EXECUTE` procedures and `SELECT` from views, not `sa` or an admin account.
- **Passwords (Phase 5).** Stored only as bcrypt hashes; never logged or returned by the API.
- **Parameterized access only.** The API never concatenates user input into SQL.

## Reporting a vulnerability

If you find a security issue, please open a GitHub issue **without** sensitive details and ask for a private contact channel, or use GitHub's private vulnerability reporting if it is enabled for this repository.
