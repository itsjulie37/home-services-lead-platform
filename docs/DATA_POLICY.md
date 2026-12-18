# Development Data Policy

This repository is **public**. It contains only synthetic (invented) data.

## Rules

1. **No real people or businesses.** All names in seed files and tests are invented.
2. **Reserved contact data only.**
   - Emails use the reserved domain `example.com`.
   - Phone numbers use the `555-0100` to `555-0199` range, reserved for fictional use.
3. **Everything is flagged.** Person and business rows carry `IsSynthetic = 1`. The test suite fails if a non-synthetic row or a non-reserved email/phone appears.
4. **No secrets in Git.** Passwords, connection strings, API keys and tokens go in a local `.env` file, which is excluded by `.gitignore`. A `.env.example` with placeholder values is committed instead.
5. **No production data, ever.** The future commercial version will use a separate private repository, a separate database and separate credentials. Production data must never be copied into this project, not even "temporarily".
6. **AI tools receive synthetic data only.** Prompts, screenshots and logs shared with AI assistants must not contain real customer information.

## Why

The platform is designed to handle personal information of U.S. homeowners. Building with synthetic data from day one proves the privacy-by-design approach and lets the full system be demonstrated publicly without exposing anyone.
