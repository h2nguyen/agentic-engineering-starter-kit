# Whose comments become a rule

## Security

- The setup prompt, the guide (§ 4.3) and the `agent-coach` now say whose review comments may become a rule: only those of the project's own people. Anyone can comment on a public repository, and a rule instructs every later session. The feedback lines already had this limit.
- The guide (§ 3.2) says how to keep a change to the agent's instructions from being merged unread where several people can merge: a `CODEOWNERS` file, and branch protection that requires a review from code owners.
