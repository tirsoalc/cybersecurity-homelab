# Contributing & Documentation Guidelines

This document defines the writing, structure, and security standards for all files in the **Cybersecurity Home Lab** repository.

---

## 1. Language Standard
- **English Only:** All documentation (`README.md`, `docs/*.md`), shell script comments, and Git commit messages must be written in **English**.
- Use clear, direct, imperative technical language.

---

## 2. File Organization Principles
- **Group complementary tasks:** Tasks that operate on the same stack or host (e.g., `auditd` persistence + Filebeat ingestion + Kibana detection rules) belong in the same guide.
- **Separate independent technologies:** Distinct technologies or lab phases (e.g., Windows Endpoint Sysmon, Network IDS with Suricata/Zeek, Offensive/Purple Team playbooks) must live in separate files under `docs/` using numbered prefixes (`01-`, `02-`, etc.).

---

## 3. Required Structure for Technical Guides
Every `.md` guide under `docs/` should be thorough and self-contained, covering:
1. **Purpose & Architecture ("Why"):** Explain what each technology does, why it is needed, and how it fits into the lab topology.
2. **Scope of Changes ("What"):** Explicitly list configuration files, services, ports, and firewall rules that will be modified and why.
3. **Step-by-Step Instructions ("How"):** Provide copy-pasteable commands with explanations of important flags or parameters.
4. **Verification:** Include concrete commands or queries (e.g., KQL in Kibana, `systemctl status`, `auditctl -l`) to prove the task succeeded.

---

## 4. Git & Secret Hygiene
- Follow **Conventional Commits** (`feat:`, `fix:`, `docs:`, `chore:`, `refactor:`) with optional scopes such as `docs(siem):` or `feat(ubuntu):`.
- **Never commit secrets:** Passwords, API keys, enrollment tokens, and private keys must only be stored in git-ignored paths (`secrets/`, `.env`, `*.pass`, `*.key`) defined in [.gitignore](.gitignore).
