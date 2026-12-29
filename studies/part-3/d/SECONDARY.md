# Stage D, secondary measure

Written on 2026-12-28 while the first scored session (django-15503, `plain`) was running and before any session of the scored run had a result. It changes no frozen file and no pass mark, and is reported whatever it shows.

- Repeated reads: among the `read` calls after a session's first summary that returned numbered lines, those in which at least one returned line had already been returned by a read before the latest summary, with no `edit` or `write` call on that file in between. Reported per version as a count and as a share of all such reads, over the ten tasks, and per task.
- Repeated commands: `shell` calls after the first summary whose command text equals one run before the latest summary, with no `edit` or `write` call to any file in between. Reported in the same way.
- Expected direction: fewer of both with the record. Only sessions with a summary count. Changes made by shell commands are not seen. This is a secondary result and does not replace the benefit test.
