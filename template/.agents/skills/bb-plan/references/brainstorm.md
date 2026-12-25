# Explore an idea before planning it

Use this when it is still unclear what to build, or whether to build anything. Match the depth to the stakes. A local choice needs a few sentences.

1. **Question the premise.** Name the problem behind the idea and check for a simpler way to solve it.
2. **Ask in short rounds.** Send at most four questions at a time, each with a recommended answer the user can accept with “yes”. Look up anything the repository or compiler can answer. Hold questions that depend on an open answer.
3. **Compare two or three different options.** Include doing nothing or reusing what exists when that could work. For each, say how it works, what it makes easy and what it makes harder later. Recommend one and name the deciding tradeoff.
4. **Attack the recommendation.** Suppose it shipped and caused trouble six months later. Name the weakest assumption and the likeliest failure. Consider callers, compatibility, permissions and dependencies. If a small experiment could settle a doubt, propose it.

Stop there and let the user choose a direction. Stay in the conversation, without writing a spec or code. If the user wants to keep an unfinished idea, save a short note as `plans/<topic>.md` with the options, current preference and open questions.

Once a direction is chosen, continue with [the spec](spec.md). For competing APIs or package boundaries, use [the architecture skill](../../bb-architecture/SKILL.md).
