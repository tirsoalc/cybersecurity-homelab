# Repository Guidelines for AI Assistants (`AGENTS.md`)

All documentation, scripts, comments, and commit messages in this repository **must be written in English** and follow the standards defined in [CONTRIBUTING.md](CONTRIBUTING.md).

## Mandatory Standards

1. **Language:** Always write new or updated Markdown files, inline code comments, and commit messages in **clear, technical English** (even if the user prompts in another language, unless the user explicitly overrides this rule for a specific file).
2. **Documentation Grouping:**
   - Group complementary tasks targeting the **same host/stack** into a single Markdown file.
   - Separate **independent technologies or phases** (e.g., Windows Sysmon, Suricata/Zeek, Kali Purple Team) into dedicated files under `docs/`.
3. **Technical Depth:** Every guide must explain:
   - **Why** each technology or step is needed.
   - **What** files, services, or firewall rules will be modified and for what purpose.
   - **Step-by-step** reproducible commands.
   - **Verification** steps to confirm the setup works.
4. **Commit Conventions:** Use **Conventional Commits** (e.g., `docs(siem): ...`, `feat(bootstrap): ...`, `chore: ...`).
5. **Secret Hygiene:** Never commit passwords, tokens, keys, or host-specific credentials. Keep local secrets inside `secrets/` or `.env` files ignored by [.gitignore](.gitignore).
